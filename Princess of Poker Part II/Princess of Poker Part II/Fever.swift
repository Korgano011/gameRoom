import SwiftUI

/// Seven free Flush Fever games, earned by winning a hold'em pot with a flush. They play just like the Flush Fever
/// video poker games: five-card draw on the Flush Fever paytable for the table's wager, and every card of the fever
/// suit (the winning flush's suit) that turns up pays the wager too. Another flush retriggers seven more.
/// You play yours; the newcomers and the Princess play theirs automatically.
@Observable final class FeverRound {
    enum Phase { case ready, holding, result, done }

    let player: String
    let isHuman: Bool
    /// Dollars per credit: the table's big blind.
    let wager: Int
    private(set) var suit: Suit
    private(set) var left = FlushFever.games
    private(set) var played = 0
    var hand: [Card] = []
    var held: Set<Int> = []
    private(set) var phase = Phase.ready
    /// Dollars won so far.
    private(set) var total = 0
    private(set) var lastText = ""
    private(set) var feverCards: Set<Int> = []
    private(set) var retriggers = 0
    let game = VPGame.flushFever
    private var deck: [Card] = []
    private let sound: Sound
    private var doneCont: CheckedContinuation<Void, Never>?

    init(player: String, isHuman: Bool, suit: Suit, wager: Int, sound: Sound) {
        self.player = player
        self.isHuman = isHuman
        self.suit = suit
        self.wager = wager
        self.sound = sound
    }

    func deal() {
        guard phase == .ready || phase == .result, left > 0 else { return }
        deck = Deck.shuffled()
        hand = Array(deck.prefix(5))
        deck.removeFirst(5)
        held = []
        feverCards = []
        lastText = ""
        phase = .holding
        sound.card()
        pay(hand)
    }

    func toggle(_ i: Int) {
        guard phase == .holding else { return }
        if held.contains(i) { held.remove(i) } else { held.insert(i) }
        sound.card()
    }

    func draw() {
        guard phase == .holding else { return }
        var fresh: [Card] = []
        for i in hand.indices where !held.contains(i) {
            hand[i] = deck.removeFirst()
            fresh.append(hand[i])
        }
        sound.card()
        pay(fresh)
        let result = game.evaluate(hand)
        let won = (game.row(for: result)?.pays ?? 0) * wager
        total += won
        played += 1
        left -= 1
        let cards = feverCards.count
        var text = won > 0 ? "\(game.row(for: result)!.name.replacingOccurrences(of: " · Fever!", with: "")) pays $\(won)" : "No poker win"
        if cards > 0 { text += " · \(cards) \(suit.singular)\(cards == 1 ? "" : "s") pay $\(cards * wager)" }
        if let s = FlushFever.suit(of: hand, result: result, wild: game.isWild) {
            suit = s
            left = FlushFever.games
            retriggers += 1
            text += " · Another flush — fever retriggered in \(s.name)!"
            sound.chime()
        }
        if won > 0 { sound.coin() }
        lastText = text
        phase = left > 0 ? .result : .done
    }

    /// A fever-suit card turning up pays the wager.
    @discardableResult private func pay(_ cards: [Card]) -> Int {
        let hits = cards.filter { !$0.isJoker && $0.suit == suit }
        for c in hits { feverCards.insert(c.id) }
        let pay = hits.count * wager
        total += pay
        if pay > 0 { sound.coin() }
        return pay
    }

    /// The newcomers and the Princess play theirs with a sensible hold.
    func autoPlay(pause: Double) async {
        while left > 0 && !Task.isCancelled {
            deal()
            try? await Task.sleep(for: .seconds(pause))
            held = VPStrategy.holds(hand, game: game)
            draw()
            try? await Task.sleep(for: .seconds(pause * 1.3))
        }
        phase = .done
    }

    /// You tap Collect when your seven (or more) games are done.
    func waitForCollect() async {
        await withCheckedContinuation { doneCont = $0 }
    }

    func collect() {
        guard let c = doneCont else { return }
        doneCont = nil
        phase = .done
        c.resume()
    }

    /// Leaving the table mid-fever: finish the games automatically.
    func abandon() {
        while left > 0 {
            if phase != .holding { deal() }
            held = VPStrategy.holds(hand, game: game)
            draw()
        }
        collect()
    }
}

/// Your seven free Flush Fever games, over the poker table.
struct FeverOverlay: View {
    @Bindable var round: FeverRound

    var body: some View {
        GeometryReader { geo in
            let w = min(84, (geo.size.width - 60) / 5.6)
            ZStack {
                Color.black.opacity(0.72).ignoresSafeArea()
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "flame.fill")
                        Text("FLUSH FEVER · \(round.suit.symbol) \(round.suit.name.uppercased()) PAY $\(round.wager) EACH")
                    }
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(LinearGradient(colors: [.orange, .yellow], startPoint: .leading, endPoint: .trailing), in: Capsule())
                    Text("Emerald won with a flush! \(round.left) free game\(round.left == 1 ? "" : "s") left · Won so far $\(round.total)")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(.white)
                    HStack(spacing: w * 0.12) {
                        ForEach(0..<5, id: \.self) { i in
                            let card = round.hand[safe: i]
                            let glow = card.map { round.feverCards.contains($0.id) } ?? false
                            Button {
                                round.toggle(i)
                            } label: {
                                VStack(spacing: 3) {
                                    CardView(card: card ?? Card(rank: 14, suit: .spades), faceUp: card != nil,
                                             held: round.held.contains(i), width: w)
                                        .shadow(color: glow ? .orange : .clear, radius: glow ? 10 : 0)
                                    Text(round.held.contains(i) ? "HELD" : " ")
                                        .font(.system(size: 11, weight: .black, design: .rounded))
                                        .foregroundStyle(.yellow)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text(round.lastText.isEmpty ? "Jacks or better · Every \(round.suit.singular) that turns up pays $\(round.wager)" : round.lastText)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(.yellow)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 40)
                    Group {
                        switch round.phase {
                        case .ready, .result:
                            Button("Free Game \(round.played + 1)", systemImage: "flame") { round.deal() }
                                .tint(.orange)
                        case .holding:
                            Button("Draw", systemImage: "rectangle.stack") { round.draw() }
                                .tint(.green)
                        case .done:
                            Button("Collect $\(round.total)", systemImage: "dollarsign.circle.fill") { round.collect() }
                                .tint(.pink)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .font(.system(.headline, design: .rounded))
                }
                .padding(20)
                .background(Color(red: 0.12, green: 0.04, blue: 0.2), in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.orange, lineWidth: 3))
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
