import SwiftUI

/// One choice in an auction (or any multiple-choice question at the card table): what the button says and what it means.
struct BidOption: Hashable {
    let label: String
    let value: Int
}

func suitName(_ s: Suit) -> String { ["Clubs", "Diamonds", "Hearts", "Spades"][s.rawValue] }

/// Skat: what the declarer plays.
enum SkatMode: Equatable {
    case suit(Suit), grand, null

    var base: Int {
        switch self {
        case .suit(let s): [Suit.diamonds: 9, .hearts: 10, .spades: 11, .clubs: 12][s]!
        case .grand: 24
        case .null: 23
        }
    }

    var name: String {
        switch self {
        case .suit(let s): "\(suitName(s)) \(s.symbol)"
        case .grand: "Grand"
        case .null: "Null"
        }
    }
}

/// Trex: the five contracts each player chooses once in her kingdom.
enum TrexContract: Int, CaseIterable {
    case kingOfHearts, queens, diamonds, collections, trex

    var name: String {
        switch self {
        case .kingOfHearts: "King of Hearts"
        case .queens: "Queens"
        case .diamonds: "Diamonds"
        case .collections: "Collections"
        case .trex: "Trex"
        }
    }

    var rule: String {
        switch self {
        case .kingOfHearts: "K♥ costs 75"
        case .queens: "Each queen costs 25"
        case .diamonds: "Each ♦ costs 10"
        case .collections: "Each trick costs 15"
        case .trex: "Build from the jacks · 200/150/100/50"
        }
    }
}

/// The trick-taking games at the salon's card table, just for fun — nobody bets:
/// 304, 99, Apples, Bluke, Forty-fives, Put, Skat, Trex and Twenty-five. (French tarot has its own table, `TarotTable`.)
/// Four-handed: Emerald (bottom), a newcomer on the left, the Princess across, a newcomer on the right.
/// 99 is three-handed: Emerald, one newcomer on the left and the Princess at the top.
/// In 304, Forty-fives and Put, Emerald and the Princess are partners; in Skat the dealer sits out each hand.
@Observable final class TrickTable {
    struct Player: Identifiable {
        let id: Int
        var name: String
        /// Who she was before the salon's adjustment.
        var wasName: String
        var skin: Color
        var look: GirlLook
        var isHuman = false
        var isPrincess = false
        var isKid = false
        var hand: [Card] = []
        var tricks = 0
        var bid: Int?
        var note = ""
        var score = 0
        /// Cards won in tricks this hand.
        var taken: [Card] = []
        /// Points earned this hand (Trex penalties and places).
        var handPts = 0
        /// Skat: the dealer sits out. Trex: out of cards in the layout.
        var out = false
        /// Apples: the target card, set aside face down.
        var target: Card?
    }

    /// What the table is waiting on Emerald for.
    enum Ask: Equatable {
        case none, play, bid([BidOption]), select(min: Int, max: Int)
    }

    let game: HoldemTable.Game
    var players: [Player]
    /// Partnership games: team 0 is Emerald and the Princess (seats 0 and 2), team 1 the newcomers (1 and 3).
    var teamScore = [0, 0]
    var trick: [(seat: Int, card: Card)] = []
    var trickWinner: Int?
    var turn: Int?
    var dealer: Int
    var trump: Suit?
    /// The hand's contract or trumps, in words.
    var contract: String?
    /// The auction's winner (declarer in Skat, the kingdom's owner in Trex).
    var maker: Int?
    var handNumber = 0
    var message = "Shuffle up and deal!"
    var banner: String?
    var finished = false
    var winnerText = ""

    var ask = Ask.none
    private var cont: CheckedContinuation<Int, Never>?
    /// Cards Emerald has picked while the table waits on a `.select`.
    var selected: Set<Int> = []
    var selectable: Set<Int> = []
    var selectButton = "Done"
    /// Put: Emerald may say "I put" before she plays.
    var canPut = false
    /// The hand stopped early (Trex penalties all taken, someone reached 25, a team took two tricks in Put).
    var handOver = false
    /// Every card played this hand, so the newcomers know which cards are boss.
    var played: Set<Int> = []
    /// One of each card in the game's deck.
    let fullCards: [Card]

    // 304: trumps chosen face down, revealed when someone can't follow suit.
    var trumpHidden = false
    /// 304: trumps count from this card of the current trick on (the trick they were revealed in).
    var revealIndex: Int?
    // Forty-fives: the best trump played this hand and the team that won it.
    var bestTrump: (order: Int, team: Int)?
    // Skat
    var skatMode: SkatMode?
    var skat: [Card] = []
    var skatHand = false
    var skatBid = 0
    /// The declarer's ten cards plus the skat, for counting matadors.
    var declarerCards: [Card] = []
    // Trex
    var trexContract: TrexContract?
    var trexLeft: [[TrexContract]]
    var trexFirstOwner: Int
    var layout: [Suit: ClosedRange<Int>] = [:]
    var finishOrder: [Int] = []
    // Put
    var putBy: Int?
    var putAccepted = false
    var putFolded = false

    let sound: Sound
    let pace: Double
    var onFinished: (() -> Void)?

    init(game: HoldemTable.Game, players: [Player], sound: Sound, pace: Double) {
        self.game = game
        self.players = players
        self.sound = sound
        self.pace = pace
        dealer = Int.random(in: 0..<players.count)
        fullCards = Self.makeDeck(game)
        trexLeft = Array(repeating: TrexContract.allCases, count: players.count)
        trexFirstOwner = Int.random(in: 0..<players.count)
    }

    var human: Player { players[0] }
    var seats: Int { players.count }
    var partnerships: Bool { [.threeOhFour, .fortyFives, .put].contains(game) }
    func team(_ seat: Int) -> Int { seat % 2 }
    var teamNames: [String] { ["Emerald & Princess", seats == 4 ? "\(players[1].name) & \(players[3].name)" : players[1].name] }

    /// On the same side: partners, or Skat's two defenders.
    func allies(_ a: Int, _ b: Int) -> Bool {
        if a == b { return true }
        if partnerships { return team(a) == team(b) }
        if game == .skat, let m = maker { return a != m && b != m }
        return false
    }

    var target: Int {
        switch game {
        case .threeOhFour: 10
        case .ninetyNine: 100
        case .apples: 250
        case .fortyFives: 120
        case .put: 5
        case .twentyFive: 25
        default: 0
        }
    }

    static let blukeSizes = Array((1...13).reversed()) + Array(2...13)
    static let skatDeals = 8
    static let trexDeals = 20

    var totalHands: Int? {
        switch game {
        case .bluke: Self.blukeSizes.count
        case .skat: Self.skatDeals
        case .trex: Self.trexDeals
        default: nil
        }
    }

    var goalText: String {
        switch game {
        case .threeOhFour: "Bid for the 304 card points · first team to 10 game points"
        case .ninetyNine: "Bid with three cards · first to 100"
        case .apples: "Collect pairs and sets · first to 250"
        case .bluke: "25 hands, 13 cards down to 1 and back · Blukes beat everything"
        case .fortyFives: "5 a trick, 5 for the best trump · first team to 120"
        case .put: "3s high · win 2 tricks for a point · first team to 5"
        case .skat: "Dealer sits out · \(Self.skatDeals) deals · highest score wins"
        case .trex: "4 kingdoms of 5 contracts · highest score wins"
        case .twentyFive: "5 a trick · first to 25"
        default: ""
        }
    }

    // MARK: Emerald's answers

    var humanToPlay: Bool { ask == .play && cont != nil }
    var legalForHuman: Set<Int> {
        guard humanToPlay else { return [] }
        return Set(legal(0).map(\.id))
    }
    var selecting: Bool {
        if case .select = ask { return cont != nil }
        return false
    }
    var selectReady: Bool {
        if case .select(let lo, let hi) = ask { return cont != nil && (lo...hi).contains(selected.count) }
        return false
    }

    func tap(_ card: Card) {
        if selecting {
            guard selectable.contains(card.id) else { return }
            if selected.contains(card.id) {
                selected.remove(card.id)
            } else if case .select(_, let hi) = ask {
                if hi == 1 { selected = [] }
                if selected.count < hi { selected.insert(card.id) }
            }
            return
        }
        guard humanToPlay, legalForHuman.contains(card.id) else { return }
        answer(card.id)
    }

    func confirmSelection() {
        guard selectReady else { return }
        answer(1)
    }

    func sayPut() {
        guard humanToPlay, canPut else { return }
        answer(-1)
    }

    func answer(_ value: Int) {
        guard let c = cont else { return }
        cont = nil
        ask = .none
        c.resume(returning: value)
    }

    /// Leaving mid-game: answers whatever is pending with a safe default so the game can wind down.
    func abandon() {
        switch ask {
        case .play: answer(legal(0).first?.id ?? 0)
        case .bid(let options): answer(options.first?.value ?? 0)
        case .select(let lo, _):
            selected = Set(selectable.prefix(lo))
            answer(1)
        case .none: break
        }
    }

    private func ask(_ a: Ask, _ text: String) async -> Int {
        message = text
        ask = a
        return await withCheckedContinuation { cont = $0 }
    }

    /// Emerald picks `count` of these cards (from her hand).
    private func select(_ prompt: String, from cards: [Card], count: ClosedRange<Int>, button: String = "Done") async -> [Card] {
        selected = []
        selectable = Set(cards.map(\.id))
        selectButton = button
        _ = await ask(.select(min: count.lowerBound, max: count.upperBound), prompt)
        let picked = human.hand.filter { selected.contains($0.id) }
        selected = []
        selectable = []
        return picked
    }

    private func wait(_ s: Double) async {
        try? await Task.sleep(for: .seconds(s / pace))
    }

    // MARK: Cards and trumps

    static func makeDeck(_ game: HoldemTable.Game) -> [Card] {
        switch game {
        case .threeOhFour, .skat: Deck.shuffled().filter { $0.rank >= 7 }
        case .ninetyNine: Deck.shuffled().filter { $0.rank >= 6 }
        case .bluke: Deck.shuffled(jokers: 2)
        default: Deck.shuffled()
        }
    }

    private func deck() -> [Card] { Self.makeDeck(game) }

    /// Bluke: the colourful Emerald joker is the Hi Bluke, the Princess's black joker the Lo Bluke.
    func isHiBluke(_ c: Card) -> Bool { c.isJoker && c.suit == .hearts }

    func isTrump(_ c: Card) -> Bool {
        switch game {
        case .bluke:
            return c.isJoker || (trump != nil && c.suit == trump)
        case .fortyFives, .twentyFive:
            guard let t = trump else { return false }
            return c.suit == t || (c.rank == 14 && c.suit == .hearts)
        case .skat:
            switch skatMode {
            case .none, .null: return false
            case .grand: return c.rank == 11
            case .suit(let t): return c.rank == 11 || c.suit == t
            }
        case .threeOhFour:
            return !trumpHidden && trump != nil && c.suit == trump
        case .put, .trex:
            return false
        default:
            return trump != nil && c.suit == trump
        }
    }

    /// The suit a card follows as: 0–3 for the suits, 4 for the trumps when they're a group of their own
    /// (Skat's jacks, Forty-fives' A♥, Bluke's jokers).
    func lane(_ c: Card) -> Int {
        if game == .threeOhFour { return c.suit.rawValue }
        return isTrump(c) ? 4 : c.suit.rawValue
    }

    func laneSymbol(_ l: Int) -> String { l == 4 ? "trumps" : Suit(rawValue: l)!.symbol }

    /// Rank within its lane (higher wins).
    func order(_ c: Card) -> Int {
        switch game {
        case .threeOhFour:
            return [11: 8, 9: 7, 14: 6, 10: 5, 13: 4, 12: 3, 8: 2, 7: 1][c.rank] ?? 0
        case .bluke:
            return c.isJoker ? (isHiBluke(c) ? 101 : 100) : c.rank
        case .fortyFives, .twentyFive:
            return fortyFiveOrder(c)
        case .put:
            return c.rank == 3 ? 16 : c.rank == 2 ? 15 : c.rank
        case .skat:
            if skatMode == .null { return [14: 8, 13: 7, 12: 6, 11: 5, 10: 4, 9: 3, 8: 2, 7: 1][c.rank] ?? 0 }
            if c.rank == 11 { return 100 + [Suit.clubs: 4, .spades: 3, .hearts: 2, .diamonds: 1][c.suit]! }
            return [14: 7, 10: 6, 13: 5, 12: 4, 9: 3, 8: 2, 7: 1][c.rank] ?? 0
        default:
            return c.rank
        }
    }

    /// Forty-fives and Twenty-five: 5, J, A♥, A of trumps, K, Q, then "high in red, low in black".
    /// Off-suit: K Q J, then 10 down to 2 and the ace last in red; ace, then 2 up to 10 in black.
    private func fortyFiveOrder(_ c: Card) -> Int {
        if isTrump(c) {
            if c.rank == 5 { return 100 }
            if c.rank == 11 { return 99 }
            if c.rank == 14 && c.suit == .hearts { return 98 }
            if c.rank == 14 { return 97 }
            if c.rank == 13 { return 96 }
            if c.rank == 12 { return 95 }
            return c.suit.isRed ? 80 + c.rank : 90 - c.rank
        }
        switch c.rank {
        case 13: return 50
        case 12: return 49
        case 11: return 48
        case 14: return c.suit.isRed ? 0 : 47
        default: return c.suit.isRed ? c.rank : 30 - c.rank
        }
    }

    /// 304 card points: J 30, 9 20, A 11, 10 10, K 3, Q 2.
    func points304(_ c: Card) -> Int { [11: 30, 9: 20, 14: 11, 10: 10, 13: 3, 12: 2][c.rank] ?? 0 }
    /// Skat card points: A 11, 10 10, K 4, Q 3, J 2.
    func skatPoints(_ c: Card) -> Int { [14: 11, 10: 10, 13: 4, 12: 3, 11: 2][c.rank] ?? 0 }
    /// Apples: A 15, K Q J 10 are 10, 9–6 are 5, 5–2 cost 15.
    func applesValue(_ rank: Int) -> Int { rank == 14 ? 15 : rank >= 10 ? 10 : rank >= 6 ? 5 : -15 }
    /// 99: the suit of a bid card: ♣ 3, ♥ 2, ♠ 1, ♦ 0.
    func code99(_ s: Suit) -> Int { [Suit.clubs: 3, .hearts: 2, .spades: 1, .diamonds: 0][s]! }

    /// Who's winning a trick so far (nil: Put's tied trick, which nobody takes).
    func winning(_ t: [(seat: Int, card: Card)]) -> Int? {
        guard let first = t.first else { return nil }
        if game == .put {
            let top = t.map { order($0.card) }.max()!
            let at = t.filter { order($0.card) == top }
            return at.count == 1 ? at[0].seat : nil
        }
        let led = lane(first.card)
        func power(_ k: Int, _ c: Card) -> Int {
            if game == .threeOhFour {
                if trump != nil && !trumpHidden && c.suit == trump && k >= (revealIndex ?? 0) { return 1000 + order(c) }
                return c.suit.rawValue == led ? 100 + order(c) : 0
            }
            if isTrump(c) { return 1000 + order(c) }
            return lane(c) == led ? 100 + order(c) : 0
        }
        var best = 0
        for k in t.indices where power(k, t[k].card) > power(best, t[best].card) { best = k }
        return t[best].seat
    }

    func legal(_ i: Int) -> [Card] {
        let hand = players[i].hand
        guard !hand.isEmpty else { return [] }
        if game == .put { return hand }
        if game == .trex && trexContract == .trex { return trexPlayable(i) }
        if trick.isEmpty {
            if game == .trex && trexContract == .kingOfHearts {
                let other = hand.filter { $0.suit != .hearts }
                if !other.isEmpty { return other }
            }
            return hand
        }
        let led = lane(trick[0].card)
        let follow = hand.filter { lane($0) == led }
        switch game {
        case .fortyFives, .twentyFive:
            if follow.isEmpty { return hand }
            if led == 4 {
                // The top three trumps (5, J, A♥) may be held back when a lower trump is led.
                let ledOrder = order(trick[0].card)
                let must = follow.filter { !(order($0) >= 98 && order($0) > ledOrder) }
                return must.isEmpty ? hand : follow
            }
            // A plain suit led: follow it, or trump.
            return follow + hand.filter { isTrump($0) && !follow.contains($0) }
        case .bluke:
            // A Bluke may be played at any time.
            let base = follow.isEmpty ? hand : follow
            return base + hand.filter { $0.isJoker && !base.contains($0) }
        case .trex where trexContract == .kingOfHearts:
            if follow.isEmpty, let k = hand.first(where: { $0.rank == 13 && $0.suit == .hearts }) { return [k] }
        default: break
        }
        return follow.isEmpty ? hand : follow
    }

    func sortHand(_ i: Int) {
        let suitOrder = [0: 0, 1: 1, 3: 2, 2: 3, 4: 4]
        players[i].hand.sort { a, b in
            (suitOrder[lane(a)]!, order(a), a.suit.rawValue) < (suitOrder[lane(b)]!, order(b), b.suit.rawValue)
        }
    }

    /// Is this card boss: every card that beats it in its lane already played or in her own hand?
    private func isMaster(_ c: Card, _ i: Int) -> Bool {
        let l = lane(c), o = order(c)
        return fullCards.allSatisfy { d in lane(d) != l || order(d) <= o || played.contains(d.id) || players[i].hand.contains(d) }
    }

    // MARK: Flow

    func run() async {
        await wait(1.2)
        sound.speak("\(game.name), girls! Just for fun. Let's begin.", as: .princess)
        while !Task.isCancelled {
            handNumber += 1
            await playHand()
            if Task.isCancelled { return }
            if gameOver() { break }
            dealer = (dealer + 1) % seats
        }
        turn = nil
        trick = []
        message = "Game over! " + winnerText
        sound.chime()
        finished = true
        try? await Task.sleep(for: .seconds(3.0))
        onFinished?()
    }

    var leaders: [Int] {
        let best = players.map(\.score).max() ?? 0
        return players.indices.filter { players[$0].score == best }
    }

    private func gameOver() -> Bool {
        if partnerships {
            guard teamScore.contains(where: { $0 >= target }) else { return false }
            var w = teamScore[0] >= teamScore[1] ? 0 : 1
            // Forty-fives: if both teams go out together, the bidders win.
            if teamScore[0] >= target && teamScore[1] >= target, let m = maker { w = team(m) }
            winnerText = "\(teamNames[w]) win, \(teamScore[w]) to \(teamScore[1 - w])."
            return true
        }
        if let total = totalHands {
            guard handNumber >= total else { return false }
        } else {
            guard players.contains(where: { $0.score >= target }) else { return false }
        }
        let w = leaders
        winnerText = w.map { players[$0].name }.joined(separator: " & ") + " win\(w.count == 1 ? "s" : "") with \(players[w[0]].score) points."
        return true
    }

    /// Deals `count` cards to each seat that's playing, starting at the dealer's left.
    private func deal(_ count: Int, from d: inout [Card]) async {
        for _ in 0..<count {
            for k in 1...seats {
                let i = (dealer + k) % seats
                guard !players[i].out, !d.isEmpty else { continue }
                players[i].hand.append(d.removeFirst())
            }
            sound.card()
            await wait(0.06)
        }
        for i in players.indices { sortHand(i) }
    }

    private func playHand() async {
        trump = nil
        trumpHidden = false
        revealIndex = nil
        contract = nil
        maker = nil
        trick = []
        trickWinner = nil
        handOver = false
        played = []
        bestTrump = nil
        skatMode = nil
        skat = []
        skatHand = false
        skatBid = 0
        trexContract = nil
        layout = [:]
        finishOrder = []
        putBy = nil
        putAccepted = false
        putFolded = false
        for i in players.indices {
            players[i].hand = []
            players[i].tricks = 0
            players[i].bid = nil
            players[i].note = ""
            players[i].taken = []
            players[i].handPts = 0
            players[i].out = false
            players[i].target = nil
        }
        message = "Hand \(handNumber). \(players[dealer].name) deals."
        let leader: Int?
        switch game {
        case .threeOhFour: leader = await setup304()
        case .ninetyNine: leader = await setup99()
        case .apples: leader = await setupApples()
        case .bluke: leader = await setupBluke()
        case .fortyFives: leader = await setupFortyFives()
        case .put: leader = await setupPut()
        case .skat: leader = await setupSkat()
        case .trex: leader = await setupTrex()
        default: leader = await setupTwentyFive()
        }
        if Task.isCancelled { return }
        turn = nil
        guard let leader else {
            await wait(1.6)
            return
        }
        for i in players.indices { sortHand(i) }
        if game == .trex && trexContract == .trex {
            await playTrexLayout(from: leader)
        } else {
            await playTricks(leader: leader)
        }
        if Task.isCancelled { return }
        scoreHand()
        await wait(3.2)
        banner = nil
    }

    private func playPrompt() -> String {
        if trick.isEmpty { return game == .put ? "Emerald's lead — any card. Or say \"I put!\"" : "Emerald's lead." }
        if game == .put { return "Emerald's turn — play any card. Or say \"I put!\"" }
        return "Emerald's turn — follow \(laneSymbol(lane(trick[0].card))) if she can."
    }

    private func playTricks(leader first: Int) async {
        var leader = first
        while !Task.isCancelled && !handOver {
            if players[leader].hand.isEmpty { break }
            trick = []
            trickWinner = nil
            revealIndex = nil
            let order = (0..<seats).map { (leader + $0) % seats }.filter { !players[$0].out }
            seatLoop: for i in order {
                turn = i
                if game == .threeOhFour { await reveal304(i) }
                if game == .put && putBy == nil && !players[i].isHuman && aiWantsToPut(i) {
                    await callPut(by: i)
                    if handOver { break seatLoop }
                }
                let card: Card
                if players[i].isHuman {
                    canPut = game == .put && putBy == nil
                    var id = await ask(.play, playPrompt())
                    while id == -1 {
                        canPut = false
                        await callPut(by: 0)
                        if handOver { break seatLoop }
                        id = await ask(.play, playPrompt())
                    }
                    canPut = false
                    card = human.hand.first { $0.id == id } ?? legal(0)[0]
                } else {
                    await wait(0.7)
                    card = choose(i)
                }
                play(i, card)
            }
            turn = nil
            if handOver || trick.isEmpty { break }
            played.formUnion(trick.map(\.card.id))
            guard let w = winning(trick) else {
                message = "A tie for the top card — nobody takes the trick."
                await wait(1.4)
                continue
            }
            trickWinner = w
            players[w].tricks += 1
            players[w].taken += trick.map(\.card)
            message = "\(players[w].name) takes the trick."
            afterTrick(w)
            await wait(1.3)
            leader = w
        }
        trick = []
        trickWinner = nil
    }

    private func play(_ i: Int, _ card: Card) {
        players[i].hand.removeAll { $0.id == card.id }
        trick.append((i, card))
        sound.card()
    }

    /// Game-specific bookkeeping once a trick is won.
    private func afterTrick(_ w: Int) {
        switch game {
        case .fortyFives:
            for p in trick where isTrump(p.card) {
                let o = order(p.card)
                if o > (bestTrump?.order ?? 0) { bestTrump = (o, team(w)) }
            }
        case .twentyFive:
            players[w].score += 5
            message += " +5 (\(players[w].score))"
            if players[w].score >= target {
                handOver = true
                message = "\(players[w].name) takes the trick and reaches 25!"
            }
        case .put:
            let t = team(w)
            if players[t].tricks + players[t + 2].tricks >= 2 { handOver = true }
        case .trex:
            var cost = 0
            switch trexContract {
            case .kingOfHearts:
                if trick.contains(where: { $0.card.rank == 13 && $0.card.suit == .hearts }) {
                    cost = 75
                    handOver = true
                }
            case .queens:
                cost = 25 * trick.filter { $0.card.rank == 12 }.count
                if players.flatMap(\.taken).filter({ $0.rank == 12 }).count == 4 { handOver = true }
            case .diamonds:
                cost = 10 * trick.filter { $0.card.suit == .diamonds }.count
                if players.flatMap(\.taken).filter({ $0.suit == .diamonds }).count == 13 { handOver = true }
            case .collections:
                cost = 15
            default: break
            }
            if cost > 0 {
                players[w].handPts -= cost
                players[w].note = "\(players[w].handPts)"
                message += " −\(cost)"
            }
            if handOver { message += " That's the last of them." }
        default: break
        }
    }

    // MARK: Scoring

    private func scoreHand() {
        switch game {
        case .threeOhFour:
            guard let m = maker, let bid = players[m].bid else { return }
            let t = team(m)
            let pts = (players[t].taken + players[t + 2].taken).reduce(0) { $0 + points304($1) }
            let (win, lose) = bid >= 250 ? (3, 4) : bid >= 200 ? (2, 3) : (1, 2)
            let made = pts >= bid
            if made { teamScore[t] += win } else { teamScore[1 - t] += lose }
            if made == (t == 0) { sound.chime() }
            banner = "\(teamNames[t]) took \(pts) of 304 and \(made ? "made" : "fell short of") \(bid) — \(made ? "+\(win)" : "+\(lose) to \(teamNames[1 - t])") · \(teamScore[0])–\(teamScore[1])"
        case .ninetyNine:
            let made = players.indices.filter { players[$0].tricks == players[$0].bid }
            let bonus = [0, 30, 20, 10][made.count]
            for i in players.indices {
                let pts = players[i].tricks + (made.contains(i) ? bonus : 0)
                players[i].score += pts
                players[i].note = "Bid \(players[i].bid ?? 0) · +\(pts)"
            }
            if made.contains(0) { sound.chime() }
            banner = "Hand \(handNumber): " + (made.isEmpty ? "nobody made her bid" : made.map { players[$0].name }.joined(separator: " & ") + " made it (+\(bonus))")
                + " · " + players.map { "\($0.name) \($0.score)" }.joined(separator: " · ")
        case .apples:
            for i in players.indices {
                var cards = players[i].taken
                if let t = players[i].target { cards.append(t) }
                var pts = 0
                for (r, g) in Dictionary(grouping: cards, by: \.rank) where g.count >= 2 {
                    let v = applesValue(r)
                    if let t = players[i].target, t.rank == r, g.count >= 3 {
                        pts += g.count == 3 ? 40 : 80
                    } else {
                        pts += g.count == 2 ? v : g.count == 3 ? 2 * v : 4 * v
                    }
                }
                players[i].score += pts
                players[i].handPts = pts
                players[i].note = "\(pts >= 0 ? "+" : "")\(pts) · target \(players[i].target?.text ?? "–")"
            }
            if human.handPts > 0 { sound.chime() }
            banner = "Hand \(handNumber): " + players.map { "\($0.name) \($0.score)" }.joined(separator: " · ")
        case .bluke:
            for i in players.indices {
                let bid = players[i].bid ?? 1
                let t = players[i].tricks
                let pts = t >= bid ? bid * 10 + (t - bid) : -bid * 10
                players[i].score += pts
                players[i].note = "\(pts >= 0 ? "+" : "")\(pts)"
            }
            if human.tricks >= (human.bid ?? 1) { sound.chime() }
            banner = "Hand \(handNumber) of \(Self.blukeSizes.count): " + players.map { "\($0.name) \($0.score)" }.joined(separator: " · ")
        case .fortyFives:
            guard let m = maker, let bid = players[m].bid else { return }
            var pts = [0, 0]
            for s in players.indices { pts[team(s)] += players[s].tricks * 5 }
            if let b = bestTrump { pts[b.team] += 5 }
            let t = team(m)
            let made = pts[t] >= bid
            let bidderGain = made ? (bid == 30 ? 60 : pts[t]) : -bid
            teamScore[t] += bidderGain
            teamScore[1 - t] += pts[1 - t]
            if (made && t == 0) || (!made && t == 1) { sound.chime() }
            banner = "\(teamNames[t]) bid \(bid), took \(pts[t]) — \(made ? "made it" : "went set") (\(bidderGain >= 0 ? "+" : "")\(bidderGain)) · \(teamNames[1 - t]) +\(pts[1 - t])"
        case .put:
            if putFolded { break }
            let t0 = players[0].tricks + players[2].tricks, t1 = players[1].tricks + players[3].tricks
            if t0 == t1 {
                banner = "Nobody wins the hand · \(teamScore[0])–\(teamScore[1])"
                break
            }
            let w = t0 > t1 ? 0 : 1
            if putAccepted { teamScore[w] = max(teamScore[w] + 1, target) } else { teamScore[w] += 1 }
            if w == 0 { sound.chime() }
            banner = "\(teamNames[w]) win the hand\(putAccepted ? " — and the put!" : "") · \(teamScore[0])–\(teamScore[1])"
        case .skat:
            scoreSkat()
        case .trex:
            for i in players.indices {
                players[i].score += players[i].handPts
                players[i].note = players[i].handPts == 0 ? "" : "\(players[i].handPts > 0 ? "+" : "")\(players[i].handPts)"
            }
            if human.handPts > 0 { sound.chime() }
            banner = "\(trexContract?.name ?? ""): " + players.map { "\($0.name) \($0.score)" }.joined(separator: " · ")
        default:
            banner = "Hand \(handNumber): " + players.map { "\($0.name) \($0.score)" }.joined(separator: " · ")
        }
    }

    // MARK: - 304

    /// The best trump suit for the four cards she holds, and the most she'd bid on it.
    private func best304(_ i: Int) -> (Suit, Int) {
        let hand = players[i].hand
        return Suit.allCases.map { s -> (Suit, Int) in
            let cs = hand.filter { $0.suit == s }
            guard !cs.isEmpty else { return (s, 0) }
            let others = hand.filter { $0.suit != s && $0.rank == 11 }.count * 15
            let score = cs.count * 20 + cs.reduce(0) { $0 + points304($1) } + others
            return (s, score >= 80 ? min(250, 160 + (score - 80) / 10 * 10) : 0)
        }.max { $0.1 < $1.1 }!
    }

    private func setup304() async -> Int? {
        var d = deck()
        await deal(4, from: &d)
        guard let m = await auction(start: 160, step: { $0 + 10 }, limit: 300, label: { "\($0)" },
                                    ai: { self.best304($0).1 }, prompt: { "Emerald's bid on her first four cards? (High: \($0 == 0 ? "none" : "\($0)"))" })
        else {
            message = "Everyone passes — the cards are thrown in."
            return nil
        }
        maker = m
        let suit: Suit
        if players[m].isHuman {
            let suits = Suit.allCases.filter { s in human.hand.contains { $0.suit == s } }
            suit = Suit(rawValue: await ask(.bid(suits.map { BidOption(label: "\($0.symbol) \(suitName($0))", value: $0.rawValue) }),
                                            "Emerald won the bid with \(players[m].bid ?? 160). Choose trumps, face down."))!
        } else {
            await wait(0.6)
            suit = best304(m).0
        }
        trump = suit
        trumpHidden = true
        contract = "\(players[m].name) bid \(players[m].bid ?? 160) · trumps hidden" + (m == 0 ? " (\(suit.symbol))" : "")
        message = "\(players[m].name) lays a trump card face down."
        await wait(1.0)
        await deal(4, from: &d)
        return (dealer + 1) % seats
    }

    /// 304: a player who can't follow suit calls for the hidden trump to be shown.
    private func reveal304(_ i: Int) async {
        guard trumpHidden, let first = trick.first, let t = trump,
              !players[i].hand.contains(where: { $0.suit == first.card.suit }) else { return }
        trumpHidden = false
        revealIndex = trick.count
        for k in players.indices { sortHand(k) }
        contract = "\(players[maker ?? 0].name) bid \(players[maker ?? 0].bid ?? 160) · \(t.symbol) trumps"
        message = "\(players[i].name) can't follow — the trump is shown: \(t.symbol) \(suitName(t))!"
        sound.chime()
        await wait(1.4)
    }

    /// A rising auction (304, Skat): each in turn bids higher or passes out. Returns the winner, or nil if all pass.
    private func auction(start: Int, step: @escaping (Int) -> Int, limit: Int, label: @escaping (Int) -> String,
                         ai: @escaping (Int) -> Int, prompt: (Int) -> String, among: [Int]? = nil) async -> Int? {
        var active = among ?? (1...seats).map { (dealer + $0) % seats }
        var high = 0, who: Int?
        var k = 0
        while !Task.isCancelled && !active.isEmpty {
            if active.count == 1 && who == active[0] { break }
            let i = active[k % active.count]
            if who == i {
                k += 1
                continue
            }
            turn = i
            let next = high == 0 ? start : step(high)
            var bid = 0
            if next <= limit {
                if players[i].isHuman {
                    var options = [BidOption(label: "Pass", value: 0)]
                    var v = next
                    while v <= limit && options.count < 6 {
                        options.append(BidOption(label: label(v), value: v))
                        v = step(v)
                    }
                    bid = await ask(.bid(options), prompt(high))
                } else {
                    await wait(0.7)
                    bid = ai(i) >= next ? next : 0
                }
            }
            if bid > 0 {
                high = bid
                who = i
                players[i].bid = bid
                players[i].note = "Bid \(label(bid))"
                message = "\(players[i].name) bids \(label(bid))."
                k += 1
            } else {
                players[i].note = "Pass"
                message = "\(players[i].name) passes."
                active.removeAll { $0 == i }
            }
            sound.card()
        }
        turn = nil
        if let who { players[who].note = "Bid \(label(high))" }
        return who
    }

    // MARK: - 99

    private func setup99() async -> Int? {
        var d = deck()
        await deal(12, from: &d)
        let cycle: [Suit?] = [.clubs, .hearts, .spades, .diamonds, nil]
        trump = cycle[(handNumber - 1) % cycle.count]
        for i in players.indices { sortHand(i) }
        contract = trump.map { "\($0.symbol) \(suitName($0)) are trumps" } ?? "No trumps this hand"
        message = contract! + "."
        await wait(1.0)
        for k in 1...seats {
            let i = (dealer + k) % seats
            turn = i
            let discards: [Card]
            if players[i].isHuman {
                discards = await select("Emerald bids by laying aside three cards: each ♣ = 3 tricks, ♥ = 2, ♠ = 1, ♦ = 0.",
                                        from: human.hand, count: 3...3, button: "Bid")
            } else {
                await wait(0.7)
                discards = ai99Discards(i)
            }
            players[i].hand.removeAll { c in discards.contains(c) }
            let bid = discards.reduce(0) { $0 + code99($1.suit) }
            players[i].bid = bid
            players[i].note = players[i].isHuman ? "Bid \(bid)" : "Bid laid"
            message = "\(players[i].name) lays three cards face down."
            sound.card()
        }
        turn = nil
        return (dealer + 1) % seats
    }

    /// The three cards to lay aside: the bid they make should match the tricks the other nine can take.
    private func ai99Discards(_ i: Int) -> [Card] {
        let h = players[i].hand
        var best: [Card] = Array(h.prefix(3))
        var bestCost = Double.infinity
        for a in 0..<h.count {
            for b in (a + 1)..<h.count {
                for c in (b + 1)..<h.count {
                    let disc = [h[a], h[b], h[c]]
                    let rest = h.filter { !disc.contains($0) }
                    let bid = disc.reduce(0) { $0 + code99($1.suit) }
                    let cost = abs(estimate(rest, trump: trump) - Double(bid)) + Double(disc.reduce(0) { $0 + $1.rank }) / 400
                    if cost < bestCost {
                        bestCost = cost
                        best = disc
                    }
                }
            }
        }
        return best
    }

    // MARK: - Apples

    private func setupApples() async -> Int? {
        var d = deck()
        await deal(13, from: &d)
        guard let won = await bidApples() else {
            message = "Everyone passes — the cards are thrown in."
            return nil
        }
        let (m, n, s) = won
        maker = m
        trump = s
        for i in players.indices { sortHand(i) }
        contract = "\(players[m].name) bid \(n)\(s.symbol) · \(s.symbol) trumps"
        message = "\(players[m].name) wins the bid: \(n) \(suitName(s)). Everyone puts \(n) card\(n == 1 ? "" : "s") in the pile."
        await wait(1.2)
        var pile: [Card] = []
        for k in 0..<seats {
            let i = (m + k) % seats
            turn = i
            let choices = i == m ? players[i].hand.filter { $0.suit == s } : players[i].hand
            let give: [Card]
            if players[i].isHuman {
                give = await select(i == m ? "Put \(n) of Emerald's \(s.symbol) trumps in the pile." : "Put \(n) card\(n == 1 ? "" : "s") in the pile.",
                                    from: choices, count: n...n, button: "To the pile")
            } else {
                await wait(0.5)
                give = Array(choices.sorted { applesKeep($0, i) < applesKeep($1, i) }.prefix(n))
            }
            players[i].hand.removeAll { c in give.contains(c) }
            pile += give
            sound.card()
        }
        pile.shuffle()
        message = "The pile is shuffled and dealt back out."
        for k in 0..<seats {
            players[(m + k) % seats].hand.append(contentsOf: pile[(k * n)..<((k + 1) * n)])
        }
        for i in players.indices { sortHand(i) }
        sound.card()
        await wait(1.0)
        for k in 0..<seats {
            let i = (m + k) % seats
            turn = i
            let t: Card
            if players[i].isHuman {
                t = await select("Choose Emerald's target card. It sits face down and joins her winnings at the end — three of its rank score 40.",
                                 from: human.hand, count: 1...1, button: "Set target").first ?? human.hand[0]
            } else {
                await wait(0.4)
                t = aiTarget(i)
            }
            players[i].hand.removeAll { $0 == t }
            players[i].target = t
            players[i].note = players[i].isHuman ? "Target \(t.text)" : "Target set"
            sound.card()
        }
        turn = nil
        return m
    }

    /// How much she'd like to keep a card in Apples (low = give it away).
    private func applesKeep(_ c: Card, _ i: Int) -> Int {
        let same = players[i].hand.filter { $0.rank == c.rank }.count
        return applesValue(c.rank) + same * 8 + (c.suit == trump ? 20 : 0) + c.rank
    }

    private func aiTarget(_ i: Int) -> Card {
        let hand = players[i].hand
        return hand.max { a, b in
            let ca = hand.filter { $0.rank == a.rank }.count, cb = hand.filter { $0.rank == b.rank }.count
            return (ca, applesValue(a.rank), -order(a)) < (cb, applesValue(b.rank), -order(b))
        }!
    }

    /// Bids are a number and a suit (♠ > ♣ > ♥ > ♦), no more than the cards she holds in it. Three passes after a bid end it.
    private func bidApples() async -> (Int, Int, Suit)? {
        let suitRank: [Suit: Int] = [.diamonds: 0, .hearts: 1, .clubs: 2, .spades: 3]
        let rankSuit: [Int: Suit] = [0: .diamonds, 1: .hearts, 2: .clubs, 3: .spades]
        var high = 0, who: Int?
        var passes = 0
        var k = 1
        while !Task.isCancelled {
            if who == nil && passes == seats { break }
            if who != nil && passes == seats - 1 { break }
            let i = (dealer + k) % seats
            k += 1
            turn = i
            let hand = players[i].hand
            var options: [BidOption] = []
            for s in Suit.allCases {
                let c = hand.filter { $0.suit == s }.count
                guard c > 0 else { continue }
                for n in 1...c where n * 4 + suitRank[s]! > high {
                    options.append(BidOption(label: "\(n)\(s.symbol)", value: n * 4 + suitRank[s]!))
                }
            }
            options.sort { $0.value < $1.value }
            var bid = 0
            if players[i].isHuman {
                if !options.isEmpty {
                    let current = who.map { "\(high / 4)\(rankSuit[high % 4]!.symbol) by \(players[$0].name)" } ?? "none"
                    bid = await ask(.bid([BidOption(label: "Pass", value: 0)] + options),
                                    "Emerald's bid — a number of trumps she'll put in the pile, and the suit. (High: \(current))")
                }
            } else {
                await wait(0.7)
                if let s = Suit.allCases.max(by: { a, b in hand.filter { $0.suit == a }.count < hand.filter { $0.suit == b }.count }) {
                    let maxN = hand.filter { $0.suit == s }.count - 4
                    if maxN >= 1, let o = options.first(where: { rankSuit[$0.value % 4] == s && $0.value / 4 <= maxN }) { bid = o.value }
                }
            }
            if bid > 0 {
                high = bid
                who = i
                passes = 0
                players[i].note = "Bid \(bid / 4)\(rankSuit[bid % 4]!.symbol)"
                message = "\(players[i].name) bids \(bid / 4) \(suitName(rankSuit[bid % 4]!))."
            } else {
                passes += 1
                players[i].note = "Pass"
                message = "\(players[i].name) passes."
            }
            sound.card()
        }
        turn = nil
        guard let who else { return nil }
        return (who, high / 4, rankSuit[high % 4]!)
    }

    // MARK: - Bluke

    private func setupBluke() async -> Int? {
        let n = Self.blukeSizes[min(handNumber, Self.blukeSizes.count) - 1]
        var d = deck()
        await deal(n, from: &d)
        let up = d.removeFirst()
        trump = up.isJoker ? nil : up.suit
        for i in players.indices { sortHand(i) }
        contract = up.isJoker ? "\(n) card\(n == 1 ? "" : "s") · the \(isHiBluke(up) ? "Hi" : "Lo") Bluke is turned — no trumps"
                              : "\(n) card\(n == 1 ? "" : "s") · turned \(up.text) · \(up.suit.symbol) trumps"
        message = up.isJoker ? "A Bluke is turned up — no trumps this hand." : "The \(up.text) is turned — \(suitName(up.suit)) are trumps."
        await wait(1.2)
        for k in 1...seats {
            let i = (dealer + k) % seats
            turn = i
            let bid: Int
            if players[i].isHuman {
                let called = players.compactMap(\.bid).map(String.init).joined(separator: ", ")
                bid = await ask(.bid((1...n).map { BidOption(label: "\($0)", value: $0) }),
                                "Emerald's bid — how many of the \(n) tricks will she take?" + (called.isEmpty ? "" : " (Bids so far: \(called))"))
            } else {
                await wait(0.6)
                bid = max(1, min(n, Int(estimate(players[i].hand, trump: trump).rounded())))
            }
            players[i].bid = bid
            players[i].note = "Bid \(bid)"
            message = "\(players[i].name) bids \(bid)."
            sound.card()
        }
        turn = nil
        return (dealer + 1) % seats
    }

    // MARK: - Forty-fives

    private func setupFortyFives() async -> Int? {
        var d = deck()
        await deal(5, from: &d)
        let kitty = Array(d.prefix(3))
        d.removeFirst(3)
        var high = 0, who: Int?
        for k in 1...seats {
            let i = (dealer + k) % seats
            turn = i
            let stuck = k == seats && who == nil
            var bid = 0
            let levels = [15, 20, 25, 30].filter { $0 > high }
            if players[i].isHuman {
                var options = levels.map { BidOption(label: $0 == 30 ? "30 (all)" : "\($0)", value: $0) }
                if !stuck { options.insert(BidOption(label: "Pass", value: 0), at: 0) }
                if !levels.isEmpty {
                    bid = await ask(.bid(options), stuck ? "Everyone passed — the dealer must bid. Emerald's bid?"
                                                         : "Emerald's bid — 5 a trick, 5 for the best trump. (High: \(high == 0 ? "none" : "\(high)"))")
                }
            } else {
                await wait(0.7)
                let pts = Int(bestSuit(players[i].hand).1 * 5) + 4
                bid = levels.last(where: { $0 <= pts }) ?? 0
                if stuck && bid == 0 { bid = 15 }
            }
            if bid > high {
                high = bid
                who = i
                players[i].bid = bid
                players[i].note = "Bid \(bid)"
                message = "\(players[i].name) bids \(bid)."
            } else {
                players[i].note = "Pass"
                message = "\(players[i].name) passes."
            }
            sound.card()
        }
        guard let m = who else { return nil }
        maker = m
        turn = m
        let suit: Suit
        if players[m].isHuman {
            suit = Suit(rawValue: await ask(.bid(Suit.allCases.map { BidOption(label: "\($0.symbol) \(suitName($0))", value: $0.rawValue) }),
                                            "Emerald won the bid with \(high). Name trumps."))!
        } else {
            await wait(0.6)
            suit = bestSuit(players[m].hand).0
        }
        trump = suit
        contract = "\(players[m].name) bid \(high) · \(suit.symbol) trumps"
        message = "\(players[m].name) names \(suitName(suit)) and takes the kitty."
        players[m].hand += kitty
        for i in players.indices { sortHand(i) }
        sound.card()
        await wait(0.8)
        // The bidder throws out three; everyone else discards what she likes and draws.
        let out: [Card]
        if players[m].isHuman {
            out = await select("Emerald takes the kitty — discard three cards.", from: human.hand, count: 3...3, button: "Discard")
        } else {
            out = Array(players[m].hand.sorted { keep45($0) < keep45($1) }.prefix(3))
        }
        players[m].hand.removeAll { c in out.contains(c) }
        for k in 1...seats {
            let i = (dealer + k) % seats
            guard i != m else { continue }
            turn = i
            let toss: [Card]
            if players[i].isHuman {
                toss = await select("Discard any cards Emerald doesn't want — she draws new ones.", from: human.hand, count: 0...5, button: "Draw")
            } else {
                await wait(0.5)
                toss = players[i].hand.filter { keep45($0) < 50 }
            }
            players[i].hand.removeAll { c in toss.contains(c) }
            let n = min(toss.count, d.count)
            players[i].hand += d.prefix(n)
            d.removeFirst(n)
            players[i].note = "Drew \(n)"
            message = "\(players[i].name) draws \(n)."
            sound.card()
            sortHand(i)
        }
        turn = nil
        return (dealer + 1) % seats
    }

    /// Forty-fives and Twenty-five: how much a card is worth keeping (trumps, then off-suit kings).
    private func keep45(_ c: Card) -> Int {
        if isTrump(c) { return 100 + order(c) }
        return order(c) >= 49 ? 50 + order(c) : order(c)
    }

    // MARK: - Twenty-five

    private func setupTwentyFive() async -> Int? {
        var d = deck()
        await deal(5, from: &d)
        let up = d.removeFirst()
        trump = up.suit
        for i in players.indices { sortHand(i) }
        contract = "Turned \(up.text) · \(up.suit.symbol) trumps"
        message = "The \(up.text) is turned — \(suitName(up.suit)) are trumps."
        await wait(1.2)
        // Robbing: the dealer takes a turned ace; otherwise whoever holds the trump ace may take the turned card.
        let robber: Int? = up.rank == 14 ? dealer : players.indices.first { s in players[s].hand.contains { $0.rank == 14 && $0.suit == up.suit } }
        if let r = robber {
            turn = r
            var rob = true
            if players[r].isHuman {
                rob = await ask(.bid([BidOption(label: "Rob the \(up.text)", value: 1), BidOption(label: "Leave it", value: 0)]),
                                "Emerald may rob the turned \(up.text) — take it and discard a card.") == 1
            }
            if rob {
                players[r].hand.append(up)
                sortHand(r)
                let out: Card
                if players[r].isHuman {
                    out = await select("Discard one card for the \(up.text).", from: human.hand, count: 1...1, button: "Discard").first ?? human.hand[0]
                } else {
                    await wait(0.6)
                    out = players[r].hand.min { keep45($0) < keep45($1) }!
                }
                players[r].hand.removeAll { $0 == out }
                players[r].note = "Robbed"
                message = "\(players[r].name) robs the \(up.text)."
                sound.card()
                await wait(0.8)
            }
        }
        turn = nil
        return (dealer + 1) % seats
    }

    // MARK: - Put

    private func setupPut() async -> Int? {
        var d = deck()
        await deal(3, from: &d)
        contract = "Threes high, then 2, A, K… · no suit to follow"
        return (dealer + 1) % seats
    }

    private func aiWantsToPut(_ i: Int) -> Bool {
        let t = team(i)
        if teamScore[t] + 1 >= target { return false }
        let tricks = players[t].tricks + players[t + 2].tricks
        let big = players[i].hand.filter { order($0) >= 15 }.count
        let good = players[i].hand.filter { order($0) >= 14 }.count
        if (tricks >= 1 && big >= 1) || good >= 2 { return Double.random(in: 0..<1) < 0.7 }
        return Double.random(in: 0..<1) < 0.05
    }

    /// "I put!": the other side folds (the putter's side scores 1) or plays on, and this hand wins the whole game.
    private func callPut(by i: Int) async {
        let t = team(i)
        putBy = t
        players[i].note = "I put!"
        message = "\(players[i].name): \"I put!\""
        sound.chime()
        await wait(1.0)
        let accept: Bool
        if t == 1 {
            turn = 0
            accept = await ask(.bid([BidOption(label: "Play on — for the game", value: 1), BidOption(label: "Fold", value: 0)]),
                               "\(players[i].name) puts! Play on, and this hand wins the game — or fold, and they score 1.") == 1
            turn = i
        } else {
            await wait(0.8)
            let held = [1, 3].flatMap { players[$0].hand }.filter { order($0) >= 15 }.count
            let ahead = players[1].tricks + players[3].tricks > players[0].tricks + players[2].tricks
            accept = held >= 1 || ahead || Double.random(in: 0..<1) < 0.2
        }
        if accept {
            putAccepted = true
            contract = "Put! This hand wins the game"
            message = "Play on! Whoever wins this hand wins the game."
        } else {
            teamScore[t] += 1
            putFolded = true
            handOver = true
            message = "Folded — \(teamNames[t]) score 1."
            banner = "\(teamNames[t]) win the hand on the put · \(teamScore[0])–\(teamScore[1])"
        }
        await wait(1.2)
    }

    // MARK: - Skat

    static let skatValues = [18, 20, 22, 23, 24, 27, 30, 33, 35, 36, 40, 44, 45, 46, 48, 50, 54, 55, 59, 60, 63, 66, 70, 72, 77, 80, 81, 84, 88, 90, 96, 99, 100, 108, 110, 117, 120]

    /// The top trumps in order, for counting matadors.
    private func matadors(_ cards: [Card], _ mode: SkatMode) -> Int {
        var tops = [Suit.clubs, .spades, .hearts, .diamonds].map { Card(rank: 11, suit: $0) }
        if case .suit(let s) = mode { tops += [14, 10, 13, 12, 9, 8, 7].map { Card(rank: $0, suit: s) } }
        let has = tops.map { t in cards.contains { $0.rank == t.rank && $0.suit == t.suit } }
        return has.prefix { $0 == has[0] }.count
    }

    /// The game she'd play with these cards and what it's worth (0: nothing worth bidding on).
    private func skatEval(_ hand: [Card]) -> (SkatMode, Int) {
        let jacks = hand.filter { $0.rank == 11 }.count
        let aces = hand.filter { $0.rank == 14 }.count
        var best: (SkatMode, Int) = (.suit(.clubs), 0)
        for s in Suit.allCases {
            let trumps = jacks + hand.filter { $0.suit == s && $0.rank != 11 }.count
            if trumps >= 6 || (trumps >= 5 && jacks >= 2) || (trumps >= 5 && aces >= 2) {
                let mode = SkatMode.suit(s)
                let v = mode.base * (matadors(hand, mode) + 1)
                if v > best.1 { best = (mode, v) }
            }
        }
        if (jacks >= 3 && aces >= 2) || (jacks == 4 && aces >= 1) {
            let v = 24 * (matadors(hand, .grand) + 1)
            if v > best.1 { best = (.grand, v) }
        }
        if best.1 == 0 && hand.allSatisfy({ $0.rank <= 10 }) {
            let suits = Set(hand.map(\.suit))
            if suits.allSatisfy({ s in hand.contains { $0.suit == s && $0.rank <= 8 } }) { best = (.null, 23) }
        }
        return best
    }

    private func setupSkat() async -> Int? {
        players[dealer].out = true
        players[dealer].note = "Sitting out"
        var d = deck()
        await deal(10, from: &d)
        skat = Array(d.prefix(2))
        let active = (1...3).map { (dealer + $0) % seats }
        guard let m = await auction(start: 18, step: { v in Self.skatValues.first { $0 > v } ?? 999 }, limit: 120, label: { "\($0)" },
                                    ai: { self.skatEval(self.players[$0].hand).1 }, prompt: { "Emerald's bid? (High: \($0 == 0 ? "none" : "\($0)"))" },
                                    among: active)
        else {
            message = "Everyone passes — the cards are thrown in."
            return nil
        }
        maker = m
        skatBid = players[m].bid ?? 18
        declarerCards = players[m].hand + skat
        turn = m
        var pickUp = true
        if players[m].isHuman {
            pickUp = await ask(.bid([BidOption(label: "Pick up the skat", value: 1), BidOption(label: "Play from the hand", value: 0)]),
                               "Emerald won the bid at \(skatBid). Pick up the skat, or play from the hand (worth one more)?") == 1
        } else {
            await wait(0.6)
        }
        skatHand = !pickUp
        if pickUp {
            players[m].hand += skat
            skat = []
            sortHand(m)
            sound.card()
            message = "\(players[m].name) picks up the skat."
            let out: [Card]
            if players[m].isHuman {
                out = await select("Lay two cards back in the skat — their points count for Emerald.", from: human.hand, count: 2...2, button: "Lay away")
            } else {
                await wait(0.6)
                let mode = skatEval(players[m].hand).0
                let saved = skatMode
                skatMode = mode
                let hand = players[m].hand
                var pool = hand.filter { !isTrump($0) && $0.rank != 14 }.sorted { order($0) < order($1) }
                if pool.count < 2 { pool += hand.filter { !pool.contains($0) }.sorted { order($0) < order($1) } }
                out = Array(pool.prefix(2))
                skatMode = saved
            }
            let two = Array(out.prefix(2))
            players[m].hand.removeAll { c in two.contains(c) }
            skat = two
        }
        let mode: SkatMode
        if players[m].isHuman {
            let modes: [SkatMode] = [.suit(.clubs), .suit(.spades), .suit(.hearts), .suit(.diamonds), .grand, .null]
            let k = await ask(.bid(modes.enumerated().map { BidOption(label: "\($1.name) (\($1 == .null ? (skatHand ? 35 : 23) : $1.base))", value: $0) }),
                              "Which game will Emerald play? She must reach her bid of \(skatBid).")
            mode = modes[k]
        } else {
            await wait(0.6)
            let e = skatEval(players[m].hand)
            mode = e.1 > 0 ? e.0 : .suit(Suit.allCases.max { a, b in
                players[m].hand.filter { $0.suit == a }.count < players[m].hand.filter { $0.suit == b }.count }!)
        }
        skatMode = mode
        if case .suit(let s) = mode { trump = s }
        for i in players.indices { sortHand(i) }
        contract = "\(players[m].name) plays \(mode.name)\(skatHand ? " hand" : "") · bid \(skatBid)"
        message = "\(players[m].name) announces \(mode.name)\(skatHand ? " from the hand" : "")!"
        await wait(1.2)
        return active[0]
    }

    private func scoreSkat() {
        guard let m = maker, let mode = skatMode else { return }
        var won: Bool
        var value: Int
        var extras: [String] = []
        if mode == .null {
            won = players[m].tricks == 0
            value = skatHand ? 35 : 23
        } else {
            let pts = (players[m].taken + skat).reduce(0) { $0 + skatPoints($1) }
            won = pts >= 61
            let schneider = pts >= 90 || pts <= 30
            let schwarz = players[m].tricks == 10 || players[m].tricks == 0
            let mats = matadors(declarerCards, mode)
            let mult = mats + 1 + (skatHand ? 1 : 0) + (schneider ? 1 : 0) + (schwarz ? 1 : 0)
            value = mode.base * mult
            extras.append("\(pts) card points")
            extras.append("\(has(declarerCards, mode) ? "with" : "without") \(mats)")
            if schneider { extras.append("schneider") }
            if schwarz { extras.append("schwarz") }
        }
        if value < skatBid {
            won = false
            extras.append("overbid")
            if mode != .null { value = mode.base * Int((Double(skatBid) / Double(mode.base)).rounded(.up)) }
        }
        let gain = won ? value : -2 * value
        players[m].score += gain
        players[m].note = "\(gain >= 0 ? "+" : "")\(gain)"
        if (m == 0) == won { sound.chime() }
        banner = "\(players[m].name) \(won ? "wins" : "loses") \(mode.name)\(skatHand ? " hand" : "") (\(extras.joined(separator: ", "))) · \(gain >= 0 ? "+" : "")\(gain)"
    }

    private func has(_ cards: [Card], _ mode: SkatMode) -> Bool { cards.contains { $0.rank == 11 && $0.suit == .clubs } }

    // MARK: - Trex

    private func setupTrex() async -> Int? {
        let kingdom = (handNumber - 1) / 5
        let owner = (trexFirstOwner + kingdom) % seats
        dealer = owner
        maker = owner
        var d = deck()
        await deal(13, from: &d)
        turn = owner
        let left = trexLeft[owner]
        let c: TrexContract
        if players[owner].isHuman {
            let k = await ask(.bid(left.map { BidOption(label: $0.name, value: $0.rawValue) }),
                              "Emerald's kingdom (\(6 - left.count) of 5). Choose a contract: " + left.map { "\($0.name) — \($0.rule)" }.joined(separator: " · "))
            c = TrexContract(rawValue: k) ?? left[0]
        } else {
            await wait(0.8)
            c = aiTrexChoice(owner, left)
        }
        trexLeft[owner].removeAll { $0 == c }
        trexContract = c
        for i in players.indices { sortHand(i) }
        contract = "\(players[owner].name)'s kingdom · \(c.name): \(c.rule)"
        message = "\(players[owner].name) chooses \(c.name)."
        await wait(1.2)
        turn = nil
        return owner
    }

    private func aiTrexChoice(_ i: Int, _ left: [TrexContract]) -> TrexContract {
        let hand = players[i].hand
        let jacks = hand.filter { $0.rank == 11 || $0.rank == 10 || $0.rank == 12 }.count
        let highs = hand.filter { $0.rank >= 12 }.count
        let bigDiamonds = hand.filter { $0.suit == .diamonds && $0.rank >= 10 }.count
        let queens = hand.filter { $0.rank == 12 }.count
        let hearts = hand.filter { $0.suit == .hearts }.count
        let hasKH = hand.contains { $0.rank == 13 && $0.suit == .hearts }
        let prefs: [(TrexContract, Bool)] = [
            (.trex, jacks >= 4),
            (.collections, highs <= 3),
            (.diamonds, bigDiamonds <= 1),
            (.queens, queens <= 1),
            (.kingOfHearts, !hasKH || hearts >= 5),
        ]
        return prefs.first { left.contains($0.0) && $0.1 }?.0 ?? left.randomElement()!
    }

    func trexPlayable(_ i: Int) -> [Card] {
        players[i].hand.filter { c in
            if let r = layout[c.suit] { return c.rank == r.lowerBound - 1 || c.rank == r.upperBound + 1 }
            return c.rank == 11
        }
    }

    /// Trex: lay cards out from the jacks, up to the aces and down to the 2s. Out first scores 200, then 150, 100, 50.
    private func playTrexLayout(from start: Int) async {
        var i = start
        let places = [200, 150, 100, 50]
        let ordinals = ["first", "second", "third", "fourth"]
        while !Task.isCancelled && finishOrder.count < seats - 1 {
            if players[i].out {
                i = (i + 1) % seats
                continue
            }
            turn = i
            let options = trexPlayable(i)
            if options.isEmpty {
                players[i].note = "Pass"
                message = "\(players[i].name) can't play — she passes."
                await wait(0.6)
            } else {
                let card: Card
                if players[i].isHuman {
                    let id = await ask(.play, "Emerald's turn — lay a jack, or build up or down from one.")
                    card = human.hand.first { $0.id == id } ?? options[0]
                } else {
                    await wait(0.7)
                    card = aiTrex(i, options)
                }
                players[i].hand.removeAll { $0 == card }
                if let r = layout[card.suit] {
                    layout[card.suit] = min(r.lowerBound, card.rank)...max(r.upperBound, card.rank)
                } else {
                    layout[card.suit] = card.rank...card.rank
                }
                players[i].note = ""
                message = "\(players[i].name) lays the \(card.text)."
                sound.card()
                if players[i].hand.isEmpty {
                    players[i].out = true
                    finishOrder.append(i)
                    let k = finishOrder.count - 1
                    players[i].handPts = places[k]
                    players[i].note = "\(ordinals[k].capitalized) +\(places[k])"
                    message += " She's out \(ordinals[k])!"
                    await wait(0.8)
                }
            }
            i = (i + 1) % seats
        }
        if let last = players.indices.first(where: { !players[$0].out }) {
            finishOrder.append(last)
            players[last].handPts = places[seats - 1]
            players[last].note = "Last +\(places[seats - 1])"
            players[last].hand = []
        }
        turn = nil
    }

    private func aiTrex(_ i: Int, _ options: [Card]) -> Card {
        let hand = players[i].hand
        func chain(_ c: Card) -> Int {
            if c.rank == 11 { return 1 + hand.filter { $0.suit == c.suit }.count }
            let dir = c.rank < 11 ? -1 : 1
            var n = 0, r = c.rank + dir
            while hand.contains(where: { $0.suit == c.suit && $0.rank == r }) {
                n += 1
                r += dir
            }
            return n
        }
        let best = options.map(chain).max()!
        return options.filter { chain($0) == best }.randomElement()!
    }

    // MARK: - Newcomer AI

    /// Roughly how many tricks these cards should take with these trumps.
    func estimate(_ hand: [Card], trump t: Suit?) -> Double {
        let saved = trump
        if saved != t { trump = t }
        defer { if trump != saved { trump = saved } }
        var e = 0.0
        for c in hand {
            let l = lane(c), o = order(c)
            let missing = fullCards.filter { lane($0) == l && order($0) > o && !hand.contains($0) }.count
            let len = hand.filter { lane($0) == l }.count
            if isTrump(c) {
                e += missing == 0 ? 1 : missing == 1 ? 0.75 : missing <= 3 ? 0.45 : 0.25
            } else {
                e += missing == 0 ? (len <= 5 ? 0.9 : 0.6) : (missing == 1 && len >= 2 ? 0.45 : 0)
            }
        }
        return e
    }

    private func bestSuit(_ hand: [Card]) -> (Suit, Double) {
        Suit.allCases.map { ($0, estimate(hand, trump: $0)) }.max { $0.1 < $1.1 }!
    }

    /// Does this player want to win tricks right now?
    private func wantsTricks(_ i: Int) -> Bool {
        switch game {
        case .ninetyNine, .bluke:
            return players[i].tricks < (players[i].bid ?? 99)
        case .trex:
            return false
        case .skat:
            return skatMode != .null
        case .apples:
            return trick.reduce(0) { $0 + applesValue($1.card.rank) } >= 0
        default:
            return true
        }
    }

    /// Points a card carries to whoever wins it (for feeding a partner).
    private func points(_ c: Card) -> Int {
        switch game {
        case .threeOhFour: points304(c)
        case .skat: skatPoints(c)
        case .apples: applesValue(c.rank)
        default: 0
        }
    }

    /// What a card costs whoever wins it (for dumping it on someone else).
    private func penalty(_ c: Card) -> Int {
        switch game {
        case .trex:
            switch trexContract {
            case .kingOfHearts: c.rank == 13 && c.suit == .hearts ? 75 * 20 : 0
            case .queens: c.rank == 12 ? 25 * 20 : 0
            case .diamonds: c.suit == .diamonds ? 10 * 20 + c.rank : 0
            default: 0
            }
        case .apples: c.rank <= 5 ? 15 : 0
        default: 0
        }
    }

    func choose(_ i: Int) -> Card {
        let options = legal(i)
        if options.count == 1 { return options[0] }
        let rank = { (c: Card) in (self.isTrump(c) ? 1000 : 0) + self.order(c) }
        let low = { (cards: [Card]) in cards.min { rank($0) < rank($1) }! }
        let high = { (cards: [Card]) in cards.max { rank($0) < rank($1) }! }
        let want = wantsTricks(i)

        if trick.isEmpty {
            if !want {
                let safe = options.filter { penalty($0) == 0 }
                return low(safe.isEmpty ? options : safe)
            }
            if let top = options.first(where: { !isTrump($0) && isMaster($0, i) }) { return top }
            let trumps = options.filter(isTrump)
            if let top = trumps.max(by: { rank($0) < rank($1) }), trumps.count >= 2, isMaster(top, i) { return top }
            let side = options.filter { !isTrump($0) && points($0) <= 3 }
            return low(side.isEmpty ? options : side)
        }

        let active = players.filter { !$0.out }.count
        let current = winning(trick)
        let allyWinning = current.map { $0 != i && allies($0, i) } ?? false
        let winners = options.filter { winning(trick + [(i, $0)]) == i }
        let losers = options.filter { winning(trick + [(i, $0)]) != i }
        if !want {
            if !losers.isEmpty {
                if let p = losers.filter({ penalty($0) > 0 }).max(by: { penalty($0) < penalty($1) }) { return p }
                return high(losers)
            }
            return low(options)
        }
        if allyWinning {
            let last = trick.count == active - 1
            let safe = current.map { w in isMaster(trick.first { $0.seat == w }!.card, i) } ?? false
            let gifts = losers.filter { points($0) > 0 && !isTrump($0) }
            if last || safe, let g = gifts.max(by: { points($0) < points($1) }) { return g }
            let cheap = losers.filter { points($0) <= 0 }
            return low(cheap.isEmpty ? (losers.isEmpty ? options : losers) : cheap)
        }
        if winners.isEmpty {
            return options.min { (points($0), rank($0)) < (points($1), rank($1)) }!
        }
        return low(winners)
    }
}
