import SwiftUI

/// Ninety-Nine, the trick-taking game for three: a 36-card deck (6s up to aces), twelve cards each.
/// Before play, everyone lays three cards face down as their bid — each card counts by its suit
/// (♦ 0, ♠ 1, ♥ 2, ♣ 3), so a bid can be anything from 0 to 9. The other nine cards are played out in tricks.
/// Score 1 point a trick, plus a bonus for taking exactly your bid: 30 if you're the only one who does,
/// 20 each if two do, 10 each if all three do. Trumps for the next deal depend on how many made their bids
/// (3 → ♣, 2 → ♥, 1 → ♠, 0 → ♦); the first deal is clubs. First to 100 points wins.
@Observable final class NinetyNineTable {
    struct Player: Identifiable {
        let id: Int
        var name: String
        var avatar: Avatar
        var isHuman = false
        var isPartner = false
        var hand: [Card] = []
        /// The three cards laid face down as the bid.
        var bidCards: [Card] = []
        var tricks = 0
        var score = 0
        var bid: Int { bidCards.reduce(0) { $0 + NinetyNineTable.bidValue($1.suit) } }
        var made: Bool { bidCards.count == 3 && tricks == bid }
    }

    static let target = 100
    static let tricksPerHand = 9

    /// What a bid card is worth: diamonds 0, spades 1, hearts 2, clubs 3.
    static func bidValue(_ s: Suit) -> Int {
        switch s {
        case .diamonds: 0
        case .spades: 1
        case .hearts: 2
        case .clubs: 3
        }
    }

    /// Trumps for the next deal, by how many players made their bids.
    static func trump(forMade n: Int) -> Suit {
        switch n {
        case 3: .clubs
        case 2: .hearts
        case 1: .spades
        default: .diamonds
        }
    }

    /// Seated clockwise: 0 you (bottom), 1 left, 2 right.
    var players: [Player]
    var trick: [(seat: Int, card: Card)] = []
    var trickWinner: Int?
    var turn: Int?
    var dealer = 2
    var handNumber = 0
    var trump = Suit.clubs
    var message = "Shuffle up and deal!"
    var banner: String?
    var finished = false
    /// True while everyone is choosing their bid cards.
    var bidding = false
    /// Your bid cards while you're choosing them.
    var selected: Set<Int> = []

    private var playCont: CheckedContinuation<Card, Never>?
    private var bidCont: CheckedContinuation<Void, Never>?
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
    /// The bid your selected cards make.
    var selectedBid: Int {
        human.hand.filter { selected.contains($0.id) }.reduce(0) { $0 + Self.bidValue($1.suit) }
    }
    var leaders: [Int] {
        let high = players.map(\.score).max() ?? 0
        return players.indices.filter { players[$0].score == high }
    }

    // MARK: Flow

    func run() async {
        try? await Task.sleep(for: .seconds(1.0))
        sound.speak("Ninety-Nine. Let's begin.")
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
        dealer = (dealer + 1) % 3
        trick = []
        trickWinner = nil
        selected = []
        var deck = Deck.shuffled().filter { $0.rank >= 6 }
        for i in players.indices {
            players[i].hand = []
            players[i].bidCards = []
            players[i].tricks = 0
        }
        message = "Hand \(handNumber) · \(trump.symbol) are trumps. \(players[dealer].name) deals."
        for _ in 0..<12 {
            for k in 1...3 { players[(dealer + k) % 3].hand.append(deck.removeLast()) }
            sound.card()
            await wait(0.06)
        }
        sortHands()

        // The bid: everyone lays three cards face down.
        bidding = true
        message = "Choose three cards to lay down as your bid: ♦ 0 · ♠ 1 · ♥ 2 · ♣ 3. Trumps are \(trump.symbol)."
        for i in players.indices where !players[i].isHuman {
            let pick = chooseBid(i)
            players[i].bidCards = pick
            players[i].hand.removeAll { c in pick.contains { $0.id == c.id } }
        }
        await withCheckedContinuation { bidCont = $0 }
        if Task.isCancelled { bidding = false; return }
        let mine = human.hand.filter { selected.contains($0.id) }
        let laid = mine.count == 3 ? mine : chooseBid(0)
        let laidIDs = Set(laid.map(\.id))
        players[0].bidCards = laid
        players[0].hand.removeAll { laidIDs.contains($0.id) }
        selected = []
        bidding = false
        sound.card()
        message = "Bids are down. You bid \(human.bid)."
        await wait(1.0)

        var leader = (dealer + 1) % 3
        for _ in 0..<Self.tricksPerHand {
            trick = []
            trickWinner = nil
            for k in 0..<3 {
                let i = (leader + k) % 3
                turn = i
                let card: Card
                if players[i].isHuman {
                    message = trick.isEmpty
                        ? "Your lead. You bid \(human.bid) and have \(human.tricks)."
                        : "Your turn — follow \(trick[0].card.suit.symbol) if you can."
                    card = await withCheckedContinuation { playCont = $0 }
                } else {
                    await wait(0.7)
                    card = choose(i)
                }
                if Task.isCancelled { return }
                players[i].hand.removeAll { $0.id == card.id }
                trick.append((i, card))
                sound.card()
            }
            turn = nil
            let w = winner()
            players[w].tricks += 1
            trickWinner = w
            message = "\(players[w].name) takes the trick (\(players[w].tricks))."
            await wait(1.2)
            leader = w
        }
        trick = []
        trickWinner = nil

        // Scoring.
        let makers = players.indices.filter { players[$0].made }
        let bonus = [0, 30, 20, 10][makers.count]
        for i in players.indices {
            players[i].score += players[i].tricks + (players[i].made ? bonus : 0)
        }
        banner = "Hand \(handNumber): " + players.map { p in
            "\(p.name) bid \(p.bid), took \(p.tricks)" + (p.made ? " ✓ +\(p.tricks + bonus)" : " · +\(p.tricks)")
        }.joined(separator: " · ")
        if makers.contains(0) { sound.chime() }
        trump = Self.trump(forMade: makers.count)
        await wait(3.5)
        banner = nil
    }

    private func sortHands() {
        for i in players.indices { players[i].hand.sort(by: HeartsTable.handOrder) }
    }

    func toggleBid(_ card: Card) {
        guard humanToBid else { return }
        if selected.contains(card.id) { selected.remove(card.id) }
        else if selected.count < 3 { selected.insert(card.id) }
        sound.beep()
    }

    func confirmBid() {
        guard let c = bidCont, selected.count == 3 else { return }
        bidCont = nil
        c.resume()
    }

    func tap(_ card: Card) {
        if humanToBid { toggleBid(card); return }
        guard let c = playCont, legalForHuman.contains(card.id) else { return }
        playCont = nil
        c.resume(returning: card)
    }

    /// Leaving mid-game: answers whatever is pending so the game can wind down.
    func abandon() {
        if let c = bidCont { bidCont = nil; c.resume() }
        if let c = playCont {
            playCont = nil
            c.resume(returning: legal(0).first ?? human.hand.first ?? Card(rank: 6, suit: .clubs))
        }
    }

    // MARK: Rules

    func legal(_ i: Int) -> [Card] {
        let hand = players[i].hand
        guard let led = trick.first?.card.suit else { return hand }
        let follow = hand.filter { $0.suit == led }
        return follow.isEmpty ? hand : follow
    }

    private func winner(_ plays: [(seat: Int, card: Card)]? = nil) -> Int {
        let plays = plays ?? trick
        let suit = plays.contains { $0.card.suit == trump } ? trump : plays[0].card.suit
        return plays.filter { $0.card.suit == suit }.max { $0.card.rank < $1.card.rank }!.seat
    }

    // MARK: Computer players

    /// A rough guess at how many of the nine tricks a hand will take.
    private func estimate(_ hand: [Card]) -> Double {
        let bySuit = Dictionary(grouping: hand, by: \.suit)
        let trumps = bySuit[trump]?.count ?? 0
        var est = 0.0
        for (suit, cards) in bySuit {
            let n = cards.count
            for c in cards {
                switch c.rank {
                case 14: est += suit == trump ? 1 : 0.9
                case 13: est += n >= 2 ? 0.65 : 0.25
                case 12: est += n >= 3 ? 0.35 : 0.1
                default: break
                }
            }
            if suit == trump { est += Double(max(0, n - 2)) * 0.6 }
            else if n <= 1 && trumps >= 2 { est += 0.35 }
        }
        return est
    }

    /// Tries every way to lay down three cards and keeps the one whose bid best matches what's left.
    private func chooseBid(_ i: Int) -> [Card] {
        let hand = players[i].hand
        var best: [Card] = Array(hand.prefix(3))
        var bestScore = Double.infinity
        for a in 0..<hand.count {
            for b in (a + 1)..<hand.count {
                for c in (b + 1)..<hand.count {
                    let pick = [hand[a], hand[b], hand[c]]
                    let ids = Set(pick.map(\.id))
                    let rest = hand.filter { !ids.contains($0.id) }
                    let bid = pick.reduce(0) { $0 + Self.bidValue($1.suit) }
                    // Close to the estimate, and don't throw away good cards to make the number.
                    let wasted = pick.reduce(0.0) { $0 + ($1.rank >= 13 || $1.suit == trump ? 0.4 : 0) }
                    let score = abs(estimate(rest) - Double(bid)) + wasted + Double.random(in: 0...0.2)
                    if score < bestScore { bestScore = score; best = pick }
                }
            }
        }
        return best
    }

    private func strength(_ c: Card) -> Int { c.rank + (c.suit == trump ? 20 : 0) }

    private func choose(_ i: Int) -> Card {
        let options = legal(i)
        if options.count == 1 { return options[0] }
        let wantMore = players[i].tricks < players[i].bid
        let lowest = options.min { strength($0) < strength($1) }!
        let highest = options.max { strength($0) < strength($1) }!

        if trick.isEmpty {
            guard wantMore else { return lowest }
            if let ace = options.first(where: { $0.rank == 14 && $0.suit != trump }) { return ace }
            return highest
        }
        let wins = options.filter { winner(trick + [(i, $0)]) == i }
        let loses = options.filter { winner(trick + [(i, $0)]) != i }
        if wantMore {
            guard !wins.isEmpty else { return lowest }
            return trick.count == 2 ? wins.min { strength($0) < strength($1) }! : wins.max { strength($0) < strength($1) }!
        }
        // Already made the bid: duck with the highest card that still loses.
        if let duck = loses.max(by: { strength($0) < strength($1) }) { return duck }
        return lowest
    }
}

struct NinetyNineView: View {
    @Bindable var table: NinetyNineTable
    let day: String
    let felt: Color

    private let spots: [CGPoint] = [CGPoint(x: 0.5, y: 0.87), CGPoint(x: 0.14, y: 0.3), CGPoint(x: 0.86, y: 0.3)]
    private let trickSpots: [CGPoint] = [CGPoint(x: 0.5, y: 0.58), CGPoint(x: 0.38, y: 0.42), CGPoint(x: 0.62, y: 0.42)]

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(day) · Ninety-Nine · Hand \(table.handNumber)")
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                Spacer()
                Text("Trump \(table.trump.symbol)")
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .foregroundStyle(table.trump.isRed ? .red : .black)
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
                        .position(x: size.width * 0.5, y: size.height * 0.73)

                    ForEach(Array(table.players.enumerated()), id: \.offset) { i, player in
                        NinetyNineSeat(player: player, isTurn: table.turn == i, isDealer: table.dealer == i,
                                       leading: table.finished && table.leaders.contains(i), showBid: player.isHuman)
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
            let w = 50.0
            let step = hand.count > 1 ? min(w + 2, (geo.size.width - w) / Double(hand.count - 1)) : 0
            let legal = table.legalForHuman
            HStack(spacing: step - w) {
                ForEach(hand) { card in
                    let picked = table.selected.contains(card.id)
                    Button { table.tap(card) } label: {
                        CardView(card: card, dim: table.humanToPlay && !legal.contains(card.id), width: w)
                            .overlay(alignment: .top) {
                                if picked {
                                    Text("BID \(NinetyNineTable.bidValue(card.suit))")
                                        .font(.system(size: 9, weight: .black, design: .rounded))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 4)
                                        .background(Color.yellow, in: Capsule())
                                        .offset(y: -8)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .offset(y: picked || (table.humanToPlay && legal.contains(card.id)) ? -12 : 0)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .frame(height: 90)
    }

    @ViewBuilder private var actionBar: some View {
        if table.finished {
            Text("The Ninety-Nine game is over.")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.white)
        } else if table.humanToBid {
            VStack(spacing: 6) {
                Text("Tap 3 cards to bid with: ♦ = 0 · ♠ = 1 · ♥ = 2 · ♣ = 3")
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                Button { table.confirmBid() } label: {
                    Text(table.selected.count == 3 ? "Bid \(table.selectedBid) tricks" : "Pick \(3 - table.selected.count) more")
                        .font(.system(.headline, design: .rounded, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(Color.pink.gradient, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .disabled(table.selected.count != 3)
                .opacity(table.selected.count == 3 ? 1 : 0.6)
            }
        } else {
            HStack {
                Text(table.humanToPlay ? "Your turn — tap a raised card. You bid \(table.human.bid) and have \(table.human.tricks)."
                     : (table.turn.map { "\(table.players[$0].name) is thinking…" } ?? " "))
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
            }
            .frame(minHeight: 46)
        }
    }
}

private struct NinetyNineSeat: View {
    let player: NinetyNineTable.Player
    let isTurn: Bool
    let isDealer: Bool
    let leading: Bool
    let showBid: Bool

    var body: some View {
        VStack(spacing: 2) {
            AvatarView(avatar: player.avatar)
                .frame(width: 58, height: 58)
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
            Text("\(player.score) pts · " + (player.bidCards.isEmpty ? "bidding" : "bid \(showBid ? "\(player.bid)" : "?") · \(player.tricks) won"))
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.yellow)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !player.bidCards.isEmpty {
                HStack(spacing: -8) {
                    ForEach(player.bidCards) { c in
                        CardView(card: c, faceUp: showBid, width: 16)
                    }
                }
            }
            if !player.isHuman && !player.hand.isEmpty {
                HStack(spacing: -11) {
                    ForEach(0..<player.hand.count, id: \.self) { _ in
                        CardView(card: Card(rank: 2, suit: .clubs), faceUp: false, width: 14)
                    }
                }
            }
        }
        .frame(width: 120)
    }
}
