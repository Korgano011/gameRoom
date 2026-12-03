import SwiftUI

/// Pitch (the same rules as in Alien Clown Transformation): four players, no partners, six cards each.
/// One round of bidding, starting left of the dealer: pass or bid 2, 3 or 4 — each bid must beat the last,
/// and if everyone passes the dealer is stuck with 2. The bidder leads first, and that card's suit is trump.
/// Follow suit if you can — though you may always trump instead. Points: High (the highest trump dealt) and
/// Low (the lowest trump dealt) go to whoever was dealt them, Jack to whoever wins the jack of trump, and Game
/// to whoever takes the most card points (10s 10, aces 4, kings 3, queens 2, jacks 1; a tie scores nobody).
/// A bidder who falls short is set back by the bid. First to 11 wins.
@Observable final class PitchTable {
    struct Player: Identifiable {
        let id: Int
        var name: String
        var avatar: Avatar
        var isHuman = false
        var isPartner = false
        var hand: [Card] = []
        var won: [Card] = []
        var score = 0
        var note = ""
    }

    static let target = 11

    var players: [Player]
    var trick: [(seat: Int, card: Card)] = []
    var trickWinner: Int?
    var turn: Int?
    var dealer = 3
    var handNumber = 0
    var trump: Suit?
    var bidder: Int?
    var highBid = 0
    var message = "Shuffle up and deal!"
    var banner: String?
    var finished = false
    /// The bids you may make right now (0 = pass), while it's your turn to bid.
    var bidOptions: [Int] = []

    private var playCont: CheckedContinuation<Card, Never>?
    private var bidCont: CheckedContinuation<Int, Never>?
    let sound: Sound
    let pace: Double
    var onFinished: (() -> Void)?

    init(players: [Player], sound: Sound, pace: Double) {
        self.players = players
        self.sound = sound
        self.pace = pace
    }

    var human: Player { players[0] }
    var humanToPlay: Bool { turn == 0 && playCont != nil }
    var humanToBid: Bool { bidCont != nil }
    var legalForHuman: Set<Int> { humanToPlay ? Set(legal(0).map(\.id)) : [] }
    var leaders: [Int] {
        let high = players.map(\.score).max() ?? 0
        return players.indices.filter { players[$0].score == high }
    }

    // MARK: Flow

    func run() async {
        try? await Task.sleep(for: .seconds(1.0))
        sound.speak("Pitch. Let's begin.")
        while !Task.isCancelled {
            await playHand()
            if Task.isCancelled { return }
            if players.contains(where: { $0.score >= Self.target }) { break }
        }
        turn = nil
        trick = []
        let w = leaders
        message = "Game over! " + w.map { players[$0].name }.joined(separator: " & ")
            + " win\(w.count == 1 ? "s" : "") with \(players[w[0]].score) points."
        sound.chime()
        finished = true
        try? await Task.sleep(for: .seconds(3.0))
        onFinished?()
    }

    private func wait(_ s: Double) async {
        try? await Task.sleep(for: .seconds(s / pace))
    }

    private func playHand() async {
        handNumber += 1
        dealer = (dealer + 1) % 4
        trick = []
        trickWinner = nil
        trump = nil
        bidder = nil
        highBid = 0
        var deck = Deck.shuffled()
        for i in players.indices {
            players[i].hand = []
            players[i].won = []
            players[i].note = ""
        }
        for _ in 0..<6 {
            for k in 1...4 { players[(dealer + k) % 4].hand.append(deck.removeLast()) }
        }
        sortHands()
        sound.card()
        message = "Hand \(handNumber). \(players[dealer].name) deals six each."
        await wait(1.0)

        // Bidding: once around, ending with the dealer.
        for k in 1...4 {
            let seat = (dealer + k) % 4
            guard highBid < 4 else { break }
            let stuck = seat == dealer && highBid == 0
            let bids = Array(max(2, highBid + 1)...4)
            turn = seat
            let bid: Int
            if players[seat].isHuman {
                bidOptions = (stuck ? [] : [0]) + bids
                message = stuck ? "Everyone passed — you're stuck with a bid. Choose your bid." : "Your bid: High, Low, Jack and Game are up for grabs."
                bid = await withCheckedContinuation { bidCont = $0 }
                bidOptions = []
            } else {
                await wait(0.8)
                let est = strength(players[seat].hand)
                bid = stuck ? 2 : (est >= bids[0] ? bids[0] : 0)
            }
            if Task.isCancelled { return }
            if bid > highBid { highBid = bid; bidder = seat }
            players[seat].note = bid > 0 ? "Bid \(bid)" : "Pass"
            message = bid > 0 ? "\(players[seat].name) bids \(bid)." : "\(players[seat].name) passes."
            sound.beep()
            await wait(0.6)
        }
        turn = nil
        guard let bidder else { return }
        for i in players.indices where i != bidder { players[i].note = "" }
        message = "\(players[bidder].name) won the bid at \(highBid) and pitches the first card — its suit is trump."
        await wait(1.0)
        let dealt = players.map(\.hand)

        // Six tricks; the bidder's first lead names trump.
        var leader = bidder
        for _ in 0..<6 {
            trick = []
            trickWinner = nil
            for k in 0..<4 {
                let i = (leader + k) % 4
                turn = i
                let card: Card
                if players[i].isHuman {
                    message = trump == nil ? "You won the bid! Lead any card — its suit becomes trump."
                        : trick.isEmpty ? "Your lead. Trump is \(trump!.symbol)."
                        : "Your turn — follow \(trick[0].card.suit.symbol) or trump \(trump!.symbol)."
                    card = await withCheckedContinuation { playCont = $0 }
                } else {
                    await wait(0.7)
                    card = choose(i)
                }
                if Task.isCancelled { return }
                players[i].hand.removeAll { $0.id == card.id }
                trick.append((i, card))
                sound.card()
                if trump == nil {
                    trump = card.suit
                    message = "\(players[i].name) pitches the \(card.text) — \(card.suit.symbol) is trump!"
                    await wait(0.8)
                }
            }
            turn = nil
            let w = winner()
            trickWinner = w
            players[w].won += trick.map(\.card)
            message = "\(players[w].name) takes the trick."
            await wait(1.2)
            leader = w
        }
        trick = []
        trickWinner = nil

        // Scoring: High and Low to whoever was dealt them, Jack to whoever won it, Game to the most card points.
        guard let t = trump else { return }
        var pts = [0, 0, 0, 0]
        var got: [String] = []
        let trumps = dealt.enumerated().flatMap { s, cards in cards.filter { $0.suit == t }.map { (s, $0) } }
        if let hi = trumps.max(by: { $0.1.rank < $1.1.rank }) { pts[hi.0] += 1; got.append("High \(players[hi.0].name)") }
        if let lo = trumps.min(by: { $0.1.rank < $1.1.rank }) { pts[lo.0] += 1; got.append("Low \(players[lo.0].name)") }
        if let j = players.indices.first(where: { players[$0].won.contains { $0.rank == 11 && $0.suit == t } }) {
            pts[j] += 1
            got.append("Jack \(players[j].name)")
        }
        let gamePts = players.map { $0.won.reduce(0) { $0 + Self.gamePoints($1) } }
        if let top = gamePts.max(), gamePts.filter({ $0 == top }).count == 1, let w = gamePts.firstIndex(of: top) {
            pts[w] += 1
            got.append("Game \(players[w].name)")
        }
        let set = pts[bidder] < highBid
        if set { pts[bidder] = -highBid }
        for i in players.indices { players[i].score += pts[i] }
        banner = "Hand \(handNumber): " + got.joined(separator: " · ")
            + (bidder == 0 ? (set ? " · You're set back \(highBid)!" : " · You make your bid!")
                : (set ? " · \(players[bidder].name) is set back \(highBid)!" : " · \(players[bidder].name) makes the bid"))
        if set { sound.razz() } else { sound.chime() }
        await wait(3.5)
        banner = nil
    }

    private func sortHands() {
        for i in players.indices { players[i].hand.sort(by: HeartsTable.handOrder) }
    }

    func bid(_ value: Int) {
        guard let c = bidCont, bidOptions.contains(value) else { return }
        bidCont = nil
        c.resume(returning: value)
    }

    func tap(_ card: Card) {
        guard let c = playCont, legalForHuman.contains(card.id) else { return }
        playCont = nil
        c.resume(returning: card)
    }

    /// Leaving mid-game: answers whatever is pending so the game can wind down.
    func abandon() {
        if let c = bidCont { bidCont = nil; c.resume(returning: bidOptions.first ?? 2) }
        if let c = playCont {
            playCont = nil
            c.resume(returning: legal(0).first ?? Card(rank: 2, suit: .clubs))
        }
    }

    // MARK: Rules

    static func gamePoints(_ c: Card) -> Int {
        switch c.rank {
        case 10: 10
        case 14: 4
        case 13: 3
        case 12: 2
        case 11: 1
        default: 0
        }
    }

    /// Follow suit if you can, but you may always trump instead.
    func legal(_ i: Int) -> [Card] {
        let hand = players[i].hand
        guard let led = trick.first?.card.suit else { return hand }
        let follow = hand.filter { $0.suit == led }
        if follow.isEmpty { return hand }
        return hand.filter { $0.suit == led || $0.suit == trump }
    }

    private func winner(_ plays: [(seat: Int, card: Card)]? = nil) -> Int {
        let plays = plays ?? trick
        let suit = trump.flatMap { t in plays.contains { $0.card.suit == t } ? t : nil } ?? plays[0].card.suit
        return plays.filter { $0.card.suit == suit }.max { $0.card.rank < $1.card.rank }!.seat
    }

    // MARK: Computer players

    private static func bestSuit(_ hand: [Card]) -> Suit {
        Suit.allCases.max { a, b in
            let ca = hand.filter { $0.suit == a }, cb = hand.filter { $0.suit == b }
            return (ca.count, ca.map(\.rank).max() ?? 0) < (cb.count, cb.map(\.rank).max() ?? 0)
        }!
    }

    /// Points a hand expects to make in its best suit.
    private func strength(_ hand: [Card]) -> Int {
        let s = Self.bestSuit(hand)
        let cards = hand.filter { $0.suit == s }
        var e = 0
        if cards.contains(where: { $0.rank == 14 }) { e += 1 }
        if cards.contains(where: { $0.rank <= 3 }) { e += 1 }
        if cards.contains(where: { $0.rank == 11 }) { e += 1 }
        if cards.count >= 3 { e += 1 }
        return e
    }

    private func power(_ c: Card) -> Int { c.rank + (c.suit == trump ? 100 : 0) }

    private func choose(_ i: Int) -> Card {
        let options = legal(i)
        if options.count == 1 { return options[0] }
        guard let t = trump else {
            // Pitching: the highest card of the best suit names trump.
            let s = Self.bestSuit(players[i].hand)
            return options.filter { $0.suit == s }.max { $0.rank < $1.rank }!
        }
        if trick.isEmpty {
            // Lead the top trump to pull the others' trumps, or an off-suit ace; otherwise something low.
            if let top = options.filter({ $0.suit == t }).max(by: { $0.rank < $1.rank }), top.rank >= 13 { return top }
            if let ace = options.first(where: { $0.rank == 14 }) { return ace }
            return options.min { (Self.gamePoints($0), $0.rank) < (Self.gamePoints($1), $1.rank) }!
        }
        let wins = options.filter { winner(trick + [(i, $0)]) == i }
        let trickPoints = trick.reduce(0) { $0 + Self.gamePoints($1.card) }
        let jackOut = trick.contains { $0.card.rank == 11 && $0.card.suit == t }
        if !wins.isEmpty && (trickPoints > 0 || jackOut || trick.count == 3) {
            // Win as cheaply as possible.
            return wins.min { power($0) < power($1) }!
        }
        // Can't (or needn't) win: throw the lowest card that isn't worth points, saving trumps.
        let nonTrump = options.filter { $0.suit != t }
        let pool = nonTrump.isEmpty ? options : nonTrump
        return pool.min { (Self.gamePoints($0), $0.rank) < (Self.gamePoints($1), $1.rank) }!
    }
}

// MARK: - View

struct PitchView: View {
    @Bindable var table: PitchTable
    let day: String
    let felt: Color

    private let spots: [CGPoint] = [CGPoint(x: 0.5, y: 0.88), CGPoint(x: 0.13, y: 0.47), CGPoint(x: 0.5, y: 0.12), CGPoint(x: 0.87, y: 0.47)]
    private let trickSpots: [CGPoint] = [CGPoint(x: 0.5, y: 0.6), CGPoint(x: 0.36, y: 0.47), CGPoint(x: 0.5, y: 0.34), CGPoint(x: 0.64, y: 0.47)]

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(day) · Pitch · Hand \(table.handNumber)")
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                Spacer()
                Text(table.trump.map { "Trump \($0.symbol)" } ?? "Trump ?")
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .foregroundStyle(table.trump?.isRed == true ? .red : .black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.white, in: Capsule())
            }
            .foregroundStyle(.white)
            .padding(.horizontal)

            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    CasinoFelt(felt: felt, size: size)

                    if let b = table.bidder, table.highBid > 0 {
                        Text("\(table.players[b].name) bid \(table.highBid)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.yellow)
                            .position(x: size.width * 0.5, y: size.height * 0.24)
                    }

                    ForEach(table.trick, id: \.card.id) { play in
                        let p = trickSpots[play.seat]
                        CardView(card: play.card, width: min(52, size.width * 0.12))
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
                        .lineLimit(3)
                        .frame(maxWidth: size.width * 0.5)
                        .position(x: size.width * 0.5, y: size.height * 0.74)

                    ForEach(Array(table.players.enumerated()), id: \.offset) { i, player in
                        PitchSeat(player: player, isTurn: table.turn == i, isDealer: table.dealer == i,
                                  leading: table.finished && table.leaders.contains(i))
                            .position(x: size.width * spots[i].x, y: size.height * spots[i].y)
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
        .background(LinearGradient(colors: [Color(red: 0.25, green: 0.05, blue: 0.2), Color(red: 0.08, green: 0.0, blue: 0.1)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .animation(.default, value: table.banner)
    }

    private var yourHand: some View {
        GeometryReader { geo in
            let hand = table.human.hand
            let w = 56.0
            let step = hand.count > 1 ? min(w + 6, (geo.size.width - w) / Double(hand.count - 1)) : 0
            let legal = table.legalForHuman
            HStack(spacing: step - w) {
                ForEach(hand) { card in
                    Button { table.tap(card) } label: {
                        CardView(card: card, dim: table.humanToPlay && !legal.contains(card.id), width: w)
                    }
                    .buttonStyle(.plain)
                    .offset(y: table.humanToPlay && legal.contains(card.id) ? -12 : 0)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .frame(height: 96)
    }

    @ViewBuilder private var actionBar: some View {
        if table.finished {
            Text("The Pitch game is over.")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.white)
        } else if table.humanToBid {
            HStack(spacing: 10) {
                ForEach(table.bidOptions, id: \.self) { b in
                    Button { table.bid(b) } label: {
                        Text(b == 0 ? "Pass" : "Bid \(b)")
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background((b == 0 ? Color.gray : Color.pink).gradient, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            HStack {
                Text(table.humanToPlay ? "Your turn — tap a raised card to play it."
                     : (table.turn.map { "\(table.players[$0].name) is thinking…" } ?? " "))
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
            }
            .frame(minHeight: 46)
        }
    }
}

private struct PitchSeat: View {
    let player: PitchTable.Player
    let isTurn: Bool
    let isDealer: Bool
    let leading: Bool

    var body: some View {
        VStack(spacing: 2) {
            AvatarView(avatar: player.avatar)
                .frame(width: 54, height: 54)
                .background(Circle().fill(Color.white.opacity(0.15)))
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(isTurn ? Color.yellow : (leading ? Color.green : Color.white.opacity(0.4)), lineWidth: isTurn || leading ? 3 : 1))
                .overlay(alignment: .topTrailing) {
                    if isDealer {
                        Text("D")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(width: 18, height: 18)
                            .background(Circle().fill(.white))
                    }
                }
            Text(player.name)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(player.score) of \(PitchTable.target) pts")
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.yellow)
            if !player.note.isEmpty {
                Text(player.note)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(.white.opacity(0.9)))
            }
            if !player.isHuman && !player.hand.isEmpty {
                HStack(spacing: -11) {
                    ForEach(0..<player.hand.count, id: \.self) { _ in
                        CardView(card: Card(rank: 2, suit: .clubs), faceUp: false, width: 14)
                    }
                }
            }
        }
        .frame(width: 104)
    }
}
