import SwiftUI

let numberWords = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]

/// One sitting at the Princess of Poker Part II app: 200 credits, five games of 40 hands each, ordinary draw poker.
/// Play the max bet of 5 every hand to reach game 6. Flush Fever's free games don't count toward the 50.
@Observable final class VideoPokerSession {
    enum Phase { case intro, ready, holding, result, over }
    enum Ending { case cashedOut, broke, notMaxBet, qualified }

    static let startCredits = 200
    static let handsPerGame = 40

    var credits = startCredits
    var game = VPGame.flushFever
    /// Paid hands played in this game (fever games not included).
    var handsPlayed = 0
    /// Every hand dealt this sitting, fever games included (paces the boss's phone calls).
    private var handsDealt = 0
    var bet = 5
    var maxBetThroughout = true
    var phase = Phase.intro
    var hand: [Card] = []
    var held: Set<Int> = []
    var result = VPHand.nothing
    var won = 0
    var princessBonus = false
    var ending: Ending?
    var line = ""
    var talkingUntil = Date.distantPast

    // Flush Fever
    /// The fever suit, while fever games are left.
    var feverSuit: Suit?
    var feverLeft = 0
    /// The wager each fever game plays for (the bet that hit the flush).
    var feverBet = 0
    /// This hand is a free fever game.
    var feverHand = false
    /// Credits paid this hand for fever-suit cards turning up.
    var feverPaid = 0
    /// Card ids of the fever-suit cards that paid this hand (they glow).
    var feverCards: Set<Int> = []
    var feverRetriggered = false

    // The boss's phone calls while Edward plays at home.
    /// Who keeps calling (set for Edward's sitting; nil for a kid at home).
    var caller: String?
    var phoneRingingUntil = Date.distantPast
    var missedCalls = 0
    var phoneRinging: Bool { Date.now < phoneRingingUntil }
    /// The message the boss leaves on the answering machine after the phone stops ringing.
    var voicemail: String?
    var voicemailUntil = Date.distantPast
    /// After this many missed calls, he stops leaving messages and just hangs up.
    var bossHungUp: Bool { missedCalls > Self.bossMessages.count }
    /// What Mr. Fenwick says on each missed call, in order; after the last one he hangs up without a message.
    static let bossMessages = [
        "Edward, it's Mr. Fenwick. Where are you? Call me back.",
        "Edward! The floors aren't going to mop themselves! Get over here!",
        "Edward, you were supposed to be here a long time ago. I need this place cleaned up! No more warnings!",
        "Edward, the trash is piling up and the sinks are leaking! Pick up the phone!",
        "Edward! I know you're there! Pick up this phone right now!",
    ]

    private var deck: [Card] = []
    private var introTask: Task<Void, Never>?
    let sound: Sound
    /// Set when a kid is playing the downloaded game on his home computer (cash box rescue) instead of Edward on his iPad.
    var kidName: String?
    /// Called when the session ends; the Director takes over (game 6 or an ending screen).
    var onEnd: ((Ending) -> Void)?

    init(sound: Sound) {
        self.sound = sound
    }

    var talking: Bool { Date.now < talkingUntil }
    /// What's riding on this hand.
    var totalBet: Int { feverHand ? feverBet : bet }

    func say(_ text: String) {
        line = text
        talkingUntil = .now + Double(text.count) * 0.065 + 0.5
        sound.speak(text, as: .princess)
    }

    func begin() {
        announce(first: true)
    }

    private func announce(first: Bool = false) {
        phase = .intro
        hand = []
        held = []
        feverSuit = nil
        feverLeft = 0
        let n = numberWords[game.number]
        let text = first
            ? "Welcome honey. I am the Princess of Poker. Welcome to game \(n): \(game.title). Let's begin."
            : "Game \(n) is \(game.title). Let's begin."
        say(text)
        let pause = first ? 6.5 : 3.5
        introTask?.cancel()
        introTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(pause))
            guard let self, !Task.isCancelled, self.phase == .intro else { return }
            self.phase = .ready
        }
    }

    var betweenHands: Bool { phase == .ready || phase == .result || phase == .intro }
    var canDeal: Bool { betweenHands && ending == nil && (feverLeft > 0 || credits > 0) }
    var nextIsFever: Bool { feverLeft > 0 }

    func betOne() {
        guard betweenHands, !nextIsFever else { return }
        bet = bet >= min(5, credits) ? 1 : bet + 1
        sound.card()
    }

    func betMax() {
        guard betweenHands, !nextIsFever else { return }
        bet = min(5, credits)
        deal()
    }

    func toggleHold(_ i: Int) {
        guard phase == .holding, i < hand.count else { return }
        if held.contains(i) { held.remove(i) } else { held.insert(i) }
        sound.card()
    }

    func deal() {
        guard canDeal else { return }
        introTask?.cancel()
        feverHand = feverLeft > 0
        if !feverHand {
            bet = max(1, min(bet, credits))
            credits -= bet
            if bet < 5 { maxBetThroughout = false }
        }
        deck = Deck.shuffled(jokers: game.jokers)
        if game.sneakyQueens {
            for i in deck.indices where deck[i].rank == 12 && Int.random(in: 0..<3) == 0 {
                deck[i].princess = true
            }
        }
        won = 0
        result = .nothing
        princessBonus = false
        feverPaid = 0
        feverCards = []
        feverRetriggered = false
        hand = Array(deck.prefix(5))
        deck.removeFirst(5)
        held = []
        sound.card()
        payFever(hand)
        handsDealt += 1
        phase = .holding
        maybeRing()
    }

    func draw() {
        guard phase == .holding else { return }
        var fresh: [Card] = []
        for i in hand.indices where !held.contains(i) {
            hand[i] = deck.removeFirst()
            fresh.append(hand[i])
        }
        sound.card()
        payFever(fresh)
        settle()
    }

    /// During a fever game, every fever-suit card that turns up pays the wager.
    private func payFever(_ cards: [Card]) {
        guard feverHand, let suit = feverSuit else { return }
        let hits = cards.filter { !$0.isJoker && $0.suit == suit }
        guard !hits.isEmpty else { return }
        let pay = hits.count * feverBet
        feverPaid += pay
        credits += pay
        for c in hits { feverCards.insert(c.id) }
        sound.coin()
    }

    private func settle() {
        result = game.evaluate(hand)
        won = game.row(for: result)?.payout(bet: totalBet) ?? 0
        if won > 0 && game.sneakyQueens && hand.contains(where: \.princess) {
            won *= 2
            princessBonus = true
        }
        credits += won
        if feverHand { feverLeft -= 1 } else { handsPlayed += 1 }
        phase = .result
        if won > 0 { sound.coin() }

        // A winning flush starts the fever in its suit; one during the fever retriggers it.
        if game.hasFever, let suit = FlushFever.suit(of: hand, result: result, wild: game.isWild) {
            feverRetriggered = feverHand
            feverSuit = suit
            feverLeft = FlushFever.games
            feverBet = totalBet
            sound.chime()
            say(feverRetriggered
                ? "Another \(suit.name) flush! Fever retriggered, honey. Seven more fever games!"
                : "Flush Fever! \(suit.name.capitalized) are the fever suit for seven free games. Every \(suit.singular) that turns up pays you, gorgeous!")
        } else if princessBonus {
            say("A sneaky queen! That's me, honey. Two times pay!")
        } else if result == .naturalQuads {
            say("A natural four of a kind! Twenty-five times your wager, honey!")
        } else if result >= .fullHouse, won > 0 {
            say(["Ooh, nice hand, gorgeous!", "Look at you go, honey!", "Now that's how a Princess plays!"].randomElement()!)
        } else if feverHand && feverLeft == 0 {
            say("The fever's over, honey. Back to regular play.")
        }
        if feverLeft == 0 { feverSuit = nil }

        if credits <= 0 && feverLeft == 0 {
            end(.broke)
        } else if handsPlayed >= Self.handsPerGame && feverLeft == 0 {
            if game.rawValue == VPGame.count - 1 {
                end(maxBetThroughout ? .qualified : .notMaxBet)
            } else {
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(1.6))
                    guard let self, self.phase == .result, self.ending == nil else { return }
                    self.game = VPGame(rawValue: self.game.rawValue + 1)!
                    self.handsPlayed = 0
                    self.announce()
                }
            }
        }
    }

    /// The boss keeps calling Edward's house while he plays. He lets it ring.
    private func maybeRing() {
        guard caller != nil, handsDealt % 12 == 6 else { return }
        missedCalls += 1
        phoneRingingUntil = .now + 6
        sound.ring()
        // When it stops ringing, the answering machine picks up and the boss leaves a message.
        // After his fifth message he's done talking to the machine: he just hangs up.
        if bossHungUp {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(6))
                guard let self, self.ending == nil else { return }
                self.voicemail = nil
                self.voicemailUntil = .now + 4
                self.sound.clunk()
            }
            return
        }
        let msg = Self.bossMessages[missedCalls - 1]
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard let self, self.ending == nil else { return }
            self.voicemail = msg
            self.voicemailUntil = .now + max(4, Double(msg.count) * 0.075 + 1.5)
            self.sound.speak(msg, as: .guy)
        }
    }

    func cashOut() {
        guard betweenHands, ending == nil, feverLeft == 0 else { return }
        end(.cashedOut)
    }

    private func end(_ e: Ending) {
        introTask?.cancel()
        ending = e
        phase = .over
        let tail = "I am the Princess of Poker. Play longer to see the endless game. Insert credits."
        switch e {
        case .cashedOut: say("Sorry to see you go so early. " + tail)
        case .broke: say("You are good honey, but not good enough. " + tail)
        case .notMaxBet: say("You did not play the max bet of 5 throughout the game, so you do not qualify for game 6. " + tail)
        case .qualified: say("You are very very good gorgeous. You have made it to game 6. Let's begin.")
        }
        onEnd?(e)
    }

    var resultText: String {
        guard phase == .result || (phase == .over && !hand.isEmpty && ending != .cashedOut) else { return "" }
        var parts: [String] = []
        if won > 0, let row = game.row(for: result) {
            parts.append("\(row.name.replacingOccurrences(of: " · Fever!", with: ""))! Win \(won)" + (princessBonus ? " (Sneaky Queen 2×)" : ""))
        }
        if feverPaid > 0 { parts.append("Fever cards pay \(feverPaid)") }
        return parts.isEmpty ? "No win" : parts.joined(separator: " · ")
    }
}

extension Suit {
    var name: String { ["clubs", "diamonds", "hearts", "spades"][rawValue] }
    var singular: String { ["club", "diamond", "heart", "spade"][rawValue] }
}

// MARK: - View

struct VideoPokerView: View {
    @Bindable var session: VideoPokerSession
    var onInsertCredits: () -> Void
    var onLeave: () -> Void

    var body: some View {
        GeometryReader { geo in
            let cardW = min(96, (geo.size.width - 48) / 5.4)
            ScrollView {
                VStack(spacing: 10) {
                    princessScreen
                    header
                    feverBanner
                    paytable
                    cards(cardW)
                    Text(session.resultText)
                        .font(.system(.title3, design: .rounded, weight: .heavy))
                        .foregroundStyle(session.won + session.feverPaid > 0 ? Color.yellow : .white.opacity(0.7))
                        .frame(minHeight: 28)
                    meters
                    controls
                }
                .padding(14)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
        }
        .background(LinearGradient(colors: [Color(red: 0.16, green: 0.08, blue: 0.3), Color(red: 0.03, green: 0.0, blue: 0.08)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .overlay(alignment: .top) { phoneBanner }
        .overlay {
            // Cashing out (yourself, or automatically when you don't qualify) goes back to the story instead.
            if session.phase == .over, session.ending == .broke, session.kidName == nil {
                endingOverlay
            }
        }
    }

    private var princessScreen: some View {
        HStack(alignment: .center, spacing: 12) {
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                PrincessFace(talking: session.talking)
            }
            .frame(width: 104, height: 104)
            .background(Circle().fill(RadialGradient(colors: [.purple.opacity(0.6), .pink.opacity(0.3)], center: .center, startRadius: 5, endRadius: 60)))
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.yellow, lineWidth: 3))
            VStack(alignment: .leading, spacing: 4) {
                Text("THE PRINCESS OF POKER · PART II")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.yellow)
                Text(session.line.isEmpty ? "…" : session.line)
                    .font(.system(.callout, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    .animation(.default, value: session.line)
            }
        }
    }

    private var header: some View {
        HStack {
            Text(session.kidName.map { "\($0.uppercased())'S COMPUTER" } ?? "EDWARD'S IPAD")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(.black)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color.yellow, in: Capsule())
            Text("GAME \(session.game.number) OF \(VPGame.finalGame)")
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(.pink)
            Text(session.game.title.uppercased())
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Spacer()
            Text("Hand \(min(session.handsPlayed + (session.phase == .holding && !session.feverHand ? 1 : 0), VideoPokerSession.handsPerGame)) / \(VideoPokerSession.handsPerGame)")
                .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    @ViewBuilder private var feverBanner: some View {
        if let suit = session.feverSuit, session.feverLeft > 0 || session.feverHand {
            let left = session.feverLeft
            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                Text("FLUSH FEVER · \(suit.symbol) \(suit.name.uppercased()) PAY \(session.feverBet) EACH")
                Spacer()
                Text(left > 0 ? "\(left) FREE GAME\(left == 1 ? "" : "S") LEFT" : "LAST FEVER GAME")
            }
            .font(.system(size: 13, weight: .black, design: .rounded))
            .foregroundStyle(.black)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(LinearGradient(colors: [.orange, .yellow], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 8))
        } else if session.game.hasFever {
            Text("Win a flush to start FLUSH FEVER: 7 free games — every card of the flush's suit pays your wager!")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(.orange)
                .multilineTextAlignment(.center)
        } else {
            Text("Deluxe: a natural four of a kind pays 25× your wager!")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(.orange)
        }
    }

    private var paytable: some View {
        let rows = session.game.paytable
        let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        let shownBet = max(1, session.phase == .result || session.nextIsFever ? session.totalBet : session.bet)
        return LazyVGrid(columns: columns, spacing: 2) {
            ForEach(rows) { row in
                let hit = session.phase == .result && session.result == row.hand && session.won > 0
                HStack {
                    Text(row.name).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    Text("\(row.payout(bet: shownBet))").monospacedDigit()
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(hit ? .black : .yellow)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(hit ? Color.yellow : Color.clear, in: RoundedRectangle(cornerRadius: 4))
            }
        }
        .padding(8)
        .background(Color(red: 0.05, green: 0.05, blue: 0.4), in: RoundedRectangle(cornerRadius: 10))
        .overlay(alignment: .bottomTrailing) {
            if session.game.sneakyQueens {
                Text("Princess on a queen = 2× pay")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.pink, in: Capsule())
                    .offset(y: 10)
            }
        }
    }

    private func cards(_ w: CGFloat) -> some View {
        HStack(spacing: w * 0.12) {
            ForEach(0..<5, id: \.self) { i in
                let card = i < session.hand.count ? session.hand[i] : nil
                let glow = card.map { session.feverCards.contains($0.id) } ?? false
                Button {
                    session.toggleHold(i)
                } label: {
                    VStack(spacing: 4) {
                        CardView(card: card ?? Card(rank: 14, suit: .spades), faceUp: card != nil,
                                 held: session.held.contains(i), wild: card.map(session.game.isWild) ?? false, width: w)
                            .shadow(color: glow ? .orange : .clear, radius: glow ? 10 : 0)
                        Text(session.held.contains(i) ? "HELD" : " ")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundStyle(.yellow)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 10)
        .frame(minHeight: w * 1.42 + 30)
    }

    private var meters: some View {
        HStack {
            meter("CREDITS", "\(session.credits)")
            meter(session.nextIsFever || session.feverHand ? "FEVER BET" : "BET", "\(session.nextIsFever || session.feverHand ? session.feverBet : session.bet)")
            meter("WIN", "\(session.won + session.feverPaid)")
            VStack(spacing: 2) {
                Image(systemName: session.maxBetThroughout ? "crown.fill" : "xmark.circle.fill")
                    .foregroundStyle(session.maxBetThroughout ? .yellow : .gray)
                Text(session.maxBetThroughout ? "Max bet streak" : "Game 6 lost")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func meter(_ title: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            Text(title).font(.system(size: 10, weight: .black, design: .rounded)).foregroundStyle(.red)
            Text(value).font(.system(size: 22, weight: .heavy, design: .rounded).monospacedDigit()).foregroundStyle(.yellow)
                .contentTransition(.numericText())
                .animation(.default, value: value)
        }
        .frame(maxWidth: .infinity)
    }

    private var controls: some View {
        HStack(spacing: 8) {
            machineButton("CASH OUT", .orange, enabled: session.betweenHands && session.ending == nil && !session.nextIsFever) { session.cashOut() }
            if session.phase == .holding {
                machineButton("BET ONE", .blue, enabled: false) {}
                machineButton("BET MAX", .red, enabled: false) {}
                machineButton("DRAW", .green, enabled: true) { session.draw() }
            } else if session.nextIsFever {
                machineButton("FREE GAME", .orange, enabled: session.canDeal) { session.deal() }
            } else {
                machineButton("BET ONE", .blue, enabled: session.betweenHands && session.ending == nil) { session.betOne() }
                machineButton("BET MAX", .red, enabled: session.betweenHands && session.credits > 0 && session.ending == nil) { session.betMax() }
                machineButton("DEAL", .green, enabled: session.canDeal) { session.deal() }
            }
        }
    }

    private func machineButton(_ title: String, _ color: Color, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 10))
                .opacity(enabled ? 1 : 0.35)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    /// The boss calling Edward's house: a banner slides down while the phone rings, and Edward lets it ring.
    @ViewBuilder private var phoneBanner: some View {
        if let caller = session.caller {
            TimelineView(.periodic(from: .now, by: 0.5)) { tl in
                if tl.date < session.phoneRingingUntil {
                    HStack(spacing: 10) {
                        Image(systemName: "phone.arrow.down.left.fill")
                            .font(.title2)
                            .foregroundStyle(.green)
                            .rotationEffect(.degrees(Int(tl.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? -12 : 12))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Incoming call · \(caller)")
                                .font(.system(.headline, design: .rounded))
                            Text("Edward lets it ring. He's on a roll. (Missed calls: \(session.missedCalls))")
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.top, 8)
                    .transition(.move(edge: .top))
                } else if let msg = session.voicemail, tl.date < session.voicemailUntil {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "recordingtape")
                            .font(.title2)
                            .foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("New message · \(caller)")
                                .font(.system(.headline, design: .rounded))
                            Text("“\(msg)”")
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(12)
                    .frame(maxWidth: 520)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.top, 8)
                    .transition(.move(edge: .top))
                } else if session.bossHungUp, tl.date < session.voicemailUntil {
                    HStack(spacing: 10) {
                        Image(systemName: "phone.down.fill")
                            .font(.title2)
                            .foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(caller) hung up")
                                .font(.system(.headline, design: .rounded))
                            Text("No message.")
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.top, 8)
                    .transition(.move(edge: .top))
                }
            }
        }
    }

    private var endingOverlay: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()
            VStack(spacing: 16) {
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    PrincessFace(talking: session.talking, mood: session.ending == .broke ? .worried : .happy)
                }
                .frame(width: 180, height: 180)
                .background(Circle().fill(Color.purple.opacity(0.3)))
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Color.yellow, lineWidth: 4))
                Text(session.line)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                Text("Credits left: \(session.credits)")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.yellow)
                HStack(spacing: 12) {
                    Button("Insert Credits", action: onInsertCredits)
                        .buttonStyle(.borderedProminent)
                        .tint(.pink)
                    Button("Put the iPad Down", action: onLeave)
                        .buttonStyle(.bordered)
                        .tint(.white)
                }
                .font(.system(.headline, design: .rounded))
            }
            .padding(24)
            .frame(maxWidth: 520)
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
