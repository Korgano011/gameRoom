import Foundation

struct PayRow: Identifiable {
    let hand: VPHand
    let name: String
    /// Credits paid per credit bet.
    let pays: Int
    /// What 5 credits pays, when it isn't simply 5 × `pays` (the royal's max-bet bonus).
    var maxPays: Int? = nil

    var id: VPHand { hand }

    func payout(bet: Int) -> Int {
        if bet == 5, let maxPays { return maxPays }
        return pays * bet
    }
}

/// The five games on the Princess of Poker Part II app, in order. Each is ordinary five-card draw video poker:
/// deal five, hold what you like, draw once. Every game but Deuces Wild Deluxe has Flush Fever: a winning flush
/// starts seven free fever games in the flush's suit, and every card of that suit that turns up pays the wager.
/// A flush during the fever retriggers it. Deuces Wild Deluxe pays 25 times the wager for a natural four of a kind.
enum VPGame: Int, CaseIterable, Codable {
    case flushFever, deucesDeluxe, jokerFever, doubleJokerFever, sneakyFever

    static let count = allCases.count
    /// The game you reach by playing the max bet every hand of the first five.
    static let finalGame = count + 1

    var number: Int { rawValue + 1 }

    var title: String {
        switch self {
        case .flushFever: "Flush Fever"
        case .deucesDeluxe: "Deuces Wild Deluxe"
        case .jokerFever: "Joker Poker Flush Fever"
        case .doubleJokerFever: "Double Joker Flush Fever"
        case .sneakyFever: "Sneaky Queens Flush Fever"
        }
    }

    var hasFever: Bool { self != .deucesDeluxe }
    var sneakyQueens: Bool { self == .sneakyFever }

    var rules: WildRules {
        switch self {
        case .flushFever, .sneakyFever: .natural(minPair: 11)
        case .deucesDeluxe: .deuces
        case .jokerFever: .joker(minPair: 13)
        // Double Joker pays from two pair up: no pair is high enough on its own.
        case .doubleJokerFever: .joker(minPair: 15)
        }
    }

    var jokers: Int {
        switch self {
        case .jokerFever: 1
        case .doubleJokerFever: 2
        default: 0
        }
    }

    func isWild(_ c: Card) -> Bool { rules.isWild(c) }

    func evaluate(_ cards: [Card]) -> VPHand {
        let h = HandEval.videoPoker(cards, rules)
        // Deuces Wild Deluxe: four of a kind without a single deuce is the natural four of a kind.
        if self == .deucesDeluxe, h == .quads, !cards.contains(where: isWild) { return .naturalQuads }
        return h
    }

    var paytable: [PayRow] {
        switch self {
        case .flushFever, .sneakyFever:
            [PayRow(hand: .royal, name: "Royal Flush", pays: 250, maxPays: 4000),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 50),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 25),
             PayRow(hand: .fullHouse, name: "Full House", pays: 9),
             PayRow(hand: .flush, name: "Flush · Fever!", pays: 6),
             PayRow(hand: .straight, name: "Straight", pays: 4),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 3),
             PayRow(hand: .twoPair, name: "Two Pair", pays: 2),
             PayRow(hand: .highPair, name: "Jacks or Better", pays: 1)]
        case .deucesDeluxe:
            [PayRow(hand: .royal, name: "Natural Royal", pays: 250, maxPays: 4000),
             PayRow(hand: .fourDeuces, name: "4 Deuces", pays: 200),
             PayRow(hand: .naturalQuads, name: "Natural 4 of a Kind", pays: 25),
             PayRow(hand: .wildRoyal, name: "Wild Royal", pays: 25),
             PayRow(hand: .fiveKind, name: "5 of a Kind", pays: 15),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 9),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 4),
             PayRow(hand: .fullHouse, name: "Full House", pays: 3),
             PayRow(hand: .flush, name: "Flush", pays: 2),
             PayRow(hand: .straight, name: "Straight", pays: 2),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 1)]
        case .jokerFever:
            [PayRow(hand: .royal, name: "Natural Royal", pays: 250, maxPays: 4000),
             PayRow(hand: .fiveKind, name: "5 of a Kind", pays: 200),
             PayRow(hand: .wildRoyal, name: "Wild Royal", pays: 100),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 50),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 20),
             PayRow(hand: .fullHouse, name: "Full House", pays: 7),
             PayRow(hand: .flush, name: "Flush · Fever!", pays: 5),
             PayRow(hand: .straight, name: "Straight", pays: 3),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 2),
             PayRow(hand: .twoPair, name: "Two Pair", pays: 1),
             PayRow(hand: .highPair, name: "Kings or Better", pays: 1)]
        case .doubleJokerFever:
            [PayRow(hand: .royal, name: "Natural Royal", pays: 800, maxPays: 4000),
             PayRow(hand: .wildRoyal, name: "Wild Royal", pays: 100),
             PayRow(hand: .fiveKind, name: "5 of a Kind", pays: 50),
             PayRow(hand: .straightFlush, name: "Straight Flush", pays: 25),
             PayRow(hand: .quads, name: "4 of a Kind", pays: 9),
             PayRow(hand: .fullHouse, name: "Full House", pays: 5),
             PayRow(hand: .flush, name: "Flush · Fever!", pays: 4),
             PayRow(hand: .straight, name: "Straight", pays: 3),
             PayRow(hand: .trips, name: "3 of a Kind", pays: 2),
             PayRow(hand: .twoPair, name: "Two Pair", pays: 1)]
        }
    }

    func row(for hand: VPHand) -> PayRow? { paytable.first { $0.hand == hand } }
}

// MARK: - Flush Fever

enum FlushFever {
    static let games = 7

    /// The suit a winning flush (or straight flush, or royal) starts the fever in: the suit of its natural cards.
    static func suit(of cards: [Card], result: VPHand, wild: (Card) -> Bool) -> Suit? {
        guard [.flush, .straightFlush, .wildRoyal, .royal].contains(result) else { return nil }
        return cards.first { !wild($0) && !$0.isJoker }?.suit
    }

    /// How many of these cards are in the fever suit (jokers have no suit).
    static func count(_ cards: [Card], suit: Suit) -> Int {
        cards.filter { !$0.isJoker && $0.suit == suit }.count
    }
}

/// A simple, sensible hold for five-card draw: made hands, wild cards, four to a flush or straight, a pair, high cards.
enum VPStrategy {
    static func holds(_ cards: [Card], game: VPGame) -> Set<Int> {
        let wild = game.isWild
        let all = Set(cards.indices)
        let result = game.evaluate(cards)
        if result >= .straight { return all }
        let wilds = Set(cards.indices.filter { wild(cards[$0]) })
        let nat = cards.indices.filter { !wild(cards[$0]) }
        let counts = Dictionary(grouping: nat, by: { cards[$0].rank })
        // Sets and pairs.
        let sets = counts.values.filter { $0.count >= 2 }
        if sets.contains(where: { $0.count >= 3 }) || sets.count >= 2 {
            return wilds.union(sets.flatMap { $0 })
        }
        // Four to a flush (wilds included).
        if let suited = Dictionary(grouping: nat, by: { cards[$0].suit }).values.first(where: { $0.count + wilds.count >= 4 }) {
            return wilds.union(suited)
        }
        if let pair = sets.first { return wilds.union(pair) }
        // Four to a straight (wilds filling the gaps).
        let ranks = Set(nat.map { cards[$0].rank })
        for high in stride(from: 14, through: 5, by: -1) {
            let window = high == 5 ? Set([14, 2, 3, 4, 5]) : Set((high - 4)...high)
            let inside = ranks.intersection(window)
            if inside.count + wilds.count >= 4 {
                var keep = wilds
                for r in inside { keep.insert(nat.first { cards[$0].rank == r }!) }
                return keep
            }
        }
        if !wilds.isEmpty { return wilds }
        // High cards: up to two, jacks or better.
        let highs = nat.filter { cards[$0].rank >= 11 }.sorted { cards[$0].rank > cards[$1].rank }
        return Set(highs.prefix(2))
    }
}
