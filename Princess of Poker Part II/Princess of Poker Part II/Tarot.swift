import SwiftUI

/// A French tarot card: one of 56 suit cards (1–10, Jack, Cavalier, Queen, King), 21 trumps, or the Excuse.
struct TarotCard: Identifiable, Hashable {
    enum Kind: Hashable {
        /// Ranks 1–10, then 11 Jack, 12 Cavalier, 13 Queen, 14 King.
        case suit(Suit, Int)
        case trump(Int)
        case excuse
    }

    let kind: Kind

    var id: Int {
        switch kind {
        case .suit(let s, let r): s.rawValue * 14 + r - 1
        case .trump(let n): 55 + n
        case .excuse: 77
        }
    }

    var isTrump: Bool { if case .trump = kind { return true } else { return false } }
    var isExcuse: Bool { kind == .excuse }
    var suit: Suit? { if case .suit(let s, _) = kind { return s } else { return nil } }
    var trumpNumber: Int { if case .trump(let n) = kind { return n } else { return 0 } }
    var suitRank: Int { if case .suit(_, let r) = kind { return r } else { return 0 } }
    var isKing: Bool { suitRank == 14 }
    /// The three oudlers: the 1 and 21 of trumps, and the Excuse.
    var isOudler: Bool { isExcuse || trumpNumber == 1 || trumpNumber == 21 }

    /// Card points, doubled so they stay whole: oudlers and kings 4½, queens 3½, cavaliers 2½, jacks 1½, the rest ½.
    var halfPoints: Int {
        if isOudler { return 9 }
        switch suitRank {
        case 14: return 9
        case 13: return 7
        case 12: return 5
        case 11: return 3
        default: return 1
        }
    }

    var rankText: String {
        switch kind {
        case .suit(_, let r): [11: "J", 12: "C", 13: "Q", 14: "K"][r] ?? "\(r)"
        case .trump(let n): "\(n)"
        case .excuse: "★"
        }
    }

    var text: String {
        switch kind {
        case .suit(let s, _): rankText + s.symbol
        case .trump(let n): "\(n) of trumps"
        case .excuse: "Excuse"
        }
    }

    static func deck() -> [TarotCard] {
        var cards = Suit.allCases.flatMap { s in (1...14).map { TarotCard(kind: .suit(s, $0)) } }
        cards += (1...21).map { TarotCard(kind: .trump($0)) }
        cards.append(TarotCard(kind: .excuse))
        return cards.shuffled()
    }
}

enum TarotBid: Int, CaseIterable {
    case pass, petite, garde, gardeSans, gardeContre

    var name: String {
        switch self {
        case .pass: "Pass"
        case .petite: "Petite"
        case .garde: "Garde"
        case .gardeSans: "Garde sans"
        case .gardeContre: "Garde contre"
        }
    }

    var multiplier: Int { [0, 1, 2, 4, 6][rawValue] }
}

/// French tarot at the salon's card table, just for fun: four players, 18 cards each and a dog of 6.
/// The taker plays alone against the other three; she needs 56 card points with no oudlers, 51 with one, 41 with two, 36 with all three.
@Observable final class TarotTable {
    struct Player: Identifiable {
        let id: Int
        var name: String
        var wasName: String
        var skin: Color
        var look: GirlLook
        var isHuman = false
        var isPrincess = false
        var isKid = false
        var hand: [TarotCard] = []
        var tricks = 0
        var score = 0
        var note = ""
    }

    enum Ask: Equatable {
        case none, play, bid([BidOption]), select(Int)
    }

    static let deals = 8

    var players: [Player]
    var trick: [(seat: Int, card: TarotCard)] = []
    var trickWinner: Int?
    var turn: Int?
    var dealer: Int
    var handNumber = 0
    var message = "Shuffle up and deal!"
    var banner: String?
    var finished = false
    var winnerText = ""
    var contract: String?
    var taker: Int?
    var bid = TarotBid.pass
    /// The dog, shown face up for a petite or a garde.
    var dog: [TarotCard] = []
    var showDog = false
    /// Cards won by the taker's side and by the defenders.
    var takerPile: [TarotCard] = []
    var defensePile: [TarotCard] = []
    var played: Set<Int> = []

    var ask = Ask.none
    private var cont: CheckedContinuation<Int, Never>?
    var selected: Set<Int> = []
    var selectable: Set<Int> = []

    let sound: Sound
    let pace: Double
    var onFinished: (() -> Void)?

    init(players: [Player], sound: Sound, pace: Double) {
        self.players = players
        self.sound = sound
        self.pace = pace
        dealer = Int.random(in: 0..<players.count)
    }

    var human: Player { players[0] }
    var seats: Int { players.count }
    func side(_ i: Int) -> Int { i == taker ? 0 : 1 }
    func allies(_ a: Int, _ b: Int) -> Bool { side(a) == side(b) }

    // MARK: Emerald's answers

    var humanToPlay: Bool { ask == .play && cont != nil }
    var legalForHuman: Set<Int> { humanToPlay ? Set(legal(0).map(\.id)) : [] }
    var selecting: Bool { if case .select = ask { return cont != nil } else { return false } }
    var selectReady: Bool { if case .select(let n) = ask { return cont != nil && selected.count == n } else { return false } }

    func tap(_ card: TarotCard) {
        if selecting {
            guard selectable.contains(card.id) else { return }
            if selected.contains(card.id) { selected.remove(card.id) } else if case .select(let n) = ask, selected.count < n { selected.insert(card.id) }
            return
        }
        guard humanToPlay, legalForHuman.contains(card.id) else { return }
        answer(card.id)
    }

    func confirmSelection() {
        guard selectReady else { return }
        answer(1)
    }

    func answer(_ value: Int) {
        guard let c = cont else { return }
        cont = nil
        ask = .none
        c.resume(returning: value)
    }

    func abandon() {
        switch ask {
        case .play: answer(legal(0).first?.id ?? 0)
        case .bid(let options): answer(options.first?.value ?? 0)
        case .select(let n):
            selected = Set(selectable.prefix(n))
            answer(1)
        case .none: break
        }
    }

    private func ask(_ a: Ask, _ text: String) async -> Int {
        message = text
        ask = a
        return await withCheckedContinuation { cont = $0 }
    }

    private func wait(_ s: Double) async {
        try? await Task.sleep(for: .seconds(s / pace))
    }

    // MARK: Rules

    private func sortHand(_ i: Int) {
        let suitOrder: [Suit: Int] = [.clubs: 0, .diamonds: 1, .spades: 2, .hearts: 3]
        players[i].hand.sort { a, b in
            func key(_ c: TarotCard) -> Int {
                switch c.kind {
                case .suit(let s, let r): suitOrder[s]! * 20 + r
                case .trump(let n): 100 + n
                case .excuse: 200
                }
            }
            return key(a) < key(b)
        }
    }

    /// Follow suit; if void, trump; when trumping (or trumps are led), beat the highest trump if you can. The Excuse goes any time.
    func legal(_ i: Int) -> [TarotCard] {
        let hand = players[i].hand
        guard let led = trick.first(where: { !$0.card.isExcuse })?.card else { return hand }
        let excuse = hand.filter(\.isExcuse)
        let trumps = hand.filter(\.isTrump)
        let topTrump = trick.map(\.card.trumpNumber).max() ?? 0
        func trumpOptions() -> [TarotCard] {
            let over = trumps.filter { $0.trumpNumber > topTrump }
            return (over.isEmpty ? trumps : over) + excuse
        }
        if let s = led.suit {
            let follow = hand.filter { $0.suit == s }
            if !follow.isEmpty { return follow + excuse }
            if !trumps.isEmpty { return trumpOptions() }
            return hand
        }
        return trumps.isEmpty ? hand : trumpOptions()
    }

    func winning(_ t: [(seat: Int, card: TarotCard)]) -> Int? {
        guard let led = t.first(where: { !$0.card.isExcuse })?.card else { return nil }
        func power(_ c: TarotCard) -> Int {
            if c.isTrump { return 100 + c.trumpNumber }
            if let s = c.suit, s == led.suit { return c.suitRank }
            return 0
        }
        return t.filter { !$0.card.isExcuse }.max { power($0.card) < power($1.card) }?.seat
    }

    // MARK: Flow

    func run() async {
        await wait(1.2)
        sound.speak("French tarot, girls! Just for fun. Let's begin.", as: .princess)
        while !Task.isCancelled {
            handNumber += 1
            await playHand()
            if Task.isCancelled { return }
            if handNumber >= Self.deals { break }
            dealer = (dealer + 1) % seats
        }
        turn = nil
        trick = []
        let best = players.map(\.score).max() ?? 0
        let w = players.indices.filter { players[$0].score == best }
        winnerText = w.map { players[$0].name }.joined(separator: " & ") + " win\(w.count == 1 ? "s" : "") with \(best) points."
        message = "Game over! " + winnerText
        sound.chime()
        finished = true
        try? await Task.sleep(for: .seconds(3.0))
        onFinished?()
    }

    private func playHand() async {
        // Deal until somebody takes.
        while !Task.isCancelled {
            trick = []
            trickWinner = nil
            taker = nil
            bid = .pass
            contract = nil
            takerPile = []
            defensePile = []
            played = []
            showDog = false
            for i in players.indices {
                players[i].hand = []
                players[i].tricks = 0
                players[i].note = ""
            }
            message = "Hand \(handNumber). \(players[dealer].name) deals."
            var d = TarotCard.deck()
            dog = Array(d.prefix(6))
            d.removeFirst(6)
            for _ in 0..<6 {
                for k in 1...seats {
                    let i = (dealer + k) % seats
                    players[i].hand += d.prefix(3)
                    d.removeFirst(3)
                }
                sound.card()
                await wait(0.08)
            }
            for i in players.indices { sortHand(i) }
            await bidding()
            if Task.isCancelled { return }
            if taker != nil { break }
            message = "Everyone passes — the cards are thrown in."
            await wait(1.6)
            dealer = (dealer + 1) % seats
        }
        guard let t = taker else { return }
        await handleDog(t)
        if Task.isCancelled { return }
        await playTricks()
        if Task.isCancelled { return }
        score()
        await wait(3.4)
        banner = nil
    }

    private func strength(_ i: Int) -> Int {
        let h = players[i].hand
        return h.filter(\.isTrump).count * 2 + h.filter(\.isOudler).count * 6 + h.filter(\.isKing).count * 3
            + h.filter { $0.trumpNumber >= 16 }.count
    }

    private func bidding() async {
        for k in 1...seats {
            let i = (dealer + k) % seats
            turn = i
            let higher = TarotBid.allCases.filter { $0.rawValue > bid.rawValue }
            var b = TarotBid.pass
            if players[i].isHuman {
                let options = [BidOption(label: "Pass", value: 0)] + higher.map { BidOption(label: "\($0.name) ×\($0.multiplier)", value: $0.rawValue) }
                b = TarotBid(rawValue: await ask(.bid(options), "Emerald's bid? She'd play alone against the other three. (High: \(bid == .pass ? "none" : bid.name))")) ?? .pass
            } else {
                await wait(0.7)
                let s = strength(i)
                let want: TarotBid = s >= 44 ? .gardeContre : s >= 38 ? .gardeSans : s >= 29 ? .garde : s >= 23 ? .petite : .pass
                b = want.rawValue > bid.rawValue ? want : .pass
            }
            if b != .pass {
                bid = b
                taker = i
                players[i].note = b.name
                message = "\(players[i].name): \(b.name)!"
            } else {
                players[i].note = "Pass"
                message = "\(players[i].name) passes."
            }
            sound.card()
        }
        turn = nil
    }

    private func handleDog(_ t: Int) async {
        contract = "\(players[t].name) · \(bid.name) ×\(bid.multiplier)"
        for i in players.indices where i != t { players[i].note = "" }
        switch bid {
        case .gardeSans:
            takerPile += dog
            message = "Garde sans — the dog goes to \(players[t].name)'s pile unseen."
            await wait(1.6)
        case .gardeContre:
            defensePile += dog
            message = "Garde contre — the dog goes to the defenders, unseen."
            await wait(1.6)
        default:
            showDog = true
            message = "The dog is turned up."
            await wait(2.4)
            showDog = false
            players[t].hand += dog
            sortHand(t)
            // Discard six: no kings, no trumps (unless there's nothing else), never an oudler.
            var allowed = players[t].hand.filter { !$0.isTrump && !$0.isExcuse && !$0.isKing }
            if allowed.count < 6 { allowed += players[t].hand.filter { $0.isTrump && !$0.isOudler } }
            let out: [TarotCard]
            if players[t].isHuman {
                selected = []
                selectable = Set(allowed.map(\.id))
                _ = await ask(.select(6), "Emerald takes the dog. Lay six cards aside for her pile — no kings, trumps or the Excuse.")
                out = human.hand.filter { selected.contains($0.id) }
                selected = []
                selectable = []
            } else {
                await wait(0.8)
                let h = players[t].hand
                out = Array(allowed.sorted { a, b in
                    let la = h.filter { $0.suit == a.suit }.count, lb = h.filter { $0.suit == b.suit }.count
                    return (a.isTrump ? 1 : 0, la, -a.halfPoints) < (b.isTrump ? 1 : 0, lb, -b.halfPoints)
                }.prefix(6))
            }
            players[t].hand.removeAll { c in out.contains(c) }
            takerPile += out
            message = "\(players[t].name) lays six cards aside."
            sound.card()
            await wait(0.8)
        }
        dog = []
    }

    private func playTricks() async {
        var leader = (dealer + 1) % seats
        var lastTrickBonus: (side: Int, done: Bool) = (0, false)
        while !Task.isCancelled, !players[leader].hand.isEmpty {
            trick = []
            trickWinner = nil
            for k in 0..<seats {
                let i = (leader + k) % seats
                turn = i
                let card: TarotCard
                if players[i].isHuman {
                    let led = trick.first(where: { !$0.card.isExcuse })?.card
                    let text = led == nil ? "Emerald's lead." : "Emerald's turn — follow \(led!.suit?.symbol ?? "trumps") if she can, otherwise trump."
                    let id = await ask(.play, text)
                    card = human.hand.first { $0.id == id } ?? legal(0)[0]
                } else {
                    await wait(0.7)
                    card = choose(i)
                }
                players[i].hand.removeAll { $0.id == card.id }
                trick.append((i, card))
                sound.card()
            }
            turn = nil
            played.formUnion(trick.map(\.card.id))
            let w = winning(trick) ?? leader
            trickWinner = w
            players[w].tricks += 1
            // The Excuse stays with its owner's side.
            for p in trick {
                let s = p.card.isExcuse ? side(p.seat) : side(w)
                if s == 0 { takerPile.append(p.card) } else { defensePile.append(p.card) }
            }
            message = "\(players[w].name) takes the trick."
            if players[w].hand.isEmpty, let one = trick.first(where: { $0.card.trumpNumber == 1 }), allies(one.seat, w) {
                lastTrickBonus = (side(w), true)
                message += " The 1 of trumps takes the last trick — petit au bout!"
            }
            await wait(1.3)
            leader = w
        }
        petitAuBout = lastTrickBonus.done ? lastTrickBonus.side : nil
        trick = []
        trickWinner = nil
    }

    private var petitAuBout: Int?

    private func score() {
        guard let t = taker else { return }
        let half = takerPile.reduce(0) { $0 + $1.halfPoints }
        let oudlers = takerPile.filter(\.isOudler).count
        let need = [56, 51, 41, 36][oudlers]
        let diffHalf = half - need * 2
        let won = diffHalf >= 0
        let diff = (abs(diffHalf) + 1) / 2
        var total = (25 + diff) * bid.multiplier * (won ? 1 : -1)
        if let s = petitAuBout { total += (s == 0 ? 10 : -10) * bid.multiplier }
        for i in players.indices {
            let gain = i == t ? 3 * total : -total
            players[i].score += gain
            players[i].note = "\(gain >= 0 ? "+" : "")\(gain)"
        }
        if (t == 0) == won { sound.chime() }
        let pts = Double(half) / 2
        banner = "\(players[t].name) \(won ? "makes" : "fails") the \(bid.name): \(pts.formatted()) points with \(oudlers) oudler\(oudlers == 1 ? "" : "s") (needed \(need))"
            + (petitAuBout != nil ? " · petit au bout" : "")
    }

    // MARK: Newcomer AI

    private func isMaster(_ c: TarotCard, _ i: Int) -> Bool {
        if c.isTrump { return stride(from: c.trumpNumber + 1, through: 21, by: 1).allSatisfy { n in played.contains(55 + n) || players[i].hand.contains { $0.trumpNumber == n } } }
        guard let s = c.suit else { return false }
        return stride(from: c.suitRank + 1, through: 14, by: 1).allSatisfy { r in played.contains(s.rawValue * 14 + r - 1) || players[i].hand.contains { $0.suit == s && $0.suitRank == r } }
    }

    private func choose(_ i: Int) -> TarotCard {
        let options = legal(i)
        if options.count == 1 { return options[0] }
        let hand = players[i].hand
        let plain = options.filter { !$0.isExcuse }
        func power(_ c: TarotCard) -> Int { c.isTrump ? 100 + c.trumpNumber : c.suitRank }
        let excuse = options.first(where: \.isExcuse)
        // Save the Excuse for when it rescues points, or for the end.
        if let e = excuse, hand.count <= 2 { return e }

        if trick.isEmpty {
            if let king = plain.first(where: { !$0.isTrump && isMaster($0, i) }) { return king }
            let trumps = plain.filter(\.isTrump)
            if i == taker && trumps.count >= 6, let top = trumps.filter({ $0.trumpNumber != 1 }).max(by: { power($0) < power($1) }) { return top }
            let small = plain.filter { !$0.isTrump && $0.halfPoints == 1 }
            if let c = small.min(by: { power($0) < power($1) }) { return c }
            let low = plain.filter { $0.trumpNumber != 1 }.min { ($0.halfPoints, power($0)) < ($1.halfPoints, power($1)) }
            return low ?? plain.first ?? options[0]
        }

        let current = winning(trick)
        let allyWinning = current.map { $0 != i && allies($0, i) } ?? false
        let last = trick.count == seats - 1
        let winners = plain.filter { winning(trick + [(i, $0)]) == i }
        let losers = plain.filter { winning(trick + [(i, $0)]) != i }
        if allyWinning {
            let safe = last || current.map { w in isMaster(trick.first { $0.seat == w }!.card, i) } == true
            if safe, let g = losers.filter({ !$0.isOudler }).max(by: { ($0.halfPoints, -power($0)) < ($1.halfPoints, -power($1)) }) { return g }
            return losers.min { ($0.halfPoints, power($0)) < ($1.halfPoints, power($1)) } ?? plain.min { power($0) < power($1) } ?? options[0]
        }
        let value = trick.reduce(0) { $0 + $1.card.halfPoints }
        if !winners.isEmpty && (value >= 5 || last || i == taker) {
            // The 1 of trumps is worth saving: win with it only when it's safe to.
            let safeOne = winners.filter { $0.trumpNumber != 1 || last }
            if let c = safeOne.min(by: { power($0) < power($1) }) { return c }
        }
        // Can't (or won't) win: the Excuse rescues a king or an oudler; otherwise throw the cheapest card.
        let cheap = losers.min { ($0.halfPoints, power($0)) < ($1.halfPoints, power($1)) }
        if let e = excuse, (cheap?.halfPoints ?? 9) >= 7 { return e }
        return cheap ?? winners.min { power($0) < power($1) } ?? options[0]
    }
}

// MARK: - View

/// A French tarot card face: suit cards in their colours, trumps on sky blue, the Excuse with a star.
struct TarotCardView: View {
    let card: TarotCard?
    var faceUp = true
    var dim = false
    var width: CGFloat = 50

    var body: some View {
        let h = width * 1.6
        ZStack {
            RoundedRectangle(cornerRadius: width * 0.1)
                .fill(faceUp ? background : AnyShapeStyle(LinearGradient(colors: [Color(red: 0.1, green: 0.5, blue: 0.3), Color(red: 0.02, green: 0.25, blue: 0.15)],
                                                                         startPoint: .top, endPoint: .bottom)))
            if faceUp, let card {
                face(card)
            } else {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: width * 0.4))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(width: width, height: h)
        .overlay(RoundedRectangle(cornerRadius: width * 0.1).strokeBorder(.black.opacity(0.25), lineWidth: 1))
        .opacity(dim ? 0.45 : 1)
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
    }

    private var background: AnyShapeStyle {
        guard let card else { return AnyShapeStyle(Color.white) }
        if card.isTrump { return AnyShapeStyle(LinearGradient(colors: [Color(red: 0.82, green: 0.92, blue: 1), Color(red: 0.62, green: 0.8, blue: 0.98)], startPoint: .top, endPoint: .bottom)) }
        if card.isExcuse { return AnyShapeStyle(LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 1), Color(red: 0.75, green: 0.55, blue: 0.95)], startPoint: .top, endPoint: .bottom)) }
        return AnyShapeStyle(Color.white)
    }

    @ViewBuilder private func face(_ card: TarotCard) -> some View {
        switch card.kind {
        case .suit(let s, let r):
            VStack(spacing: 0) {
                Text(card.rankText)
                    .font(.system(size: width * 0.38, weight: .heavy, design: .rounded))
                Text(s.symbol)
                    .font(.system(size: width * 0.42))
                if r >= 11 {
                    Text(["Jack", "Cavalier", "Queen", "King"][r - 11])
                        .font(.system(size: width * 0.14, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            }
            .foregroundStyle(s.isRed ? .red : .black)
        case .trump(let n):
            VStack(spacing: 1) {
                Text("\(n)")
                    .font(.system(size: width * 0.42, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 0.05, green: 0.2, blue: 0.5))
                Image(systemName: n == 1 || n == 21 ? "star.fill" : "sparkle")
                    .font(.system(size: width * 0.24))
                    .foregroundStyle(n == 1 || n == 21 ? .orange : Color(red: 0.2, green: 0.4, blue: 0.8))
                Text("TRUMP")
                    .font(.system(size: width * 0.13, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(red: 0.05, green: 0.2, blue: 0.5))
            }
        case .excuse:
            VStack(spacing: 2) {
                Image(systemName: "star.circle.fill")
                    .font(.system(size: width * 0.45))
                    .foregroundStyle(.purple)
                Text("Excuse")
                    .font(.system(size: width * 0.17, weight: .heavy, design: .rounded))
                    .foregroundStyle(.purple)
            }
        }
    }
}

struct TarotView: View {
    @Bindable var table: TarotTable
    let day: String
    let felt: Color

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(day) · French Tarot · Hand \(table.handNumber) of \(TarotTable.deals)")
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                Spacer()
                Text("Just for fun")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color("emerald"))
            }
            .foregroundStyle(.white)
            .padding(.horizontal)

            Text("The taker plays alone · needs 56 points, 51 with one oudler, 41 with two, 36 with three")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal)

            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    CasinoFelt(felt: felt, size: size)

                    if let c = table.contract {
                        Text(c)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.yellow)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: size.width * 0.5)
                            .position(x: size.width * 0.5, y: size.height * 0.24)
                    }

                    if table.showDog {
                        HStack(spacing: 3) {
                            ForEach(table.dog) { TarotCardView(card: $0, width: min(40, size.width * 0.09)) }
                        }
                        .position(x: size.width * 0.5, y: size.height * 0.47)
                    }

                    ForEach(table.trick, id: \.card.id) { play in
                        let p = trickCardSpots4[play.seat]
                        TarotCardView(card: play.card, width: min(46, size.width * 0.11))
                            .overlay {
                                if table.trickWinner == play.seat {
                                    RoundedRectangle(cornerRadius: 5).strokeBorder(Color.yellow, lineWidth: 3)
                                }
                            }
                            .position(x: size.width * p.x, y: size.height * p.y)
                            .transition(.scale.combined(with: .opacity))
                    }

                    Text(table.message)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: size.width * 0.56)
                        .position(x: size.width * 0.5, y: size.height * 0.76)

                    ForEach(Array(table.players.enumerated()), id: \.offset) { i, p in
                        TrickSeat(isPrincess: p.isPrincess, skin: p.skin, look: p.look,
                                  label: (p.isHuman ? "Emerald" : p.isPrincess ? "Princess" : p.name) + (table.taker == i ? " · taker" : "") + (table.dealer == i ? " ·D" : ""),
                                  isTurn: table.turn == i, detail: "\(p.score) pts" + (p.tricks > 0 ? " · \(p.tricks) tricks" : ""), note: p.note,
                                  cardsHeld: p.isHuman ? 0 : p.hand.count)
                            .position(x: size.width * trickSpots4[i].x, y: size.height * trickSpots4[i].y)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: table.trick.count)
            }
            .frame(minHeight: 360)

            if let banner = table.banner {
                CasinoBanner(text: banner)
            }

            yourHand
                .padding(.horizontal, 8)

            actionBar
                .padding(.horizontal)
                .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .background(trickBackground.ignoresSafeArea())
        .animation(.default, value: table.banner)
    }

    private var yourHand: some View {
        GeometryReader { geo in
            let hand = table.human.hand
            let w = 46.0
            let step = hand.count > 1 ? min(w + 2, (geo.size.width - w) / Double(hand.count - 1)) : 0
            let picking = table.selecting
            let legal = table.legalForHuman
            HStack(spacing: step - w) {
                ForEach(hand) { card in
                    let raised = picking ? table.selected.contains(card.id) : (table.humanToPlay && legal.contains(card.id))
                    let dim = picking ? !table.selectable.contains(card.id) : (table.humanToPlay && !legal.contains(card.id))
                    Button { table.tap(card) } label: {
                        TarotCardView(card: card, dim: dim, width: w)
                            .overlay {
                                if picking && table.selected.contains(card.id) {
                                    RoundedRectangle(cornerRadius: 5).strokeBorder(Color.yellow, lineWidth: 3)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .offset(y: raised ? -12 : 0)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .frame(height: 90)
    }

    @ViewBuilder private var actionBar: some View {
        switch table.ask {
        case .bid(let options):
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(options, id: \.self) { o in
                        Button(o.label) { table.answer(o.value) }
                            .font(.system(.subheadline, design: .rounded, weight: .heavy))
                            .buttonStyle(.borderedProminent)
                            .tint(o.value == 0 ? .gray : Color("emerald"))
                    }
                }
            }
            .frame(minHeight: 46)
        case .select(let n):
            HStack {
                Text("Tap \(n) cards · \(table.selected.count) picked")
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button("Lay aside") { table.confirmSelection() }
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .buttonStyle(.borderedProminent)
                    .tint(Color("emerald"))
                    .disabled(!table.selectReady)
            }
            .frame(minHeight: 46)
        case .play:
            HStack {
                Text("Emerald's turn — tap a raised card to play it.")
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
            }
            .frame(minHeight: 46)
        case .none:
            HStack {
                Text(table.finished ? "The French tarot game is over." : table.turn.map { "\(table.players[$0].name) is thinking…" } ?? " ")
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
            }
            .frame(minHeight: 46)
        }
    }
}
