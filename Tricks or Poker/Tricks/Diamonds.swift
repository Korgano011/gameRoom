import SwiftUI

/// Diamonds (the same rules as in Alien Clown Transformation): four players, a 60-card deck numbered 1–15 in
/// each suit, ten cards each, no trump. Follow suit if you can; the highest card of the suit led wins.
/// Every suit has an action:
///   ♦ put a diamond in your vault · ♥ put a diamond in your showroom
///   ♠ move a diamond from your showroom to your vault · ♣ steal a showroom diamond from another player.
/// Winning a trick triggers the action of the suit led; playing off-suit (because you can't follow) triggers the
/// action of the card you played. After ten tricks, whoever took the most cards of a suit (no ties) gets that
/// suit's action, and anyone who took no tricks gets two ♦ actions. Vault diamonds are worth 2, showroom
/// diamonds 1. Diamonds carry over; after four rounds the most points wins.
@Observable final class DiamondsTable {
    struct Player: Identifiable {
        let id: Int
        var name: String
        var avatar: Avatar
        var isHuman = false
        var isPartner = false
        var hand: [Card] = []
        var vault = 0
        var showroom = 0
        var tricks = 0
        /// Cards won in tricks this round.
        var won: [Card] = []
        var points: Int { vault * 2 + showroom }
    }

    static let rounds = 4
    static let actionOrder: [Suit] = [.diamonds, .hearts, .spades, .clubs]

    static func actionText(_ s: Suit) -> String {
        switch s {
        case .diamonds: "♦ a diamond into the vault"
        case .hearts: "♥ a diamond into the showroom"
        case .spades: "♠ move a showroom diamond to the vault"
        case .clubs: "♣ steal a showroom diamond"
        }
    }

    var players: [Player]
    var trick: [(seat: Int, card: Card)] = []
    var trickWinner: Int?
    var turn: Int?
    var dealer = 3
    var round = 0
    var message = "Shuffle up and deal!"
    var banner: String?
    var finished = false
    /// ♣: the players you may steal from, while you're choosing.
    var stealChoices: [Int] = []

    private var playCont: CheckedContinuation<Card, Never>?
    private var stealCont: CheckedContinuation<Int, Never>?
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
    var humanToSteal: Bool { stealCont != nil }
    var legalForHuman: Set<Int> { humanToPlay ? Set(legal(0).map(\.id)) : [] }
    var leaders: [Int] {
        let high = players.map(\.points).max() ?? 0
        return players.indices.filter { players[$0].points == high }
    }

    // MARK: Flow

    func run() async {
        try? await Task.sleep(for: .seconds(1.0))
        sound.speak("Diamonds. Let's begin.")
        while !Task.isCancelled && round < Self.rounds {
            await playRound()
        }
        if Task.isCancelled { return }
        turn = nil
        trick = []
        let w = leaders
        message = "Game over! " + w.map { players[$0].name }.joined(separator: " & ")
            + " win\(w.count == 1 ? "s" : "") with \(players[w[0]].points) points."
        sound.chime()
        finished = true
        try? await Task.sleep(for: .seconds(3.0))
        onFinished?()
    }

    private func wait(_ s: Double) async {
        try? await Task.sleep(for: .seconds(s / pace))
    }

    private func playRound() async {
        round += 1
        dealer = (dealer + 1) % 4
        trick = []
        trickWinner = nil
        let deck = (1...15).flatMap { n in Suit.allCases.map { Card(rank: n, suit: $0) } }.shuffled()
        for i in players.indices {
            players[i].hand = Array(deck[(i * 10)..<(i * 10 + 10)]).sorted { ($0.suit.rawValue, $0.rank) < ($1.suit.rawValue, $1.rank) }
            players[i].tricks = 0
            players[i].won = []
        }
        sound.card()
        message = "Round \(round) of \(Self.rounds) · no trump · every suit has an action. \(players[dealer].name) deals."
        await wait(1.2)

        var leader = (dealer + 1) % 4
        for _ in 0..<10 {
            trick = []
            trickWinner = nil
            for k in 0..<4 {
                let i = (leader + k) % 4
                turn = i
                let card: Card
                if players[i].isHuman {
                    message = trick.isEmpty ? "Your lead." : "Your turn — follow \(trick[0].card.suit.symbol) if you can."
                    card = await withCheckedContinuation { playCont = $0 }
                } else {
                    await wait(0.7)
                    card = choose(i)
                }
                if Task.isCancelled { return }
                players[i].hand.removeAll { $0.id == card.id }
                trick.append((i, card))
                sound.card()
                // Can't follow suit: the card's own action, right away.
                if trick.count > 1 && card.suit != trick[0].card.suit {
                    await action(card.suit, i, "can't follow")
                    if Task.isCancelled { return }
                }
            }
            turn = nil
            let led = trick[0].card.suit
            let w = trick.filter { $0.card.suit == led }.max { $0.card.rank < $1.card.rank }!.seat
            trickWinner = w
            players[w].tricks += 1
            players[w].won += trick.map(\.card)
            await action(led, w, "wins the trick")
            if Task.isCancelled { return }
            leader = w
        }
        trick = []
        trickWinner = nil

        // Majorities: the most cards taken in a suit (no ties) earns that suit's action.
        var majorities: [String] = []
        for s in Self.actionOrder {
            let counts = players.map { $0.won.filter { $0.suit == s }.count }
            let top = counts.max() ?? 0
            guard top > 0, counts.filter({ $0 == top }).count == 1, let seat = counts.firstIndex(of: top) else { continue }
            majorities.append("\(s.symbol) \(players[seat].name)")
            await action(s, seat, "has the most \(s.symbol)")
            if Task.isCancelled { return }
        }
        // No tricks at all: two ♦ actions.
        let shutOut = players.indices.filter { players[$0].tricks == 0 }
        for seat in shutOut {
            await action(.diamonds, seat, "took no tricks")
            await action(.diamonds, seat, "took no tricks")
        }
        banner = "Round \(round): majorities " + (majorities.isEmpty ? "none" : majorities.joined(separator: ", "))
            + " · " + players.map { "\($0.name) \($0.points)" }.joined(separator: " · ")
        await wait(3.5)
        banner = nil
    }

    /// A suit's action for one player.
    private func action(_ suit: Suit, _ seat: Int, _ why: String) async {
        let who = players[seat].name
        switch suit {
        case .diamonds:
            players[seat].vault += 1
            message = "\(who) \(why): ♦ a diamond goes straight into the vault."
            sound.chime()
        case .hearts:
            players[seat].showroom += 1
            message = "\(who) \(why): ♥ a diamond for the showroom."
            sound.chime()
        case .spades:
            if players[seat].showroom > 0 {
                players[seat].showroom -= 1
                players[seat].vault += 1
                message = "\(who) \(why): ♠ a showroom diamond is locked in the vault."
                sound.chime()
            } else {
                message = "\(who) \(why): ♠ but the showroom is empty."
            }
        case .clubs:
            let targets = players.indices.filter { $0 != seat && players[$0].showroom > 0 }
            if targets.isEmpty {
                message = "\(who) \(why): ♣ but nobody has a showroom diamond to steal."
            } else {
                var victim = targets.max { players[$0].points < players[$1].points }!
                if players[seat].isHuman && targets.count > 1 {
                    stealChoices = targets
                    message = "♣ Steal a showroom diamond — tap whose."
                    victim = await withCheckedContinuation { stealCont = $0 }
                    stealChoices = []
                }
                players[victim].showroom -= 1
                players[seat].showroom += 1
                message = "\(who) \(why): ♣ steals a diamond from \(players[victim].name)'s showroom!"
                sound.razz()
            }
        }
        await wait(1.1)
    }

    func tap(_ card: Card) {
        guard let c = playCont, legalForHuman.contains(card.id) else { return }
        playCont = nil
        c.resume(returning: card)
    }

    func steal(from seat: Int) {
        guard let c = stealCont, stealChoices.contains(seat) else { return }
        stealCont = nil
        c.resume(returning: seat)
    }

    /// Leaving mid-game: answers whatever is pending so the game can wind down.
    func abandon() {
        if let c = stealCont { stealCont = nil; c.resume(returning: stealChoices.first ?? 1) }
        if let c = playCont {
            playCont = nil
            c.resume(returning: legal(0).first ?? Card(rank: 1, suit: .clubs))
        }
    }

    func legal(_ i: Int) -> [Card] {
        let hand = players[i].hand
        guard let led = trick.first?.card.suit else { return hand }
        let follow = hand.filter { $0.suit == led }
        return follow.isEmpty ? hand : follow
    }

    // MARK: Computer players

    private func choose(_ i: Int) -> Card {
        let options = legal(i)
        if options.count == 1 { return options[0] }
        guard let first = trick.first else {
            // Lead the highest card held: the best chance to win the trick and its action.
            return options.max { $0.rank < $1.rank }!
        }
        let led = first.card.suit
        if !options.contains(where: { $0.suit == led }) {
            // Off-suit: throw the suit whose action helps most, giving up the lowest card of it.
            let robbable = players.indices.contains { $0 != i && players[$0].showroom > 0 }
            func worth(_ s: Suit) -> Int {
                switch s {
                case .spades: players[i].showroom > 0 ? 3 : 0
                case .hearts: 2
                case .diamonds: 4
                case .clubs: robbable ? 3 : 0
                }
            }
            return options.max { (worth($0.suit), -$0.rank) < (worth($1.suit), -$1.rank) }!
        }
        let best = trick.filter { $0.card.suit == led }.map(\.card.rank).max() ?? 0
        let beating = options.filter { $0.rank > best }
        if let cheapest = beating.min(by: { $0.rank < $1.rank }) { return cheapest }
        return options.min { $0.rank < $1.rank }!
    }
}

// MARK: - View

/// A Diamonds card: a big number and its suit.
struct DiamondsCardView: View {
    let card: Card
    var dim = false
    var width: CGFloat = 50

    var body: some View {
        let color: Color = card.suit.isRed ? .red : .black
        ZStack {
            RoundedRectangle(cornerRadius: width * 0.1).fill(.white)
            VStack(spacing: 0) {
                HStack {
                    Text("\(card.rank)").font(.system(size: width * 0.26, weight: .heavy, design: .rounded))
                    Spacer()
                }
                Spacer()
            }
            .padding(width * 0.07)
            Text(card.suit.symbol)
                .font(.system(size: width * 0.46))
                .offset(y: width * 0.14)
        }
        .foregroundStyle(color)
        .frame(width: width, height: width * 1.42)
        .opacity(dim ? 0.45 : 1)
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
    }
}

struct DiamondsView: View {
    @Bindable var table: DiamondsTable
    let day: String
    let felt: Color

    private let spots: [CGPoint] = [CGPoint(x: 0.5, y: 0.88), CGPoint(x: 0.13, y: 0.47), CGPoint(x: 0.5, y: 0.12), CGPoint(x: 0.87, y: 0.47)]
    private let trickSpots: [CGPoint] = [CGPoint(x: 0.5, y: 0.6), CGPoint(x: 0.36, y: 0.47), CGPoint(x: 0.5, y: 0.34), CGPoint(x: 0.64, y: 0.47)]

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(day) · Diamonds · Round \(table.round) of \(DiamondsTable.rounds)")
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                Spacer()
                Text("No trump")
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.white, in: Capsule())
            }
            .foregroundStyle(.white)
            .padding(.horizontal)

            legend
                .padding(.horizontal)

            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    CasinoFelt(felt: felt, size: size)

                    ForEach(table.trick, id: \.card.id) { play in
                        let p = trickSpots[play.seat]
                        DiamondsCardView(card: play.card, width: min(50, size.width * 0.12))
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
                        Button { table.steal(from: i) } label: {
                            DiamondsSeat(player: player, isTurn: table.turn == i, isDealer: table.dealer == i,
                                         leading: table.finished && table.leaders.contains(i),
                                         stealable: table.stealChoices.contains(i))
                        }
                        .buttonStyle(.plain)
                        .disabled(!table.stealChoices.contains(i))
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

            HStack {
                Text(table.finished ? "The Diamonds game is over."
                     : table.humanToSteal ? "♣ Tap a glowing player to steal one of their showroom diamonds."
                     : table.humanToPlay ? "Your turn — tap a raised card to play it."
                     : (table.turn.map { "\(table.players[$0].name) is thinking…" } ?? " "))
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
            }
            .frame(minHeight: 40)
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .background(LinearGradient(colors: [Color(red: 0.25, green: 0.05, blue: 0.2), Color(red: 0.08, green: 0.0, blue: 0.1)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .animation(.default, value: table.banner)
    }

    private var legend: some View {
        HStack(spacing: 10) {
            ForEach(DiamondsTable.actionOrder, id: \.self) { s in
                Text(s == .diamonds ? "♦ vault" : s == .hearts ? "♥ showroom" : s == .spades ? "♠ show→vault" : "♣ steal")
                    .foregroundStyle(s.isRed ? Color(red: 1, green: 0.5, blue: 0.55) : .white)
            }
            Spacer()
            Text("Vault 2 pts · Showroom 1")
                .foregroundStyle(.yellow)
        }
        .font(.system(size: 11, weight: .bold, design: .rounded))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private var yourHand: some View {
        GeometryReader { geo in
            let hand = table.human.hand
            let w = 52.0
            let step = hand.count > 1 ? min(w + 4, (geo.size.width - w) / Double(hand.count - 1)) : 0
            let legal = table.legalForHuman
            HStack(spacing: step - w) {
                ForEach(hand) { card in
                    Button { table.tap(card) } label: {
                        DiamondsCardView(card: card, dim: table.humanToPlay && !legal.contains(card.id), width: w)
                    }
                    .buttonStyle(.plain)
                    .offset(y: table.humanToPlay && legal.contains(card.id) ? -12 : 0)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .frame(height: 90)
    }
}

private struct DiamondsSeat: View {
    let player: DiamondsTable.Player
    let isTurn: Bool
    let isDealer: Bool
    let leading: Bool
    let stealable: Bool

    var body: some View {
        VStack(spacing: 2) {
            AvatarView(avatar: player.avatar)
                .frame(width: 54, height: 54)
                .background(Circle().fill(Color.white.opacity(0.15)))
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(stealable ? Color.green : isTurn ? Color.yellow : (leading ? Color.green : Color.white.opacity(0.4)),
                                               lineWidth: isTurn || leading || stealable ? 3 : 1))
                .shadow(color: stealable ? .green : .clear, radius: 8)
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
            HStack(spacing: 6) {
                Label("\(player.vault)", systemImage: "lock.fill")
                Label("\(player.showroom)", systemImage: "diamond.fill")
            }
            .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(Color(red: 0.6, green: 0.9, blue: 1))
            Text("\(player.points) pts · \(player.tricks) tricks")
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.yellow)
                .lineLimit(1)
            if !player.isHuman && !player.hand.isEmpty {
                HStack(spacing: -11) {
                    ForEach(0..<player.hand.count, id: \.self) { _ in
                        CardView(card: Card(rank: 2, suit: .clubs), faceUp: false, width: 14)
                    }
                }
            }
        }
        .frame(width: 110)
    }
}
