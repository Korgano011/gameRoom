import Foundation

/// Deuces Wild Hold'em and Deuces Wild Omaha, played as real poker: the players bet against each other for the pot.
/// The host deals and also plays a seat with the house's money; she takes a small rake from each pot that sees a flop, too.
/// No-limit, $1/$2 blinds, with a button that moves round the table from hand to hand.
enum PeerPoker {
    static let smallBlind = 1
    static let bigBlind = 2
    /// The house's cut: 5% of a pot that sees a flop, at most $3.
    static func rake(_ pot: Int) -> Int { min(3, pot / 20) }

    /// Whose turn it is to have the button; it moves one live seat each hand.
    private static var button = -1

    private enum Move { case fold, call, raise(to: Int) }

    private struct Seat {
        var stack: Int
        var hole: [Card] = []
        var folded = false
        var allIn: Bool { stack == 0 }
        /// Chips in front of her this betting round, and in the pot this hand.
        var bet = 0
        var put = 0
        var note = ""
        var aggression = Double.random(in: 0.2...0.8)
    }

    /// `names` labels each seat in the captions (the player's own seat always reads "You").
    static func play(_ game: CasinoGame, chips: [Int?], names: [String] = [], host: TableHost) async throws -> HandResult {
        let n = chips.count
        let liveSeats = chips.indices.filter { (chips[$0] ?? 0) > 0 }
        guard liveSeats.count >= 2 else {
            return HandResult(felt: [], seats: chips.map { _ in nil }, dealerNote: "Not enough players")
        }
        let omaha = game.isOmaha
        var deck = Deck(wildDeuces: game.deucesWild)
        var seats: [Seat?] = chips.map { c in (c ?? 0) > 0 ? Seat(stack: c!) : nil }
        var board: [Card] = []
        var shown = false
        var currentBet = 0
        var lastRaise = bigBlind
        /// Raises so far this betting round; after two, the guests only call or fold.
        var raises = 0

        func inHand() -> [Int] { seats.indices.filter { seats[$0].map { !$0.folded } ?? false } }
        func canAct() -> [Int] { inHand().filter { !seats[$0]!.allIn } }
        func pot() -> Int { seats.reduce(0) { $0 + ($1?.put ?? 0) } }
        func nextLive(after i: Int) -> Int {
            var j = i
            for _ in 0..<n {
                j = (j + 1) % n
                if let s = seats[j], !s.folded { return j }
            }
            return i
        }
        func who(_ i: Int) -> String { i == host.human ? "You" : names.indices.contains(i) ? names[i] : "Seat \(i + 1)" }

        func felt() -> [FeltGroup] {
            [FeltGroup(seat: nil, cards: board, label: board.isEmpty ? "Pot $\(pot())" : "Board · pot $\(pot())")]
                + seats.indices.compactMap { i in seats[i].map { s in
                    FeltGroup(seat: i, cards: s.hole, label: s.note.isEmpty ? nil : s.note,
                              hidden: shown && !s.folded || i == host.human ? [] : Set(s.hole.indices))
                } }
        }
        func refresh() {
            host.show(felt())
            host.notes(seats.indices.map { i in
                guard let s = seats[i] else { return "" }
                return (s.note.isEmpty ? "" : s.note + " · ") + "$\(s.stack) behind"
            })
        }
        func move(_ i: Int, _ amount: Int) {
            let a = min(amount, seats[i]!.stack)
            seats[i]!.stack -= a
            seats[i]!.bet += a
            seats[i]!.put += a
        }

        // Button and blinds; heads up, the button posts the small blind.
        if button < 0 || button >= n { button = liveSeats.randomElement()! }
        button = nextLive(after: button)
        let headsUp = liveSeats.count == 2
        let sb = headsUp ? button : nextLive(after: button)
        let bb = nextLive(after: sb)
        move(sb, smallBlind); seats[sb]!.note = "Small blind"
        move(bb, bigBlind); seats[bb]!.note = "Big blind"
        currentBet = bigBlind
        for _ in 0..<(omaha ? 4 : 2) {
            for i in liveSeats { seats[i]!.hole.append(deck.draw()) }
        }
        if let h = host.human, let s = seats[h] { host.hand(handSorted(s.hole)) }
        host.caption("\(game.name): \(who(button)) \(button == host.human ? "have" : "has") the button. Blinds $\(smallBlind)/$\(bigBlind) · deuces are wild!")
        refresh()
        try await host.pause(1)

        /// One betting round, starting at `first`. Everyone must match the bet or fold; a raise reopens the action.
        func bettingRound(first: Int, street: String) async throws {
            var needs = Set(canAct())
            var i = first
            while !needs.isEmpty && inHand().count > 1 {
                guard needs.contains(i) else { i = (i + 1) % n; continue }
                let me = seats[i]!
                // Last one able to act, already matched: nothing left to decide.
                if canAct().count == 1 && me.bet >= currentBet { break }
                let toCall = currentBet - me.bet
                let raised: Bool
                if i == host.human {
                    raised = try await humanTurn(i, toCall: toCall, street: street)
                } else {
                    try await host.pause(0.7)
                    raised = act(i, decide(i, toCall: toCall), toCall: toCall)
                }
                refresh()
                if raised { raises += 1; needs = Set(canAct().filter { $0 != i }) } else { needs.remove(i) }
                i = (i + 1) % n
            }
            for k in seats.indices where seats[k] != nil { seats[k]!.bet = 0 }
            currentBet = 0
            lastRaise = bigBlind
            raises = 0
        }

        /// What the player can do: fold, check or call, a minimum raise, a pot-sized raise, or all in.
        func humanTurn(_ i: Int, toCall: Int, street: String) async throws -> Bool {
            let s = seats[i]!
            let cap = s.bet + s.stack
            let minTo = min(cap, currentBet + lastRaise)
            let potTo = min(cap, currentBet + max(lastRaise, pot() + toCall))
            var options = [toCall > 0 ? "Fold" : "Check", toCall > 0 ? (toCall >= s.stack ? "Call all in $\(s.stack)" : "Call $\(toCall)") : nil]
                .compactMap { $0 }
            var targets: [Int?] = toCall > 0 ? [nil, -1] : [-1]   // nil = fold, -1 = check/call
            if cap > currentBet && s.stack > toCall {
                for t in [minTo, potTo, cap] where t > currentBet && !targets.contains(t) {
                    options.append(t == cap ? "All in $\(cap)" : "\(currentBet == 0 ? "Bet" : "Raise to") $\(t)")
                    targets.append(t)
                }
            }
            let made = board.count >= 3 ? holdemBestName(game, s.hole, board) : nil
            let title = "\(street)\(made.map { " · you have \($0)" } ?? "") · pot $\(pot())" + (toCall > 0 ? " · $\(toCall) to call" : "")
            let auto = toCall > 0 ? (toCall <= bigBlind * 2 ? 1 : 0) : 0
            let pick = try await host.option(i, title, options, auto: auto)
            switch targets[pick] {
            case nil: return act(i, .fold, toCall: toCall)
            case -1: return act(i, .call, toCall: toCall)
            case let t?: return act(i, .raise(to: t), toCall: toCall)
            }
        }

        /// Applies a move; true when it was a raise that reopens the betting.
        func act(_ i: Int, _ m: Move, toCall: Int) -> Bool {
            switch m {
            case .fold where toCall > 0:
                seats[i]!.folded = true
                seats[i]!.note = "Folds"
                return false
            case .fold, .call:
                move(i, toCall)
                let s = seats[i]!
                seats[i]!.note = s.allIn ? "All in" : toCall > 0 ? "Calls $\(toCall)" : "Checks"
                return false
            case .raise(let to):
                let s = seats[i]!
                let cap = s.bet + s.stack
                let target = min(cap, max(to, currentBet + lastRaise))
                guard target > currentBet else { return act(i, .call, toCall: toCall) }
                let opened = currentBet == 0
                move(i, target - s.bet)
                if target - currentBet >= lastRaise { lastRaise = target - currentBet }
                currentBet = target
                seats[i]!.note = seats[i]!.allIn ? "All in $\(target)" : opened ? "Bets $\(target)" : "Raises to $\(target)"
                return true
            }
        }

        /// The guests: a quick estimate of how often this hand wins, then bet, call or fold against the price.
        func decide(_ i: Int, toCall: Int) -> Move {
            let s = seats[i]!
            let rivals = max(1, inHand().count - 1)
            let eq = pow(equity(game, s.hole, board), Double(rivals))
            let potNow = pot()
            let odds = toCall > 0 ? Double(toCall) / Double(potNow + toCall) : 0
            let r = Double.random(in: 0..<1)
            let a = s.aggression
            if raises < 2 && eq > 0.7 - 0.1 * a && r < 0.4 + 0.3 * a {
                if eq > 0.85 && r < 0.05 { return .raise(to: s.bet + s.stack) }
                return .raise(to: currentBet + max(lastRaise, Int(Double(max(potNow, 4)) * Double.random(in: 0.5...0.8))))
            }
            if raises < 2 && eq > 0.5 - 0.1 * a && r < 0.25 + 0.3 * a {
                return .raise(to: currentBet + max(lastRaise, Int(Double(max(potNow, 4)) * Double.random(in: 0.35...0.7))))
            }
            if toCall == 0 {
                return raises > 0 ? .call : r < 0.08 + 0.12 * a ? .raise(to: max(bigBlind, potNow / 2)) : .call
            }
            if eq + 0.05 >= odds { return .call }
            if toCall <= bigBlind && r < 0.5 { return .call }
            return .fold
        }

        // Before the flop, the action starts left of the big blind; afterwards, left of the button.
        try await bettingRound(first: nextLive(after: bb), street: "Before the flop")
        var flopSeen = false
        for (street, count) in [("Flop", 3), ("Turn", 1), ("River", 1)] {
            guard inHand().count > 1 else { break }
            board += deck.draw(count)
            flopSeen = true
            for k in inHand() where !seats[k]!.allIn { seats[k]!.note = "" }
            host.caption("The \(street.lowercased()): \(board.suffix(count).map(\.label).joined(separator: " "))")
            refresh()
            try await host.pause(0.9)
            if canAct().count >= 2 { try await bettingRound(first: nextLive(after: button), street: street) }
        }

        // Showdown: each side pot goes to the best hand among the players who put in that much.
        let contenders = inHand()
        let total = pot()
        let cut = flopSeen ? rake(total) : 0
        var won = [Int](repeating: 0, count: n)
        var scores: [Int: HandScore] = [:]
        var lines: [String] = []
        if contenders.count == 1 {
            won[contenders[0]] = total - cut
            lines.append("\(who(contenders[0])) win\(contenders[0] == host.human ? "" : "s") $\(total - cut) — everyone else folded")
        } else {
            shown = true
            for i in contenders { scores[i] = MoneyTable.holdemBest(game, hole: seats[i]!.hole, board: board) }
            let levels = Array(Set(contenders.map { seats[$0]!.put })).sorted()
            var prev = 0
            var raked = 0
            var lastWinners: [Int] = []
            var pots: [(winners: [Int], amount: Int, score: HandScore)] = []
            for level in levels {
                var part = seats.reduce(0) { $0 + min($1?.put ?? 0, level) - min($1?.put ?? 0, prev) }
                let take = min(cut - raked, part)
                raked += take
                part -= take
                let eligible = contenders.filter { seats[$0]!.put >= level }
                let best = eligible.map { scores[$0]! }.max { beats($1, $0) }!
                let winners = eligible.filter { compare(scores[$0]!, best) == 0 }
                for (k, w) in winners.enumerated() { won[w] += part / winners.count + (k == 0 ? part % winners.count : 0) }
                if part > 0 {
                    // One line per winner (or tie), even when she takes several side pots.
                    if let k = pots.firstIndex(where: { $0.winners == winners }) { pots[k].amount += part }
                    else { pots.append((winners, part, best)) }
                }
                lastWinners = winners
                prev = level
            }
            // Chips nobody else could match (folded players' extra) go to the last winners.
            let leftover = total - cut - won.reduce(0, +)
            if leftover > 0, let w = lastWinners.first { won[w] += leftover }
            lines = pots.map { p in
                p.winners.map(who).joined(separator: " & ") + " win\(p.winners.count == 1 && p.winners[0] != host.human ? "s" : "") $\(p.amount) with \(Poker5(rawValue: p.score[0])!.name.lowercased())"
            }
        }
        for i in seats.indices where seats[i] != nil {
            if let s = scores[i] { seats[i]!.note = Poker5(rawValue: s[0])!.name }
        }
        refresh()

        let results: [SeatResult?] = seats.indices.map { i in
            guard let s = seats[i] else { return nil }
            let net = won[i] - s.put
            let note = s.folded ? "Folds" : won[i] > 0 ? "Wins $\(won[i])" + (scores[i].map { " · \(Poker5(rawValue: $0[0])!.name.lowercased())" } ?? "")
                                                       : scores[i].map { "Loses with \(Poker5(rawValue: $0[0])!.name.lowercased())" } ?? "Loses"
            return SeatResult(net: net, note: note)
        }
        return HandResult(felt: felt(), seats: results,
                          dealerNote: lines.joined(separator: " · ") + (cut > 0 ? " · house rake $\(cut)" : ""))
    }

    private static func holdemBestName(_ game: CasinoGame, _ hole: [Card], _ board: [Card]) -> String {
        let s = MoneyTable.holdemBest(game, hole: hole, board: board)
        return s[0] == Poker5.pair.rawValue ? "a pair of \(Card(rank: s[1], suit: 0).rankText)s" : Poker5(rawValue: s[0])!.name.lowercased()
    }

    /// How often `hole` beats one random hand once the board is dealt out (a short Monte Carlo run).
    private static func equity(_ game: CasinoGame, _ hole: [Card], _ board: [Card], trials: Int = 60) -> Double {
        let known = Set(hole.map { [$0.rank, $0.suit] } + board.map { [$0.rank, $0.suit] })
        let rest = (2...14).flatMap { r in (0..<4).map { Card(rank: r, suit: $0, wild: game.deucesWild && r == 2) } }
            .filter { !known.contains([$0.rank, $0.suit]) }
        var wins = 0.0
        for _ in 0..<trials {
            var pool = rest.shuffled()
            var b = board
            while b.count < 5 { b.append(pool.removeLast()) }
            let theirs = (0..<hole.count).map { _ in pool.removeLast() }
            switch compare(MoneyTable.holdemBest(game, hole: hole, board: b), MoneyTable.holdemBest(game, hole: theirs, board: b)) {
            case 1: wins += 1
            case 0: wins += 0.5
            default: break
            }
        }
        return wins / Double(trials)
    }
}
