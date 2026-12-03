import SwiftUI

enum Suit: Int, CaseIterable, Codable, Hashable {
    case clubs, diamonds, hearts, spades

    var symbol: String { ["♣", "♦", "♥", "♠"][rawValue] }
    var isRed: Bool { self == .diamonds || self == .hearts }
}

struct Card: Identifiable, Hashable, Codable {
    /// 2…14 (ace high); 0 is the joker.
    let rank: Int
    let suit: Suit

    /// Jokers are 52…55, one per suit.
    var id: Int { rank == 0 ? 52 + suit.rawValue : (rank - 2) * 4 + suit.rawValue }
    var isJoker: Bool { rank == 0 }

    static let joker = Card(rank: 0, suit: .spades)

    /// The jack of spades and the jack of hearts are drawn in profile — the "one-eyed jacks".
    var isOneEyedJack: Bool { rank == 11 && (suit == .spades || suit == .hearts) }

    var rankText: String {
        switch rank {
        case 14: "A"
        case 13: "K"
        case 12: "Q"
        case 11: "J"
        case 0: "★"
        default: "\(rank)"
        }
    }

    var text: String { isJoker ? "Joker" : rankText + suit.symbol }
}

enum Deck {
    static func shuffled(joker: Bool = false) -> [Card] {
        shuffled(jokers: joker ? 1 : 0)
    }

    /// A 52-card deck plus up to four jokers.
    static func shuffled(jokers: Int) -> [Card] {
        var cards = Suit.allCases.flatMap { s in (2...14).map { Card(rank: $0, suit: s) } }
        let order: [Suit] = [.spades, .hearts, .clubs, .diamonds]
        cards += order.prefix(max(0, min(4, jokers))).map { Card(rank: 0, suit: $0) }
        return cards.shuffled()
    }
}

// MARK: - Card backs (bought in the shop)

enum CardBack: String, CaseIterable, Codable, Identifiable {
    case classicRed, royalBlue, midnight, emerald, goldLeaf, rosePink

    var id: String { rawValue }

    var name: String {
        switch self {
        case .classicRed: "Classic Red"
        case .royalBlue: "Royal Blue"
        case .midnight: "Midnight Black"
        case .emerald: "Emerald"
        case .goldLeaf: "Gold Leaf"
        case .rosePink: "Rose Pink"
        }
    }

    var colors: [Color] {
        switch self {
        case .classicRed: [Color(red: 0.75, green: 0.1, blue: 0.12), Color(red: 0.45, green: 0.03, blue: 0.06)]
        case .royalBlue: [Color(red: 0.15, green: 0.3, blue: 0.85), Color(red: 0.05, green: 0.1, blue: 0.45)]
        case .midnight: [Color(white: 0.2), Color(white: 0.02)]
        case .emerald: [Color(red: 0.1, green: 0.6, blue: 0.35), Color(red: 0.0, green: 0.3, blue: 0.15)]
        case .goldLeaf: [Color(red: 0.98, green: 0.82, blue: 0.35), Color(red: 0.7, green: 0.5, blue: 0.1)]
        case .rosePink: [Color(red: 1, green: 0.55, blue: 0.75), Color(red: 0.8, green: 0.2, blue: 0.5)]
        }
    }

    var trim: Color { self == .goldLeaf ? Color(white: 0.15) : Color(red: 1, green: 0.85, blue: 0.4) }
    var emblem: String {
        switch self {
        case .classicRed: "♦"
        case .royalBlue: "♠"
        case .midnight: "♛"
        case .emerald: "♣"
        case .goldLeaf: "♚"
        case .rosePink: "♥"
        }
    }
}

private struct CardBackKey: EnvironmentKey {
    static let defaultValue = CardBack.classicRed
}

extension EnvironmentValues {
    var cardBack: CardBack {
        get { self[CardBackKey.self] }
        set { self[CardBackKey.self] = newValue }
    }
}

// MARK: - Card view

/// A playing card face (or back). `wild` outlines wild cards; `held` shows the HELD banner.
struct CardView: View {
    let card: Card?
    var faceUp = true
    var held = false
    var wild = false
    var dim = false
    /// Hearts: the queen of spades drawn as the black-haired Queen of Spades.
    var pinup = false
    var width: CGFloat = 64

    @Environment(\.cardBack) private var cardBack

    private var height: CGFloat { width * 1.42 }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: width * 0.1)
                .fill(faceUp && card != nil ? Color.white : Color.clear)
            if let card, faceUp {
                face(card)
            } else if card != nil {
                back
            } else {
                RoundedRectangle(cornerRadius: width * 0.1)
                    .strokeBorder(.white.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
        }
        .frame(width: width, height: height)
        .overlay {
            if wild && faceUp && card != nil {
                RoundedRectangle(cornerRadius: width * 0.1)
                    .strokeBorder(Color.yellow, lineWidth: 3)
            }
        }
        .overlay(alignment: .bottom) {
            if wild && faceUp, let card, !card.isJoker {
                Text("WILD")
                    .font(.system(size: width * 0.18, weight: .black, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 5)
                    .background(Color.yellow, in: Capsule())
                    .padding(.bottom, width * 0.06)
            }
        }
        .overlay(alignment: .top) {
            if held {
                Text("HELD")
                    .font(.system(size: width * 0.2, weight: .black, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 6)
                    .background(Color.yellow, in: Capsule())
                    .offset(y: -width * 0.16)
            }
        }
        .opacity(dim ? 0.45 : 1)
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
    }

    @ViewBuilder private func face(_ card: Card) -> some View {
        let color: Color = card.isJoker ? .purple : (card.suit.isRed ? .red : .black)
        if card.isJoker {
            JokerFace(width: width)
        } else if pinup || (card.rank == 12 && (card.suit == .spades || card.suit == .diamonds) && width >= 56) {
            // The Queens of Spades and Diamonds get pin-up portraits on the big cards.
            ZStack {
                QueenPortrait(style: card.suit == .diamonds ? .diamonds : .spades)
                VStack {
                    HStack {
                        corner(card, color)
                            .padding(.horizontal, width * 0.03)
                            .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: width * 0.06))
                        Spacer()
                    }
                    Spacer()
                }
                .padding(width * 0.05)
            }
            .clipShape(RoundedRectangle(cornerRadius: width * 0.1))
        } else {
            ZStack {
                VStack {
                    HStack {
                        corner(card, color)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(width * 0.06)
                if card.rank >= 11 && card.rank <= 13 {
                    Text(["J": "♞", "Q": "♛", "K": "♚"][card.rankText] ?? "")
                        .font(.system(size: width * 0.42))
                        .foregroundStyle(color.opacity(0.85))
                        .offset(x: width * 0.06, y: width * 0.12)
                    Text(card.suit.symbol)
                        .font(.system(size: width * 0.2))
                        .foregroundStyle(color)
                        .offset(x: width * 0.28, y: width * 0.46)
                } else {
                    Text(card.suit.symbol)
                        .font(.system(size: width * 0.5))
                        .foregroundStyle(color)
                        .offset(y: width * 0.12)
                }
            }
        }
    }

    private func corner(_ card: Card, _ color: Color) -> some View {
        VStack(spacing: -2) {
            Text(card.rankText).font(.system(size: width * 0.28, weight: .bold, design: .rounded))
            Text(card.suit.symbol).font(.system(size: width * 0.2))
        }
        .foregroundStyle(color)
    }

    private var back: some View {
        RoundedRectangle(cornerRadius: width * 0.1)
            .fill(LinearGradient(colors: cardBack.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                RoundedRectangle(cornerRadius: width * 0.07)
                    .strokeBorder(cardBack.trim.opacity(0.8), lineWidth: max(1, width * 0.025))
                    .padding(width * 0.07)
            }
            .overlay {
                Text(cardBack.emblem).font(.system(size: width * 0.42)).foregroundStyle(cardBack.trim.opacity(0.85))
            }
    }
}

/// The joker: a jester's star on purple, with JOKER across the bottom.
struct JokerFace: View {
    let width: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.55, green: 0.2, blue: 0.85), Color(red: 0.25, green: 0.05, blue: 0.45)],
                           startPoint: .top, endPoint: .bottom)
            Image(systemName: "theatermasks.fill")
                .font(.system(size: width * 0.4))
                .foregroundStyle(.yellow)
                .offset(y: -width * 0.04)
            VStack {
                HStack {
                    Text("★")
                    Spacer()
                    Text("★")
                }
                .font(.system(size: width * 0.2, weight: .black))
                Spacer()
                Text("JOKER")
                    .font(.system(size: width * 0.17, weight: .black, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(width * 0.06)
        }
        .clipShape(RoundedRectangle(cornerRadius: width * 0.1))
        .overlay {
            RoundedRectangle(cornerRadius: width * 0.1)
                .strokeBorder(Color.yellow.opacity(0.7), lineWidth: 1.5)
        }
    }
}
