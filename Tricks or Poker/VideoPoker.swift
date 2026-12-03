import SwiftUI

struct PayRow: Identifiable {
    let hand: VPHand
    let name: String
    /// Coins paid per coin bet.
    let pays: Int
    /// What 5 coins pays, when it isn't simply 5 × `pays` (the royal's max-bet bonus).
    var maxPays: Int? = nil

    var id: VPHand { hand }

    func payout(coins: Int) -> Int {
        if coins == 5, let maxPays { return maxPays }
        return pays * coins
    }
}

/// The four machines you can play when you're out of chips.
enum VPGame: String, CaseIterable, Identifiable {
    case jacks, joker, doubleJoker, deuces, oneEyedJacks

    var id: String { rawValue }

    var title: String {
        switch self {
        case .jacks: "Jacks or Better"
        case .joker: "Joker Poker"
        case .doubleJoker: "Double Joker Poker"
        case .deuces: "Deuces Wild"
        case .oneEyedJacks: "One-Eyed Jacks"
        }
    }

    /// A shorter name for the game picker.
    var shortTitle: String {
        switch self {
        case .jacks: "Jacks"
        case .joker: "Joker"
        case .doubleJoker: "2 Jokers"
        case .deuces: "Deuces"
        case .oneEyedJacks: "1-Eyed Jacks"
        }
    }

    var jokers: Int {
        switch self {
        case .joker: 1
        case .doubleJoker: 2
        default: 0
        }
    }

    var rules: WildRules {
        switch self {
        case .jacks: .natural(minPair: 11)
        case .joker: .joker(minPair: 13)
        case .doubleJoker: .joker(minPair: 15)   // no pair pays: two pair is the lowest win
        case .deuces: .deuces
        case .oneEyedJacks: .oneEyedJacks(minPair: 15)   // the J♠ and J♥ are wild; no pair pays: two pair is the lowest win
        }
    }

    func isWild(_ c: Card) -> Bool { rules.isWild(c) }

    var paytable: [PayRow] {
        switch self {
        case .jacks:
            [PayRow(hand: .royal, name: "Royal Flush", pays: 250, maxPays: 4000),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 50),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 25),
             PayRow(hand: .fullHouse, name: "Full House", pays: 9),
             PayRow(hand: .flush, name: "Flush", pays: 6),
             PayRow(hand: .straight, name: "Straight", pays: 4),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 3),
             PayRow(hand: .twoPair, name: "Two Pair", pays: 2),
             PayRow(hand: .highPair, name: "Jacks or Better", pays: 1)]
        case .joker:
            [PayRow(hand: .royal, name: "Natural Royal", pays: 250, maxPays: 4000),
             PayRow(hand: .fiveKind, name: "5 of a Kind", pays: 200),
             PayRow(hand: .wildRoyal, name: "Wild Royal", pays: 100),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 50),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 20),
             PayRow(hand: .fullHouse, name: "Full House", pays: 7),
             PayRow(hand: .flush, name: "Flush", pays: 5),
             PayRow(hand: .straight, name: "Straight", pays: 3),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 2),
             PayRow(hand: .twoPair, name: "Two Pair", pays: 1),
             PayRow(hand: .highPair, name: "Kings or Better", pays: 1)]
        case .doubleJoker:
            [PayRow(hand: .royal, name: "Natural Royal", pays: 800, maxPays: 4000),
             PayRow(hand: .wildRoyal, name: "Wild Royal", pays: 100),
             PayRow(hand: .fiveKind, name: "5 of a Kind", pays: 50),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 25),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 9),
             PayRow(hand: .fullHouse, name: "Full House", pays: 5),
             PayRow(hand: .flush, name: "Flush", pays: 4),
             PayRow(hand: .straight, name: "Straight", pays: 3),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 2),
             PayRow(hand: .twoPair, name: "Two Pair", pays: 1)]
        case .deuces:
            [PayRow(hand: .royal, name: "Natural Royal", pays: 250, maxPays: 4000),
             PayRow(hand: .fourDeuces, name: "4 Deuces", pays: 200),
             PayRow(hand: .wildRoyal, name: "Wild Royal", pays: 25),
             PayRow(hand: .fiveKind, name: "5 of a Kind", pays: 15),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 9),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 5),
             PayRow(hand: .fullHouse, name: "Full House", pays: 3),
             PayRow(hand: .flush, name: "Flush", pays: 2),
             PayRow(hand: .straight, name: "Straight", pays: 2),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 1)]
        case .oneEyedJacks:
            [PayRow(hand: .royal, name: "Natural Royal", pays: 250, maxPays: 4000),
             PayRow(hand: .fiveKind, name: "5 of a Kind", pays: 100),
             PayRow(hand: .wildRoyal, name: "Wild Royal", pays: 50),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 25),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 10),
             PayRow(hand: .fullHouse, name: "Full House", pays: 5),
             PayRow(hand: .flush, name: "Flush", pays: 4),
             PayRow(hand: .straight, name: "Straight", pays: 3),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 2),
             PayRow(hand: .twoPair, name: "Two Pair", pays: 1)]
        }
    }

    func row(for hand: VPHand) -> PayRow? { paytable.first { $0.hand == hand } }
}

/// Twenty free hands of video poker, five coins a hand; every coin you win is worth 5 chips.
@Observable final class VideoPokerSession {
    static let hands = 20
    static let coins = 5
    static let chipsPerCoin = 5

    enum Phase { case ready, holding, result, finished }

    var game = VPGame.jacks
    var phase = Phase.ready
    var cards: [Card] = []
    var held: Set<Int> = []
    var handsLeft = VideoPokerSession.hands
    var lastHand: VPHand?
    var lastWin = 0
    var totalWon = 0
    private var deck: [Card] = []

    var onWin: ((Int) -> Void)?

    func deal() {
        guard phase == .ready || phase == .result, handsLeft > 0 else { return }
        deck = Deck.shuffled(jokers: game.jokers)
        cards = (0..<5).map { _ in deck.removeLast() }
        held = []
        lastHand = nil
        lastWin = 0
        phase = .holding
        Sound.shared.card()
    }

    func toggle(_ i: Int) {
        guard phase == .holding else { return }
        if held.contains(i) { held.remove(i) } else { held.insert(i) }
        Sound.shared.beep()
    }

    func drawCards() {
        guard phase == .holding else { return }
        for i in 0..<5 where !held.contains(i) { cards[i] = deck.removeLast() }
        let h = HandEval.videoPoker(cards, game.rules)
        lastHand = h
        let coinsWon = game.row(for: h)?.payout(coins: Self.coins) ?? 0
        lastWin = coinsWon * Self.chipsPerCoin
        totalWon += lastWin
        handsLeft -= 1
        if lastWin > 0 {
            onWin?(lastWin)
            Sound.shared.play(coinsWon >= 250 ? .fanfare : .chips)
        } else {
            Sound.shared.card()
        }
        phase = handsLeft == 0 ? .finished : .result
    }

    /// The live hand while holding, for highlighting the paytable.
    var currentHand: VPHand? {
        guard !cards.isEmpty else { return nil }
        let h = HandEval.videoPoker(cards, game.rules)
        return game.row(for: h) == nil ? nil : h
    }
}

struct VideoPokerView: View {
    let store: GameStore
    let onExit: () -> Void

    @State private var session = VideoPokerSession()

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.05, green: 0.05, blue: 0.35), Color(red: 0.0, green: 0.0, blue: 0.12)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 12) {
                header
                gamePicker
                paytable
                Spacer(minLength: 0)
                hand
                status
                buttons
            }
            .padding()
            .frame(maxWidth: 720)
        }
        .onAppear {
            session.onWin = { store.chips += $0 }
        }
    }

    private var header: some View {
        HStack {
            Button("Lobby", systemImage: "chevron.left", action: onExit)
                .disabled(session.phase == .holding)
            Spacer()
            VStack(spacing: 0) {
                Text("Video Poker")
                    .font(.system(.title2, design: .rounded, weight: .black))
                Text("Hand \(VideoPokerSession.hands - session.handsLeft + (session.phase == .holding ? 1 : 0)) of \(VideoPokerSession.hands) · free")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
            }
            Spacer()
            ChipCount(amount: store.chips)
        }
        .foregroundStyle(.white)
    }

    private var gamePicker: some View {
        Picker("Game", selection: $session.game) {
            ForEach(VPGame.allCases) { Text($0.shortTitle).tag($0) }
        }
        .pickerStyle(.segmented)
        .disabled(session.phase == .holding || session.phase == .finished)
    }

    private var paytable: some View {
        let highlight = session.phase == .holding ? session.currentHand : session.lastHand
        return VStack(spacing: 2) {
            ForEach(session.game.paytable) { row in
                HStack {
                    Text(row.name)
                    Spacer()
                    Text((row.payout(coins: VideoPokerSession.coins) * VideoPokerSession.chipsPerCoin).formatted() + " chips")
                        .monospacedDigit()
                }
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(highlight == row.hand ? .black : .yellow)
                .padding(.horizontal, 10).padding(.vertical, 2)
                .background(highlight == row.hand ? Color.yellow : .clear, in: RoundedRectangle(cornerRadius: 4))
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.blue.opacity(0.35)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.yellow.opacity(0.6), lineWidth: 1.5))
    }

    private var hand: some View {
        GeometryReader { g in
            let w = min((g.size.width - 40) / 5, 110)
            HStack(spacing: 10) {
                ForEach(0..<5, id: \.self) { i in
                    let c = i < session.cards.count ? session.cards[i] : nil
                    CardView(card: c ?? Card(rank: 2, suit: .clubs), faceUp: c != nil, held: session.held.contains(i),
                             wild: c.map(session.game.isWild) ?? false, width: w)
                        .onTapGesture { session.toggle(i) }
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .frame(height: 170)
    }

    private var status: some View {
        Group {
            switch session.phase {
            case .ready: Text("Twenty free hands, five coins each. Every coin you win pays \(VideoPokerSession.chipsPerCoin) chips.")
            case .holding: Text("Tap the cards to hold, then draw.")
            case .result, .finished:
                if let h = session.lastHand, session.lastWin > 0, let row = session.game.row(for: h) {
                    Text("\(row.name)! You win \(session.lastWin.formatted()) chips.").foregroundStyle(.yellow)
                } else {
                    Text("No win this time.")
                }
            }
        }
        .font(.system(.headline, design: .rounded))
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
    }

    @ViewBuilder private var buttons: some View {
        switch session.phase {
        case .ready, .result:
            Button(session.phase == .ready ? "Deal" : "Deal Next Hand") { withAnimation { session.deal() } }
                .buttonStyle(.borderedProminent).tint(.yellow).foregroundStyle(.black)
                .font(.system(.title3, design: .rounded, weight: .heavy))
        case .holding:
            Button("Draw") { withAnimation { session.drawCards() } }
                .buttonStyle(.borderedProminent).tint(.yellow).foregroundStyle(.black)
                .font(.system(.title3, design: .rounded, weight: .heavy))
        case .finished:
            VStack(spacing: 8) {
                Text("All 20 hands played — you won \(session.totalWon.formatted()) chips.")
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .foregroundStyle(.yellow)
                    .multilineTextAlignment(.center)
                HStack {
                    if store.isBroke {
                        Button("Play 20 More") { session = VideoPokerSession(); session.onWin = { store.chips += $0 } }
                            .buttonStyle(.borderedProminent).tint(.pink)
                    }
                    Button("Back to the Lobby", action: onExit)
                        .buttonStyle(.borderedProminent).tint(.green)
                }
            }
        }
    }
}
