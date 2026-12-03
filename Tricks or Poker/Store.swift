import SwiftUI

// MARK: - Table enhancements sold in the shop

enum Felt: String, CaseIterable, Codable, Identifiable {
    case casinoGreen, royalBlue, burgundy, midnight, violet, teal, champagne, hotPink

    var id: String { rawValue }

    var name: String {
        switch self {
        case .casinoGreen: "Casino Green"
        case .royalBlue: "Royal Blue"
        case .burgundy: "Burgundy"
        case .midnight: "Midnight"
        case .violet: "Violet"
        case .teal: "Lagoon Teal"
        case .champagne: "Champagne"
        case .hotPink: "Hot Pink"
        }
    }

    var color: Color {
        switch self {
        case .casinoGreen: Color(red: 0.05, green: 0.45, blue: 0.22)
        case .royalBlue: Color(red: 0.08, green: 0.25, blue: 0.62)
        case .burgundy: Color(red: 0.5, green: 0.06, blue: 0.15)
        case .midnight: Color(red: 0.1, green: 0.1, blue: 0.16)
        case .violet: Color(red: 0.38, green: 0.14, blue: 0.55)
        case .teal: Color(red: 0.0, green: 0.45, blue: 0.48)
        case .champagne: Color(red: 0.62, green: 0.52, blue: 0.3)
        case .hotPink: Color(red: 0.8, green: 0.15, blue: 0.5)
        }
    }

    var price: Int {
        switch self {
        case .casinoGreen: 0
        case .royalBlue, .burgundy: 1_000
        case .midnight, .violet, .teal: 2_500
        case .champagne, .hotPink: 5_000
        }
    }
}

enum Rail: String, CaseIterable, Codable, Identifiable {
    case walnut, leather, chrome, gold, neon

    var id: String { rawValue }

    var name: String {
        switch self {
        case .walnut: "Walnut Rail"
        case .leather: "Black Leather Rail"
        case .chrome: "Chrome Rail"
        case .gold: "Solid Gold Rail"
        case .neon: "Neon Rail"
        }
    }

    var colors: [Color] {
        switch self {
        case .walnut: [Color(red: 0.5, green: 0.3, blue: 0.13), Color(red: 0.32, green: 0.17, blue: 0.06)]
        case .leather: [Color(white: 0.22), Color(white: 0.06)]
        case .chrome: [Color(white: 0.92), Color(white: 0.55)]
        case .gold: [Color(red: 1, green: 0.88, blue: 0.45), Color(red: 0.72, green: 0.52, blue: 0.12)]
        case .neon: [Color(red: 1, green: 0.2, blue: 0.75), Color(red: 0.2, green: 0.9, blue: 1)]
        }
    }

    var price: Int {
        switch self {
        case .walnut: 0
        case .leather: 1_500
        case .chrome: 3_000
        case .gold: 10_000
        case .neon: 6_000
        }
    }
}

extension CardBack {
    var price: Int {
        switch self {
        case .classicRed: 0
        case .royalBlue, .emerald: 750
        case .midnight, .rosePink: 2_000
        case .goldLeaf: 7_500
        }
    }
}

private struct RailKey: EnvironmentKey { static let defaultValue = Rail.walnut }

extension EnvironmentValues {
    var rail: Rail {
        get { self[RailKey.self] }
        set { self[RailKey.self] = newValue }
    }
}

// MARK: - Trick-taking games (the same lineup as Princess of Poker)

enum TrickGame: String, CaseIterable, Identifiable {
    case hearts, spades, ohHell, pedro, californiaJack, nines, ninetyNine, pepper, dominoHearts, fourHundred, allFours, allFives, knaves, pisti, diamonds, pitch

    var id: String { rawValue }

    var name: String {
        switch self {
        case .hearts: "Hearts"
        case .spades: "Spades"
        case .ohHell: "Oh Hell"
        case .pedro: "Pedro"
        case .californiaJack: "California Jack"
        case .nines: "Nines"
        case .pepper: "Pepper"
        case .dominoHearts: "Domino Hearts"
        case .fourHundred: "400"
        case .allFours: "Big 4s"
        case .allFives: "All Fives"
        case .knaves: "Knaves"
        case .ninetyNine: "Ninety-Nine"
        case .pisti: "Pişti"
        case .diamonds: "Diamonds"
        case .pitch: "Pitch"
        }
    }

    var icon: String {
        switch self {
        case .hearts: "suit.heart.fill"
        case .spades: "suit.spade.fill"
        case .ohHell: "flame.fill"
        case .pedro: "person.2.fill"
        case .californiaJack: "j.circle.fill"
        case .nines: "9.circle.fill"
        case .pepper: "leaf.fill"
        case .dominoHearts: "heart.circle.fill"
        case .fourHundred: "suit.heart"
        case .allFours: "4.square.fill"
        case .allFives: "5.circle.fill"
        case .knaves: "person.3.fill"
        case .ninetyNine: "number.circle.fill"
        case .pisti: "rectangle.stack.fill"
        case .diamonds: "diamond.fill"
        case .pitch: "baseball.fill"
        }
    }

    var blurb: String {
        switch self {
        case .hearts: "Dodge the hearts and the Queen of Spades. Lowest score wins."
        case .spades: "Partners bid their tricks. Spades are always trump."
        case .ohHell: "Bid exactly what you'll take — one card up to thirteen."
        case .pedro: "Partners bid for trump and capture the point cards."
        case .californiaJack: "Win tricks to draw from the stock. High, Low, Jack and Game."
        case .nines: "Three players. Take exactly four tricks to count down from 9."
        case .pepper: "Partners bid for trump with a short euchre deck."
        case .dominoHearts: "Hearts with a stock to draw from — run out and you're safe."
        case .fourHundred: "Partners bid and race to 41."
        case .allFours: "High, Low, Jack and Game — the classic All Fours."
        case .allFives: "Count the fives in the tricks you win. Lay a Magenta 5!"
        case .knaves: "Three players. Tricks score, but the jacks cost you."
        case .ninetyNine: "Three players. Bid by laying down three cards, then take exactly that many tricks."
        case .pisti: "Match the top card or play a jack to capture the pile. A pişti scores big!"
        case .diamonds: "Cards 1–15, no trump. Every suit has an action — collect diamonds for your vault and showroom."
        case .pitch: "No partners. Bid on High, Low, Jack and Game — your first card names trump. First to 11."
        }
    }

    var seats: Int { self == .nines || self == .knaves || self == .ninetyNine ? 3 : 4 }

    var partnerships: Bool { [.spades, .pedro, .pepper, .fourHundred, .allFours].contains(self) }
}

// MARK: - The player's saved state

struct SaveData: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var avatar = Avatar.presets[0]
    var chips = GameStore.startingChips
    var ownedFelts: Set<Felt> = [.casinoGreen]
    var ownedRails: Set<Rail> = [.walnut]
    var ownedBacks: Set<CardBack> = [.classicRed]
    var felt = Felt.casinoGreen
    var rail = Rail.walnut
    var back = CardBack.classicRed
    var handsPlayed = 0
    var biggestPot = 0
    /// Chips taken out of the safe and sitting on a cash table right now.
    var onTable = 0
    /// How many times you've finished 1st, 2nd, 3rd and 4th in a tournament.
    var finishes = [0, 0, 0, 0]

    init() {}

    /// Missing fields fall back to their defaults, so saves from older versions still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SaveData()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
        avatar = try c.decodeIfPresent(Avatar.self, forKey: .avatar) ?? d.avatar
        chips = try c.decodeIfPresent(Int.self, forKey: .chips) ?? d.chips
        ownedFelts = try c.decodeIfPresent(Set<Felt>.self, forKey: .ownedFelts) ?? d.ownedFelts
        ownedRails = try c.decodeIfPresent(Set<Rail>.self, forKey: .ownedRails) ?? d.ownedRails
        ownedBacks = try c.decodeIfPresent(Set<CardBack>.self, forKey: .ownedBacks) ?? d.ownedBacks
        felt = try c.decodeIfPresent(Felt.self, forKey: .felt) ?? d.felt
        rail = try c.decodeIfPresent(Rail.self, forKey: .rail) ?? d.rail
        back = try c.decodeIfPresent(CardBack.self, forKey: .back) ?? d.back
        handsPlayed = try c.decodeIfPresent(Int.self, forKey: .handsPlayed) ?? d.handsPlayed
        biggestPot = try c.decodeIfPresent(Int.self, forKey: .biggestPot) ?? d.biggestPot
        onTable = try c.decodeIfPresent(Int.self, forKey: .onTable) ?? d.onTable
        finishes = try c.decodeIfPresent([Int].self, forKey: .finishes) ?? d.finishes
        if finishes.count != 4 { finishes = d.finishes }
    }
}

/// Every player on this device, each with their own name, avatar, chips and shop purchases.
@Observable final class GameStore {
    static let startingChips = 0
    /// The least you can take to a cash table (ten big blinds).
    static let minBuyIn = 100
    private static let profilesKey = "TricksOrPoker.profiles"
    private static let currentKey = "TricksOrPoker.currentPlayer"
    /// Where the single player was saved before there could be several.
    private static let legacyKey = "TricksOrPoker.save"

    var profiles: [SaveData] { didSet { persist() } }
    /// The player who's playing now; nil shows the choose-a-player screen.
    var currentID: UUID? { didSet { persist() } }

    /// The current player's saved state.
    var save: SaveData {
        get { profiles.first { $0.id == currentID } ?? SaveData() }
        set {
            guard let i = profiles.firstIndex(where: { $0.id == currentID }) else { return }
            var v = newValue
            v.id = profiles[i].id
            profiles[i] = v
        }
    }

    var hasProfile: Bool { currentID != nil && profiles.contains { $0.id == currentID } }
    /// The chips in your hotel-room safe: everything you aren't playing with right now.
    var chips: Int {
        get { save.chips }
        set { save.chips = max(0, newValue) }
    }
    var isBroke: Bool { save.chips <= 0 }

    init() {
        let defaults = UserDefaults.standard
        var list: [SaveData] = []
        if let data = defaults.data(forKey: Self.profilesKey),
           let saved = try? JSONDecoder().decode([SaveData].self, from: data) {
            list = saved
        } else if let data = defaults.data(forKey: Self.legacyKey),
                  let old = try? JSONDecoder().decode(SaveData.self, from: data), !old.name.isEmpty {
            list = [old]   // bring the one player from before over
        }
        // Chips left on a table when the app quit go back in the safe.
        for i in list.indices where list[i].onTable > 0 {
            list[i].chips += list[i].onTable
            list[i].onTable = 0
        }
        profiles = list
        let current = defaults.string(forKey: Self.currentKey).flatMap(UUID.init(uuidString:))
        currentID = list.contains { $0.id == current } ? current : (list.count == 1 ? list[0].id : nil)
        persist()
    }

    private func persist() {
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(profiles) {
            defaults.set(data, forKey: Self.profilesKey)
        }
        defaults.set(currentID?.uuidString, forKey: Self.currentKey)
    }

    // Players

    /// Makes a new player with fresh chips and plays as them.
    func createPlayer(name: String, avatar: Avatar) {
        var p = SaveData()
        p.name = name
        p.avatar = avatar
        profiles.append(p)
        currentID = p.id
    }

    func choose(_ id: UUID) { currentID = id }

    /// Back to the choose-a-player screen.
    func switchPlayer() { currentID = nil }

    /// Removes a player and everything they've won and bought.
    func deletePlayer(_ id: UUID) {
        profiles.removeAll { $0.id == id }
        if currentID == id { currentID = nil }
    }

    // The safe and the tables

    /// Takes chips out of the safe to sit down at a cash table.
    func sitDown(with buyIn: Int) -> Int {
        let amount = min(max(0, buyIn), chips)
        chips -= amount
        save.onTable = amount
        return amount
    }

    /// Your stack at the table after each hand, so nothing is lost if the app quits.
    func tableStack(_ stack: Int) { save.onTable = max(0, stack) }

    /// Getting up: whatever is in front of you goes back in the safe.
    func standUp(with stack: Int) {
        chips += max(0, stack)
        save.onTable = 0
    }

    /// A tournament prize goes straight into the safe.
    func award(place: Int) {
        let k = min(max(place, 1), 4) - 1
        save.finishes[k] += 1
        chips += Hostess.prize(place)
    }

    // Shop

    func buy(_ felt: Felt) -> Bool {
        guard !save.ownedFelts.contains(felt), chips >= felt.price else { return false }
        chips -= felt.price
        save.ownedFelts.insert(felt)
        save.felt = felt
        return true
    }

    func buy(_ rail: Rail) -> Bool {
        guard !save.ownedRails.contains(rail), chips >= rail.price else { return false }
        chips -= rail.price
        save.ownedRails.insert(rail)
        save.rail = rail
        return true
    }

    func buy(_ back: CardBack) -> Bool {
        guard !save.ownedBacks.contains(back), chips >= back.price else { return false }
        chips -= back.price
        save.ownedBacks.insert(back)
        save.back = back
        return true
    }

    /// Start over: back to the starting chips with nothing bought, keeping the name and avatar.
    func resetProfile() {
        var fresh = SaveData()
        fresh.name = save.name
        fresh.avatar = save.avatar
        save = fresh
    }
}

// MARK: - Shared table pieces

/// The oval table: the felt you've chosen, inside the rail you've chosen.
struct CasinoFelt: View {
    let felt: Color
    let size: CGSize
    @Environment(\.rail) private var rail

    var body: some View {
        Ellipse()
            .fill(RadialGradient(colors: [felt.opacity(0.95), felt.opacity(0.7)], center: .center, startRadius: 10, endRadius: size.width * 0.6))
            .overlay(Ellipse().strokeBorder(LinearGradient(colors: rail.colors, startPoint: .top, endPoint: .bottom), lineWidth: 14))
            .overlay(Ellipse().strokeBorder(Color.yellow.opacity(0.5), lineWidth: 2).padding(7))
            .shadow(color: rail == .neon ? Color(red: 1, green: 0.2, blue: 0.75).opacity(0.7) : .black.opacity(0.4), radius: rail == .neon ? 16 : 8)
            .padding(.horizontal, size.width * 0.06)
            .padding(.vertical, size.height * 0.1)
    }
}

struct CasinoBanner: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.callout, design: .rounded, weight: .bold))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(Color.orange.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal)
            .transition(.opacity)
            .id(text)
    }
}

/// A stack of chips with a count, used for bankrolls and bets.
struct ChipCount: View {
    let amount: Int
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "circle.circle.fill")
                .foregroundStyle(.red, .white)
                .font(.system(size: size))
            Text(amount.formatted())
                .font(.system(size: size, weight: .heavy, design: .rounded).monospacedDigit())
                .contentTransition(.numericText())
        }
    }
}
