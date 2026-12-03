import SwiftUI

enum PokerVariant: String, CaseIterable, Identifiable {
    case texas, omaha, draw, pineapple, lazyPineapple, superHoldem

    var id: String { rawValue }

    var name: String {
        switch self {
        case .texas: "Texas Hold'em"
        case .omaha: "Omaha Hold'em"
        case .draw: "5 Card Draw"
        case .pineapple: "Pineapple"
        case .lazyPineapple: "Lazy Pineapple"
        case .superHoldem: "Super Hold'em"
        }
    }

    var icon: String {
        switch self {
        case .texas: "suit.spade.fill"
        case .omaha: "suit.club.fill"
        case .draw: "arrow.triangle.2.circlepath"
        case .pineapple: "leaf.circle.fill"
        case .lazyPineapple: "leaf.fill"
        case .superHoldem: "star.circle.fill"
        }
    }

    var blurb: String {
        switch self {
        case .texas: "Two hole cards and five on the board. Best five cards win."
        case .omaha: "Four hole cards — use exactly two of them with three from the board."
        case .draw: "Five cards each, one round of draws, then the showdown."
        case .pineapple: "Three hole cards — throw one away before the pre-flop betting."
        case .lazyPineapple: "Keep all three hole cards — use zero, one or two of them with the board."
        case .superHoldem: "Keep all three hole cards — use any of them, even all three, with the board."
        }
    }

    var holeCount: Int {
        switch self {
        case .texas: 2
        case .omaha: 4
        case .draw: 5
        case .pineapple, .lazyPineapple, .superHoldem: 3
        }
    }

    var usesBoard: Bool { self != .draw }

    /// Hole cards each player still holds after any discards.
    var keptHoleCount: Int { self == .pineapple ? 2 : holeCount }
}

enum WildMode: String, CaseIterable, Identifiable {
    case none, joker, oneEyedJacks, deuces

    var id: String { rawValue }

    var name: String {
        switch self {
        case .none: "No Wild Cards"
        case .joker: "Joker Poker"
        case .oneEyedJacks: "One-Eyed Jacks Wild"
        case .deuces: "Deuces Wild"
        }
    }

    var short: String {
        switch self {
        case .none: "Natural"
        case .joker: "Joker"
        case .oneEyedJacks: "One-Eyed Jacks"
        case .deuces: "Deuces Wild"
        }
    }

    var detail: String {
        switch self {
        case .none: "A standard 52-card deck."
        case .joker: "One joker is shuffled in, and it's wild."
        case .oneEyedJacks: "The J♠ and J♥ — the jacks in profile — are wild."
        case .deuces: "All four 2s are wild."
        }
    }

    func isWild(_ c: Card) -> Bool {
        switch self {
        case .none: false
        case .joker: c.isJoker
        case .oneEyedJacks: c.isOneEyedJack
        case .deuces: c.rank == 2
        }
    }
}

/// A no-limit poker table: you and four regulars at 5/10 blinds, or a four-player tournament
/// where everyone starts even, the blinds climb, and nobody new sits down.
@Observable final class PokerTable {
    struct Seat: Identifiable {
        let id: Int
        var name: String
        var avatar: Avatar
        var isHuman = false
        var stack: Int
        var hole: [Card] = []
        var folded = false
        var allIn = false
        /// Chips in front of this seat on the current street.
        var bet = 0
        /// Chips put in the pot over the whole hand.
        var put = 0
        var note = ""
        /// A computer player's style: 0 tight … 1 loose.
        var looseness = 0.5
        var inHand: Bool { !folded && !hole.isEmpty }
    }

    enum Action { case fold, check, call, raise(to: Int) }

    enum Ask: Equatable {
        case none
        /// Your turn to bet.
        case act
        /// Pineapple: throw away one of your three hole cards.
        case discardOne
        /// 5 Card Draw: pick the cards to throw away.
        case draw
        /// Between hands.
        case nextHand
    }

    static let cashSmallBlind = 5
    static let cashBigBlind = 10
    static let tournamentStack = 1_000
    static let handsPerLevel = 6
    /// Tournament blind levels (small blind, big blind); the last one repeats.
    static let blindLevels = [(10, 20), (15, 30), (25, 50), (50, 100), (75, 150), (100, 200), (150, 300), (200, 400), (300, 600), (500, 1_000)]
    /// Prizes for 1st, 2nd, 3rd and 4th (the consolation prize).
    static let prizes = [2_500, 1_000, 500, 200]

    let variant: PokerVariant
    let wild: WildMode
    let tournament: Bool
    /// What every computer player sits down with: the same as your buy-in (or the tournament stack).
    let opponentStack: Int
    var smallBlind = PokerTable.cashSmallBlind
    var bigBlind = PokerTable.cashBigBlind
    var seats: [Seat]
    var board: [Card] = []
    var dealer = 0
    var turn: Int?
    var handNumber = 0
    var message = "Shuffle up and deal!"
    var banner: String?
    var showdown = false
    var winners: Set<Int> = []
    var winningCards: Set<Int> = []
    var currentBet = 0
    var minRaise = PokerTable.cashBigBlind
    /// Tournament: where each seat finished, as players are knocked out (1 = winner).
    var places: [Int: Int] = [:]
    /// Tournament: where you finished, once you're out or have won.
    var finish: Int?
    /// Stacks as each hand began, to rank players knocked out in the same hand.
    private var startStacks: [Int] = []
    var ask = Ask.none
    /// Cards you've marked to throw away (draw) or the one to discard (Pineapple).
    var selected: Set<Int> = []

    var gameName: String {
        if tournament { return "\(variant.name) Tournament" }
        return wild == .none ? variant.name : "\(wild.short) \(variant.name)"
    }
    var level: Int { min(Self.blindLevels.count, max(1, (handNumber - 1) / Self.handsPerLevel + 1)) }
    var human: Seat { seats[0] }
    var pot: Int { seats.reduce(0) { $0 + $1.put } }
    var toCall: Int { max(0, currentBet - human.bet) }
    var humanBroke: Bool { human.stack == 0 && !human.inHand }
    /// The most you can raise to (all in).
    var maxRaiseTo: Int { human.bet + human.stack }
    /// The least you can raise to.
    var minRaiseTo: Int { min(maxRaiseTo, currentBet + minRaise) }

    /// Called whenever your stack settles (after each hand) so the bankroll is saved.
    var onStack: ((Int) -> Void)?
    var onHandPlayed: ((Int) -> Void)?
    /// Tournament: called with your finishing place when you're knocked out or win it all.
    var onFinish: ((Int) -> Void)?

    /// Speeds the dealing up (2 = twice as fast).
    var pace = 1.0

    private var deck: [Card] = []
    private var cont: CheckedContinuation<Action, Never>?
    private var plainCont: CheckedContinuation<Void, Never>?
    private let sound = Sound.shared

    init(variant: PokerVariant, wild: WildMode, name: String, avatar: Avatar, chips: Int) {
        self.variant = variant
        self.wild = wild
        self.tournament = false
        self.opponentStack = max(chips, GameStore.minBuyIn)
        var s = [Seat(id: 0, name: name, avatar: avatar, isHuman: true, stack: chips)]
        for (i, o) in Opponent.pick(4).enumerated() {
            s.append(Seat(id: i + 1, name: o.name, avatar: o.avatar, stack: opponentStack, looseness: Double.random(in: 0.2...0.8)))
        }
        seats = s
        dealer = Int.random(in: 0..<s.count)
    }

    /// A four-player tournament: nothing wild, everyone starts with the same stack.
    init(tournament variant: PokerVariant, name: String, avatar: Avatar) {
        self.variant = variant
        self.wild = .none
        self.tournament = true
        self.opponentStack = Self.tournamentStack
        var s = [Seat(id: 0, name: name, avatar: avatar, isHuman: true, stack: Self.tournamentStack)]
        for (i, o) in Opponent.pick(3).enumerated() {
            s.append(Seat(id: i + 1, name: o.name, avatar: o.avatar, stack: Self.tournamentStack, looseness: Double.random(in: 0.2...0.8)))
        }
        seats = s
        dealer = Int.random(in: 0..<s.count)
    }

    func isWild(_ c: Card) -> Bool { wild.isWild(c) }

    // MARK: Flow

    func run() async {
        await wait(0.6)
        sound.speak("\(gameName). Good luck!")
        while !Task.isCancelled {
            if humanBroke && !tournament {
                message = "You're out of chips at this table. Head back to the lobby for more."
                banner = "Out of chips"
                return
            }
            await playHand()
            if Task.isCancelled { return }
            if tournament {
                recordKnockouts()
                if let finish {
                    banner = finish == 1 ? "You win the tournament!" : "You finish in \(Self.ordinal(finish)) place."
                    message = banner ?? ""
                    await wait(1.5)
                    if !Task.isCancelled { onFinish?(finish) }
                    return
                }
            } else {
                onStack?(human.stack)
                replaceBustedPlayers()
                if humanBroke { continue }
            }
            ask = .nextHand
            await withCheckedContinuation { plainCont = $0 }
            ask = .none
        }
    }

    func nextHand() {
        guard ask == .nextHand else { return }
        resumePlain()
    }

    /// Leaving the table: answers whatever is pending (folding your hand) so the game can wind down.
    func abandon() {
        if cont != nil { answer(.fold) }
        if plainCont != nil { resumePlain() }
    }

    private func resumePlain() {
        let c = plainCont
        plainCont = nil
        ask = .none
        c?.resume()
    }

    private func wait(_ s: Double) async {
        try? await Task.sleep(for: .seconds(s / pace))
    }

    private func next(after i: Int, where ok: (Seat) -> Bool) -> Int {
        var j = i
        for _ in 0..<seats.count {
            j = (j + 1) % seats.count
            if ok(seats[j]) { return j }
        }
        return i
    }

    private var inHand: [Int] { seats.indices.filter { seats[$0].inHand } }
    private var canAct: [Int] { seats.indices.filter { seats[$0].inHand && !seats[$0].allIn } }

    private func draw() -> Card {
        if deck.isEmpty {
            // Out of cards (it can happen in 5 Card Draw): reshuffle everything not in play.
            let inPlay = Set(seats.flatMap(\.hole).map(\.id) + board.map(\.id))
            deck = Deck.shuffled(jokers: wild == .joker ? 1 : 0).filter { !inPlay.contains($0.id) }
        }
        return deck.removeLast()
    }

    private func playHand() async {
        handNumber += 1
        deck = Deck.shuffled(jokers: wild == .joker ? 1 : 0)
        board = []
        showdown = false
        winners = []
        winningCards = []
        banner = nil
        selected = []
        for i in seats.indices {
            seats[i].hole = []
            seats[i].folded = seats[i].stack == 0
            seats[i].allIn = false
            seats[i].bet = 0
            seats[i].put = 0
            if places[i] == nil { seats[i].note = "" }
        }
        startStacks = seats.map(\.stack)
        if tournament {
            let blinds = Self.blindLevels[level - 1]
            if (blinds.0, blinds.1) != (smallBlind, bigBlind) {
                (smallBlind, bigBlind) = blinds
                if handNumber > 1 { sound.speak("Blinds are up: \(smallBlind) and \(bigBlind).") }
            }
        }
        let live: (Seat) -> Bool = { $0.stack > 0 }
        dealer = next(after: dealer, where: live)
        let players = seats.indices.filter { seats[$0].stack > 0 }
        let headsUp = players.count == 2
        let sb = headsUp ? dealer : next(after: dealer, where: live)
        let bb = next(after: sb, where: live)

        message = "Hand \(handNumber) · \(seats[dealer].name) deals."
        // Deal.
        for _ in 0..<variant.holeCount {
            for k in 1...seats.count {
                let i = (dealer + k) % seats.count
                guard seats[i].stack > 0 else { continue }
                seats[i].hole.append(draw())
            }
        }
        sound.card()
        await wait(0.6)

        if variant == .pineapple {
            await pineappleDiscards()
            if Task.isCancelled { return }
        }

        post(sb, smallBlind, "small blind")
        post(bb, bigBlind, "big blind")
        currentBet = bigBlind
        minRaise = bigBlind
        await bettingRound(first: next(after: bb, where: { $0.inHand && !$0.allIn }), preflop: true)
        if Task.isCancelled { return }

        if variant == .draw {
            if inHand.count > 1 {
                await drawRound()
                if Task.isCancelled { return }
                await newStreet("After the draw")
            }
        } else {
            for (count, street) in [(3, "The flop"), (1, "The turn"), (1, "The river")] {
                guard inHand.count > 1 else { break }
                for _ in 0..<count { board.append(draw()) }
                sound.card()
                await newStreet(street)
                if Task.isCancelled { return }
            }
        }
        await settle()
    }

    private func newStreet(_ name: String) async {
        for i in seats.indices { seats[i].bet = 0; if !seats[i].allIn && seats[i].inHand { seats[i].note = "" } }
        currentBet = 0
        minRaise = bigBlind
        message = name + "."
        await wait(0.8)
        guard canAct.count > 1 else { return }
        await bettingRound(first: next(after: dealer, where: { $0.inHand && !$0.allIn }), preflop: false)
    }

    private func post(_ i: Int, _ amount: Int, _ label: String) {
        let a = min(amount, seats[i].stack)
        move(i, a)
        seats[i].note = label == "small blind" ? "SB \(a)" : "BB \(a)"
    }

    private func move(_ i: Int, _ a: Int) {
        seats[i].stack -= a
        seats[i].bet += a
        seats[i].put += a
        if seats[i].stack == 0 { seats[i].allIn = true }
    }

    private func bettingRound(first: Int, preflop: Bool) async {
        var acted: Set<Int> = []
        var i = first
        var guardCount = 0
        while !Task.isCancelled {
            guardCount += 1
            if guardCount > 200 { break }
            if inHand.count <= 1 { break }
            let actors = canAct
            if actors.isEmpty { break }
            if actors.allSatisfy({ acted.contains($0) && seats[$0].bet == currentBet }) { break }
            if actors.count == 1, let only = actors.first, seats[only].bet >= currentBet, inHand.count > 1 { break }
            let seat = seats[i]
            if seat.inHand && !seat.allIn && (!acted.contains(i) || seat.bet < currentBet) {
                turn = i
                let action: Action
                if seat.isHuman {
                    message = toCall > 0 ? "Your turn — \(toCall.formatted()) to call." : "Your turn — check or bet."
                    ask = .act
                    action = await withCheckedContinuation { cont = $0 }
                    ask = .none
                } else {
                    await wait(0.7)
                    if Task.isCancelled { return }
                    action = decide(i)
                }
                if apply(action, i) {
                    acted = [i]
                } else {
                    acted.insert(i)
                }
                sound.chips()
            }
            i = (i + 1) % seats.count
        }
        turn = nil
    }

    /// Applies an action; returns true when it was a raise (everyone else must act again).
    private func apply(_ action: Action, _ i: Int) -> Bool {
        let owe = max(0, currentBet - seats[i].bet)
        switch action {
        case .fold:
            seats[i].folded = true
            seats[i].note = "Fold"
            message = "\(seats[i].name) folds."
            return false
        case .check where owe == 0:
            seats[i].note = "Check"
            message = "\(seats[i].name) checks."
            return false
        case .check, .call:
            let a = min(owe, seats[i].stack)
            move(i, a)
            seats[i].note = seats[i].allIn ? "All in" : "Call \(a)"
            message = "\(seats[i].name) calls \(a.formatted())\(seats[i].allIn ? " — all in!" : ".")"
            return false
        case .raise(let to):
            let target = min(max(to, currentBet + 1), seats[i].bet + seats[i].stack)
            guard target > currentBet else { return apply(.call, i) }
            let raiseBy = target - currentBet
            move(i, target - seats[i].bet)
            if raiseBy >= minRaise { minRaise = raiseBy }
            let wasBet = currentBet == 0
            currentBet = target
            seats[i].note = seats[i].allIn ? "All in" : (wasBet ? "Bet \(target)" : "Raise \(target)")
            message = seats[i].allIn ? "\(seats[i].name) is ALL IN for \(seats[i].put.formatted())!"
                : "\(seats[i].name) \(wasBet ? "bets" : "raises to") \(target.formatted())."
            return true
        }
    }

    func act(_ action: Action) {
        guard ask == .act else { return }
        answer(action)
    }

    private func answer(_ a: Action) {
        let c = cont
        cont = nil
        ask = .none
        c?.resume(returning: a)
    }

    // MARK: Pineapple and the draw

    private func pineappleDiscards() async {
        for i in seats.indices where seats[i].inHand && !seats[i].isHuman {
            let keep = bestTwo(of: seats[i].hole)
            seats[i].hole = keep
        }
        if human.inHand {
            message = "Pineapple: tap the one card you want to throw away."
            ask = .discardOne
            await withCheckedContinuation { plainCont = $0 }
            if let id = selected.first, let k = seats[0].hole.firstIndex(where: { $0.id == id }) {
                seats[0].hole.remove(at: k)
            } else if seats[0].hole.count == 3 {
                seats[0].hole = bestTwo(of: seats[0].hole)
            }
            selected = []
        }
        sound.card()
        message = "Everyone throws away a card."
        await wait(0.5)
    }

    func toggle(_ card: Card) {
        switch ask {
        case .discardOne:
            selected = selected.contains(card.id) ? [] : [card.id]
        case .draw:
            if selected.contains(card.id) { selected.remove(card.id) } else { selected.insert(card.id) }
        default: break
        }
    }

    func confirmSelection() {
        guard ask == .discardOne || ask == .draw else { return }
        if ask == .discardOne && selected.count != 1 { return }
        resumePlain()
    }

    private func drawRound() async {
        for k in 1...seats.count {
            let i = (dealer + k) % seats.count
            guard seats[i].inHand else { continue }
            turn = i
            var toss: Set<Int>
            if seats[i].isHuman {
                selected = []
                message = "Tap the cards you want to throw away, then draw."
                ask = .draw
                await withCheckedContinuation { plainCont = $0 }
                if Task.isCancelled { return }
                toss = selected
                selected = []
            } else {
                await wait(0.6)
                toss = drawChoice(seats[i].hole)
            }
            seats[i].hole = seats[i].hole.map { toss.contains($0.id) ? draw() : $0 }
            if !toss.isEmpty { sound.card() }
            seats[i].note = toss.isEmpty ? "Stands pat" : "Draws \(toss.count)"
            message = "\(seats[i].name) \(toss.isEmpty ? "stands pat" : "draws \(toss.count)")."
        }
        turn = nil
        await wait(0.5)
    }

    // MARK: Showdown

    func score(_ i: Int) -> Int {
        let w: ([Card]) -> [Card] = { $0.map { self.isWild($0) ? Card(rank: 0, suit: $0.suit) : $0 } }
        let hole = seats[i].hole
        switch variant {
        case .texas, .pineapple, .superHoldem: return HandEval.best(w(hole + board))
        case .lazyPineapple: return HandEval.best(w(hole), w(board), maxHole: 2)
        case .omaha: return HandEval.bestOmaha(w(hole), w(board))
        case .draw: return HandEval.score5(w(hole))
        }
    }

    func handName(_ i: Int) -> String? {
        let s = seats[i]
        guard s.inHand else { return nil }
        if variant != .draw && board.count < 3 { return nil }
        if variant == .omaha && s.hole.count < 4 { return nil }
        return HandEval.name(of: score(i))
    }

    private func settle() async {
        turn = nil
        for i in seats.indices { seats[i].bet = 0 }
        let live = inHand
        let total = pot
        if live.count == 1 {
            let w = live[0]
            seats[w].stack += total
            winners = [w]
            banner = "\(seats[w].name) wins \(total.formatted()) chips — everyone else folded."
            message = banner ?? ""
        } else {
            // Run out any board cards left (everyone all in).
            if variant.usesBoard && board.count < 5 {
                while board.count < 5 { board.append(draw()); sound.card(); await wait(0.5) }
            }
            showdown = true
            let scores = Dictionary(uniqueKeysWithValues: live.map { ($0, score($0)) })
            var won = [Int: Int]()
            // Side pots: slice the pot at each all-in level.
            let levels = Array(Set(seats.indices.filter { seats[$0].put > 0 && live.contains($0) }.map { seats[$0].put })).sorted()
            var prev = 0
            for (n, level) in levels.enumerated() {
                let top = n == levels.count - 1 ? Int.max : level
                var slice = 0
                for s in seats { slice += max(0, min(s.put, top) - min(s.put, prev)) }
                let eligible = live.filter { seats[$0].put >= level }
                prev = level
                guard slice > 0, !eligible.isEmpty else { continue }
                let best = eligible.map { scores[$0]! }.max()!
                let tied = eligible.filter { scores[$0] == best }
                let share = slice / tied.count
                var rem = slice - share * tied.count
                for w in tied.sorted(by: { ($0 - dealer + seats.count) % seats.count < ($1 - dealer + seats.count) % seats.count }) {
                    won[w, default: 0] += share + (rem > 0 ? 1 : 0)
                    if rem > 0 { rem -= 1 }
                }
            }
            for (w, amount) in won { seats[w].stack += amount }
            winners = Set(won.keys)
            let names = won.sorted { $0.value > $1.value }.map { "\(seats[$0.key].name) wins \($0.value.formatted())" }
            let hand = won.keys.first.map { HandEval.name(of: scores[$0]!) } ?? ""
            banner = names.joined(separator: " · ") + " with \(hand.lowercased())."
            message = banner ?? ""
            for i in live { seats[i].note = HandEval.name(of: scores[i] ?? 0) }
        }
        if winners.contains(0) { sound.play(.fanfare) } else { sound.chime() }
        onHandPlayed?(total)
        for i in seats.indices { seats[i].put = 0 }
        await wait(1.2)
    }

    /// Tournament: everyone who went broke this hand is out. Whoever started the hand with
    /// more chips finishes higher; the last one standing wins.
    private func recordKnockouts() {
        let out = seats.indices.filter { seats[$0].stack == 0 && places[$0] == nil }
            .sorted { startStacks[$0] > startStacks[$1] }
        let alive = seats.indices.filter { seats[$0].stack > 0 }
        for (k, i) in out.enumerated() {
            places[i] = alive.count + 1 + k
            seats[i].note = "Out · \(Self.ordinal(places[i]!))"
            if !seats[i].isHuman { message += " \(seats[i].name) is knocked out in \(Self.ordinal(places[i]!))." }
        }
        if alive.count == 1 { places[alive[0]] = 1 }
        finish = places[0]
    }

    static func ordinal(_ n: Int) -> String {
        switch n { case 1: "1st"; case 2: "2nd"; case 3: "3rd"; default: "\(n)th" }
    }

    /// Regulars who go broke get up; someone new sits down with a fresh stack.
    private func replaceBustedPlayers() {
        let present = Set(seats.map(\.name))
        for i in seats.indices.dropFirst() where seats[i].stack == 0 {
            if let o = Opponent.pick(1, avoiding: present).first {
                message += " \(seats[i].name) is busted — \(o.name) sits down."
                seats[i] = Seat(id: i, name: o.name, avatar: o.avatar, stack: opponentStack, looseness: Double.random(in: 0.2...0.8))
            }
        }
    }

    // MARK: Computer players

    private func decide(_ i: Int) -> Action {
        let s = seats[i]
        let owe = max(0, currentBet - s.bet)
        let opponents = max(1, inHand.count - 1)
        let equity = estimateEquity(i, opponents: opponents)
        // How much better than an even share of the pot this hand is (1 = average).
        let edge = equity * Double(opponents + 1)
        let potNow = pot
        let odds = owe == 0 ? 0 : Double(owe) / Double(potNow + owe)
        let loose = s.looseness
        let roll = Double.random(in: 0...1)

        func raise(_ fraction: Double) -> Action {
            let size = max(minRaise, Int(Double(potNow + owe) * fraction))
            let to = currentBet + size
            return .raise(to: min(to, s.bet + s.stack))
        }

        if edge > 2.6 || equity > 0.8 {
            if roll < 0.3 && equity > 0.85 { return .raise(to: s.bet + s.stack) }
            return raise(roll < 0.5 ? 1.0 : 0.6)
        }
        if edge > 1.7 {
            if roll < 0.45 + 0.2 * loose { return raise(0.5) }
            return owe == 0 ? .check : .call
        }
        if owe == 0 {
            if roll < 0.08 + 0.12 * loose { return raise(0.5) }   // a little bluff now and then
            return .check
        }
        // Calling: pot odds, softened by how loose this player is; big bets scare tight players.
        let fear = Double(owe) / Double(max(1, s.stack + s.bet)) * (1 - loose)
        if equity + 0.08 * loose > odds + fear * 0.3 { return .call }
        if owe <= bigBlind && roll < 0.3 + 0.4 * loose { return .call }
        return .fold
    }

    /// Monte Carlo: how often this hand wins (ties count as shares) against random hands.
    private func estimateEquity(_ i: Int, opponents: Int) -> Double {
        let hole = seats[i].hole
        let known = Set(hole.map(\.id) + board.map(\.id))
        let full = Deck.shuffled(jokers: wild == .joker ? 1 : 0).filter { !known.contains($0.id) }
        let w: ([Card]) -> [Card] = { $0.map { self.isWild($0) ? Card(rank: 0, suit: $0.suit) : $0 } }
        let sims = variant == .omaha ? 50 : 90
        let oppCount = variant.keptHoleCount
        var total = 0.0
        for _ in 0..<sims {
            var d = full.shuffled()
            var b = board
            if variant.usesBoard { while b.count < 5 { b.append(d.removeLast()) } }
            func value(_ h: [Card]) -> Int {
                switch variant {
                case .texas, .pineapple, .superHoldem: HandEval.best(w(h + b))
                case .lazyPineapple: HandEval.best(w(h), w(b), maxHole: 2)
                case .omaha: HandEval.bestOmaha(w(h), w(b))
                case .draw: HandEval.score5(w(h))
                }
            }
            let mine = value(hole)
            var best = 0, ties = 0
            for _ in 0..<opponents {
                guard d.count >= oppCount else { break }
                let opp = Array(d.suffix(oppCount))
                d.removeLast(oppCount)
                let v = value(opp)
                if v > best { best = v; ties = 0 } else if v == best { ties += 1 }
            }
            if mine > best { total += 1 } else if mine == best { total += 1.0 / Double(ties + 2) }
        }
        return total / Double(sims)
    }

    /// Pineapple: keep the two cards that start best (pairs, wilds, high cards, suited, connected).
    private func bestTwo(of cards: [Card]) -> [Card] {
        guard cards.count == 3 else { return cards }
        func value(_ a: Card, _ b: Card) -> Double {
            var v = 0.0
            let wa = isWild(a), wb = isWild(b)
            if wa || wb { v += 30 }
            if a.rank == b.rank { v += 20 + Double(a.rank) }
            v += Double(max(a.rank, b.rank)) + Double(min(a.rank, b.rank)) * 0.5
            if a.suit == b.suit { v += 4 }
            if abs(a.rank - b.rank) == 1 { v += 3 }
            return v
        }
        let pairs = [(0, 1), (0, 2), (1, 2)]
        let best = pairs.max { value(cards[$0.0], cards[$0.1]) < value(cards[$1.0], cards[$1.1]) }!
        return [cards[best.0], cards[best.1]]
    }

    /// 5 Card Draw: keep pairs and better, wild cards, four to a flush or straight; otherwise keep the best two cards.
    private func drawChoice(_ hand: [Card]) -> Set<Int> {
        let wilds = hand.filter(isWild)
        let nat = hand.filter { !isWild($0) }
        var counts: [Int: Int] = [:]
        for c in nat { counts[c.rank, default: 0] += 1 }
        let made = HandEval.score5(hand.map { isWild($0) ? Card(rank: 0, suit: $0.suit) : $0 }) / 759375
        if made >= 4 { return [] }   // straight or better: stand pat
        var keep = Set(wilds.map(\.id))
        let grouped = nat.filter { counts[$0.rank]! >= 2 }
        if !grouped.isEmpty {
            keep.formUnion(grouped.map(\.id))
        } else {
            let bySuit = Dictionary(grouping: nat, by: \.suit)
            if let flush = bySuit.values.first(where: { $0.count + wilds.count >= 4 }) {
                keep.formUnion(flush.map(\.id))
            } else {
                let high = nat.sorted { $0.rank > $1.rank }.prefix(wilds.isEmpty ? 2 : 1)
                keep.formUnion(high.map(\.id))
            }
        }
        return Set(hand.map(\.id)).subtracting(keep)
    }
}

// MARK: - The table view

struct PokerView: View {
    @Bindable var table: PokerTable
    let felt: Color
    let onLeave: () -> Void

    @State private var raiseTo = 0.0

    /// Where each seat sits around the table (fractions of the table area), clockwise from you.
    private var spots: [CGPoint] {
        table.seats.count == 4
            ? [CGPoint(x: 0.5, y: 0.9), CGPoint(x: 0.1, y: 0.45), CGPoint(x: 0.5, y: 0.1), CGPoint(x: 0.9, y: 0.45)]
            : [CGPoint(x: 0.5, y: 0.9), CGPoint(x: 0.1, y: 0.58), CGPoint(x: 0.24, y: 0.13),
               CGPoint(x: 0.76, y: 0.13), CGPoint(x: 0.9, y: 0.58)]
    }

    var body: some View {
        VStack(spacing: 8) {
            header
            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    CasinoFelt(felt: felt, size: size)
                    VStack(spacing: 6) {
                        Text("Pot")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))
                        ChipCount(amount: table.pot, size: 18)
                            .foregroundStyle(.yellow)
                        if table.variant.usesBoard {
                            HStack(spacing: 4) {
                                ForEach(0..<5, id: \.self) { k in
                                    let c = k < table.board.count ? table.board[k] : nil
                                    CardView(card: c, wild: c.map(table.isWild) ?? false, width: min(46, size.width * 0.1))
                                }
                            }
                        }
                        Text(table.message)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .frame(maxWidth: size.width * 0.5)
                    }
                    .position(x: size.width * 0.5, y: size.height * 0.45)

                    ForEach(table.seats) { seat in
                        PokerSeatView(seat: seat, table: table, isTurn: table.turn == seat.id,
                                      isDealer: table.dealer == seat.id, won: table.winners.contains(seat.id))
                            .position(x: size.width * spots[seat.id].x, y: size.height * spots[seat.id].y)
                    }
                }
                .animation(.easeOut(duration: 0.25), value: table.board.count)
            }
            .frame(minHeight: 340)

            if let banner = table.banner {
                CasinoBanner(text: banner)
            }

            yourHand
            controls
                .padding(.horizontal)
                .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .background(LinearGradient(colors: [Color(red: 0.12, green: 0.08, blue: 0.05), Color(red: 0.02, green: 0.02, blue: 0.03)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .animation(.default, value: table.banner)
        .onChange(of: table.ask) { _, ask in
            if ask == .act { raiseTo = Double(table.minRaiseTo) }
        }
    }

    private var header: some View {
        HStack {
            Button(table.tournament && table.finish == nil ? "Forfeit" : "Leave", systemImage: "chevron.left", action: onLeave)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
            Spacer()
            VStack(spacing: 0) {
                Text(table.gameName)
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                Text(table.tournament
                     ? "Hand \(table.handNumber) · Level \(table.level) · Blinds \(table.smallBlind)/\(table.bigBlind)"
                     : "Hand \(table.handNumber) · Blinds \(table.smallBlind)/\(table.bigBlind)")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Spacer()
            ChipCount(amount: table.human.stack)
        }
        .foregroundStyle(.white)
        .padding(.horizontal)
    }

    private var yourHand: some View {
        let hole = table.human.hole
        let selecting = table.ask == .draw || table.ask == .discardOne
        return VStack(spacing: 4) {
            if let name = table.handName(0) {
                Text(name)
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .foregroundStyle(.yellow)
            }
            HStack(spacing: hole.count > 4 ? 6 : 10) {
                ForEach(hole) { card in
                    let marked = table.selected.contains(card.id)
                    CardView(card: card, wild: table.isWild(card), dim: table.human.folded, width: hole.count > 4 ? 58 : 66)
                        .overlay {
                            if marked {
                                RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.45))
                                Text(table.ask == .draw ? "DISCARD" : "TOSS")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4)
                                    .background(Color.red, in: Capsule())
                            }
                        }
                        .offset(y: marked ? -10 : 0)
                        .onTapGesture { if selecting { withAnimation(.snappy) { table.toggle(card) } } }
                }
            }
            .frame(minHeight: 96)
        }
    }

    @ViewBuilder private var controls: some View {
        switch table.ask {
        case .act:
            VStack(spacing: 8) {
                if table.maxRaiseTo > table.currentBet {
                    HStack(spacing: 8) {
                        quick("Min", table.minRaiseTo)
                        quick("½ Pot", table.currentBet + max(table.minRaise, (table.pot + table.toCall) / 2))
                        quick("Pot", table.currentBet + max(table.minRaise, table.pot + table.toCall))
                        quick("All In", table.maxRaiseTo)
                    }
                    if table.maxRaiseTo > table.minRaiseTo {
                        Slider(value: $raiseTo, in: Double(table.minRaiseTo)...Double(table.maxRaiseTo), step: 5)
                            .tint(.orange)
                    }
                }
                HStack(spacing: 10) {
                    Button("Fold") { table.act(.fold) }
                        .buttonStyle(.borderedProminent).tint(.red)
                    Button(table.toCall == 0 ? "Check" : "Call \(min(table.toCall, table.human.stack).formatted())") {
                        table.act(table.toCall == 0 ? .check : .call)
                    }
                    .buttonStyle(.borderedProminent).tint(.blue)
                    if table.maxRaiseTo > table.currentBet {
                        let to = Int(raiseTo)
                        Button(to >= table.maxRaiseTo ? "All In \(table.maxRaiseTo.formatted())" : "\(table.currentBet == 0 ? "Bet" : "Raise to") \(to.formatted())") {
                            table.act(.raise(to: to))
                        }
                        .buttonStyle(.borderedProminent).tint(.orange)
                    }
                }
                .font(.system(.headline, design: .rounded))
            }
        case .discardOne:
            Button("Throw Away This Card") { table.confirmSelection() }
                .buttonStyle(.borderedProminent).tint(.orange)
                .disabled(table.selected.count != 1)
        case .draw:
            Button(table.selected.isEmpty ? "Stand Pat" : "Draw \(table.selected.count)") { table.confirmSelection() }
                .buttonStyle(.borderedProminent).tint(.orange)
                .font(.system(.headline, design: .rounded))
        case .nextHand:
            Button("Deal Next Hand") { table.nextHand() }
                .buttonStyle(.borderedProminent).tint(.green)
                .font(.system(.headline, design: .rounded))
        case .none:
            if table.humanBroke && !table.tournament {
                Button("Back to the Lobby", action: onLeave)
                    .buttonStyle(.borderedProminent).tint(.pink)
            } else {
                Text(table.turn.map { "\(table.seats[$0].name) is thinking…" } ?? " ")
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                    .frame(minHeight: 36)
            }
        }
    }

    private func quick(_ label: String, _ to: Int) -> some View {
        let clamped = min(max(to, table.minRaiseTo), table.maxRaiseTo)
        return Button(label) { raiseTo = Double(clamped) }
            .buttonStyle(.bordered)
            .tint(.white)
            .font(.system(.caption, design: .rounded, weight: .bold))
    }
}

private struct PokerSeatView: View {
    let seat: PokerTable.Seat
    let table: PokerTable
    let isTurn: Bool
    let isDealer: Bool
    let won: Bool

    var body: some View {
        VStack(spacing: 2) {
            ZStack(alignment: .topTrailing) {
                AvatarBadge(avatar: seat.avatar, size: 50, highlight: isTurn || won)
                    .opacity(seat.folded && !seat.hole.isEmpty ? 0.45 : table.places[seat.id] != nil && table.places[seat.id] != 1 ? 0.35 : 1)
                if isDealer {
                    Text("D")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(.white))
                        .offset(x: 4, y: -2)
                }
            }
            Text(seat.isHuman ? "You" : seat.name)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
            ChipCount(amount: seat.stack, size: 11)
                .foregroundStyle(.yellow)
            if !seat.note.isEmpty {
                Text(seat.note)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(won ? Color.yellow : .white.opacity(0.9)))
                    .lineLimit(1)
            }
            if !seat.isHuman && seat.inHand {
                HStack(spacing: table.showdown ? 2 : -14) {
                    ForEach(seat.hole) { c in
                        CardView(card: c, faceUp: table.showdown, wild: table.showdown && table.isWild(c), width: table.showdown ? 24 : 20)
                    }
                }
            }
        }
        .frame(width: 104)
    }
}
