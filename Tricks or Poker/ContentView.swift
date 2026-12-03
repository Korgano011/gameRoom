import SwiftUI

enum Screen: Equatable {
    case lobby
    case poker(PokerVariant, WildMode, buyIn: Int)
    case tournament(PokerVariant)
    case trick(TrickGame)
    case videoPoker
    case hotel
    case shop
    case profile
}

struct ContentView: View {
    @State private var store = GameStore()
    @State private var screen = Screen.lobby
    @State private var creatingPlayer = false

    var body: some View {
        Group {
            if !store.hasProfile {
                if creatingPlayer || store.profiles.isEmpty {
                    ProfileView(store: store, firstTime: true,
                                onCancel: store.profiles.isEmpty ? nil : { creatingPlayer = false }) {
                        creatingPlayer = false
                        screen = .lobby
                    }
                } else {
                    PlayerSelectView(store: store, onNew: { creatingPlayer = true }) { screen = .lobby }
                }
            } else {
                switch screen {
                case .lobby:
                    LobbyView(store: store) { screen = $0 }
                case .poker(let variant, let wild, let buyIn):
                    PokerScreen(store: store, variant: variant, wild: wild, buyIn: buyIn) { screen = .lobby }
                case .tournament(let variant):
                    TournamentScreen(store: store, variant: variant) { screen = .lobby }
                case .trick(let game):
                    TrickScreen(store: store, game: game) { screen = .lobby }
                case .videoPoker:
                    VideoPokerView(store: store) { screen = .lobby }
                case .hotel:
                    HotelRoomView(store: store) { screen = .lobby }
                case .shop:
                    ShopView(store: store) { screen = .lobby }
                case .profile:
                    ProfileView(store: store, firstTime: false) { screen = .lobby }
                }
            }
        }
        .environment(\.cardBack, store.save.back)
        .environment(\.rail, store.save.rail)
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 760, minHeight: 720)
        #endif
    }
}

// MARK: - Lobby

struct LobbyView: View {
    let store: GameStore
    let go: (Screen) -> Void

    /// The cash table you've picked, waiting for you to choose how many chips to bring.
    @State private var pendingTable: PendingTable?

    struct PendingTable: Identifiable {
        let variant: PokerVariant
        let wild: WildMode
        var id: String { variant.id + wild.id }
    }

    private var canBuyIn: Bool { store.chips >= GameStore.minBuyIn }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                if store.isBroke { brokeCard }
                pokerSection
                trickSection
                bonusSection
                tournamentSection
            }
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .background(LinearGradient(colors: [Color(red: 0.05, green: 0.22, blue: 0.13), Color(red: 0.02, green: 0.06, blue: 0.04)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .sheet(item: $pendingTable) { t in
            BuyInSheet(store: store, variant: t.variant, wild: t.wild) { amount in
                pendingTable = nil
                if let amount { go(.poker(t.variant, t.wild, buyIn: amount)) }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Text("TRICKS")
                Text("or")
                    .font(.system(size: 24, weight: .bold, design: .serif)).italic()
                    .foregroundStyle(gold)
                Text("POKER")
            }
            .font(.system(size: 40, weight: .black, design: .serif))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            HStack(spacing: 12) {
                Button { go(.profile) } label: {
                    HStack(spacing: 10) {
                        AvatarBadge(avatar: store.save.avatar, size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.save.name)
                                .font(.system(.headline, design: .rounded, weight: .heavy))
                            HStack(spacing: 4) {
                                ChipCount(amount: store.chips, size: 18)
                                Text("in safe")
                                    .font(.system(.caption, design: .rounded, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            .foregroundStyle(.yellow)
                        }
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                Spacer(minLength: 4)
                ViewThatFits {
                    headerButtons.labelStyle(.titleAndIcon)
                    headerButtons.labelStyle(.iconOnly)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.08)))
        }
    }

    private var headerButtons: some View {
        HStack(spacing: 8) {
            Button { go(.hotel) } label: {
                Label("Room", systemImage: "key.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.55, green: 0.15, blue: 0.4))
            .accessibilityLabel("Hotel Room")
            Button { store.switchPlayer() } label: {
                Label("Players", systemImage: "person.2.fill")
            }
            .buttonStyle(.bordered)
            .tint(.white)
            Button { go(.shop) } label: {
                Label("Shop", systemImage: "bag.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
        }
        .font(.system(.headline, design: .rounded, weight: .bold))
        .fixedSize()
    }

    private var brokeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Your safe is empty!", systemImage: "exclamationmark.triangle.fill")
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .foregroundStyle(.yellow)
            Text("Enter a free tournament — every finish pays a prize — or win chips with 20 free hands of video poker. The trick-taking games are always open.")
                .font(.system(.callout, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
            Button("Video Poker") { go(.videoPoker) }
                .buttonStyle(.borderedProminent).tint(.blue)
                .font(.system(.headline, design: .rounded))
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.red.opacity(0.3)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.yellow.opacity(0.6), lineWidth: 1.5))
    }

    private func sectionTitle(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(.title2, design: .serif, weight: .black))
                .foregroundStyle(gold)
            Text(subtitle)
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
        }
    }

    private var tournamentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Tournaments", (store.isBroke ? "Open now — your safe is empty. " : "Open only when your safe is empty. ") + "Free to enter. You and three players start with \(PokerTable.tournamentStack.formatted()) tournament chips each; the blinds go up every \(PokerTable.handsPerLevel) hands. Nothing is wild.")
            HStack(spacing: 8) {
                ForEach(1...4, id: \.self) { place in
                    HStack(spacing: 6) {
                        QueenPortrait(style: Hostess.style(place), smile: 1)
                            .frame(width: 30, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                        VStack(alignment: .leading, spacing: 0) {
                            Text(place == 4 ? "4th" : PokerTable.ordinal(place))
                                .font(.system(.caption2, design: .rounded, weight: .heavy))
                                .foregroundStyle(Hostess.tint(place))
                            Text(Hostess.prize(place).formatted())
                                .font(.system(.caption, design: .rounded, weight: .black).monospacedDigit())
                                .foregroundStyle(.white)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.06)))
            // Six games: two across, three even rows.
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(PokerVariant.allCases) { v in
                    Button { go(.tournament(v)) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: v.icon).foregroundStyle(gold)
                            Text(v.name)
                                .font(.system(.subheadline, design: .rounded, weight: .heavy))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            Spacer(minLength: 0)
                            Image(systemName: store.isBroke ? "trophy.fill" : "lock.fill")
                                .foregroundStyle(store.isBroke ? .yellow.opacity(0.8) : .white.opacity(0.6))
                        }
                        .foregroundStyle(.white)
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.4, green: 0.1, blue: 0.35).opacity(0.6)))
                    }
                    .buttonStyle(.plain)
                    .help(v.blurb)
                    .disabled(!store.isBroke)
                    .opacity(store.isBroke ? 1 : 0.5)
                }
            }
        }
    }

    private var pokerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Poker Tables", canBuyIn
                         ? "No-limit, blinds 5/10, against four regulars. Choose how many chips to bring from your safe."
                         : "No-limit, blinds 5/10. You need at least \(GameStore.minBuyIn) chips in your safe to sit down.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                ForEach(PokerVariant.allCases) { v in
                    VStack(alignment: .leading, spacing: 8) {
                        Label(v.name, systemImage: v.icon)
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                            .foregroundStyle(.white)
                        Text(v.blurb)
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.white.opacity(0.75))
                            .fixedSize(horizontal: false, vertical: true)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(WildMode.allCases) { w in
                                Button { pendingTable = PendingTable(variant: v, wild: w) } label: {
                                    Text(w.short)
                                        .font(.system(.caption, design: .rounded, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(w == .none ? .green : .purple)
                                .help(w.detail)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.08)))
                }
            }
            .disabled(!canBuyIn)
            .opacity(canBuyIn ? 1 : 0.5)
        }
    }

    private var trickSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Trick-Taking Games", "Just for fun — no chips needed, no chips at stake.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                ForEach(TrickGame.allCases) { g in
                    Button { go(.trick(g)) } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: g.icon)
                                .font(.title2)
                                .foregroundStyle(gold)
                                .frame(width: 30)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(g.name)
                                    .font(.system(.headline, design: .rounded, weight: .heavy))
                                Text(g.blurb)
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.7))
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("\(g.seats) players\(g.partnerships ? " · partners" : "")")
                                    .font(.system(.caption2, design: .rounded, weight: .bold))
                                    .foregroundStyle(.yellow.opacity(0.8))
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(.white)
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var bonusSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Bonus Game", store.isBroke ? "Open now — your safe is empty." : "Opens only when your safe is empty.")
            bonusCard("Video Poker", "20 free hands: Jacks or Better, Joker Poker, Double Joker, Deuces Wild and One-Eyed Jacks.", "rectangle.grid.1x2.fill", .blue, .videoPoker)
        }
    }

    private func bonusCard(_ title: String, _ text: String, _ icon: String, _ tint: Color, _ target: Screen) -> some View {
        Button { go(target) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: icon).foregroundStyle(tint)
                    Text(title).font(.system(.headline, design: .rounded, weight: .heavy))
                    Spacer()
                    if !store.isBroke { Image(systemName: "lock.fill").foregroundStyle(.white.opacity(0.6)) }
                }
                Text(text)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 90, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 14).fill(tint.opacity(0.18)))
        }
        .buttonStyle(.plain)
        .disabled(!store.isBroke)
        .opacity(store.isBroke ? 1 : 0.5)
    }
}

// MARK: - Poker screen

struct PokerScreen: View {
    let store: GameStore
    let variant: PokerVariant
    let wild: WildMode
    let buyIn: Int
    let onExit: () -> Void

    @State private var table: PokerTable?
    @State private var task: Task<Void, Never>?
    @State private var confirmLeave = false

    var body: some View {
        Group {
            if let table {
                PokerView(table: table, felt: store.save.felt.color) {
                    if table.human.inHand && table.human.put > 0 && table.ask != .nextHand {
                        confirmLeave = true
                    } else {
                        leave()
                    }
                }
            } else {
                Color.black
            }
        }
        .confirmationDialog("Leave the table?", isPresented: $confirmLeave) {
            Button("Fold and Leave", role: .destructive) { leave() }
        } message: {
            Text("You'll fold this hand and lose the chips you've already bet.")
        }
        .onAppear {
            guard table == nil else { return }
            let chips = store.sitDown(with: buyIn)
            let t = PokerTable(variant: variant, wild: wild, name: store.save.name, avatar: store.save.avatar, chips: chips)
            t.onStack = { store.tableStack($0) }
            t.onHandPlayed = { pot in
                store.save.handsPlayed += 1
                store.save.biggestPot = max(store.save.biggestPot, pot)
            }
            table = t
            task = Task { await t.run() }
        }
        .onDisappear { task?.cancel() }
    }

    private func leave() {
        guard let table else { onExit(); return }
        task?.cancel()
        table.abandon()
        store.standUp(with: table.human.stack)
        onExit()
    }
}

/// Choose how many chips to take from your safe to a cash table.
struct BuyInSheet: View {
    let store: GameStore
    let variant: PokerVariant
    let wild: WildMode
    let onDone: (Int?) -> Void

    @State private var amount = 0.0

    private var maxBuyIn: Int { store.chips }
    private var minBuyIn: Int { min(GameStore.minBuyIn, maxBuyIn) }
    private var step: Double { maxBuyIn >= 5_000 ? 100 : maxBuyIn >= 1_000 ? 50 : 10 }

    var body: some View {
        VStack(spacing: 16) {
            Text(wild == .none ? variant.name : "\(wild.short) \(variant.name)")
                .font(.system(.title2, design: .serif, weight: .black))
                .foregroundStyle(gold)
            Text("How many chips will you take from your safe?")
                .font(.system(.callout, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
            ChipCount(amount: Int(amount), size: 34)
                .foregroundStyle(.yellow)
            if maxBuyIn > minBuyIn {
                Slider(value: $amount, in: Double(minBuyIn)...Double(maxBuyIn), step: 1)
                    .tint(.orange)
                HStack(spacing: 8) {
                    ForEach([GameStore.minBuyIn, 500, 1_000, 5_000].filter { $0 > minBuyIn && $0 < maxBuyIn }, id: \.self) { v in
                        preset(v.formatted(), v)
                    }
                    preset("All", maxBuyIn)
                }
            }
            Text("\((store.chips - Int(amount)).formatted()) chips stay locked in your safe.")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))
            HStack(spacing: 12) {
                Button("Cancel") { onDone(nil) }
                    .buttonStyle(.bordered).tint(.white)
                Button("Sit Down") { onDone(Int(amount)) }
                    .buttonStyle(.borderedProminent).tint(.green)
                    .disabled(Int(amount) < minBuyIn)
            }
            .font(.system(.headline, design: .rounded))
        }
        .padding(24)
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.06, green: 0.16, blue: 0.1).ignoresSafeArea())
        .presentationDetents([.medium])
        .onAppear { amount = Double(min(maxBuyIn, max(minBuyIn, 500))) }
        .onChange(of: amount) { _, v in
            // Round to a tidy step, but always allow the very top (all your chips).
            let r = (v / step).rounded() * step
            let tidy = v >= Double(maxBuyIn) ? Double(maxBuyIn) : min(Double(maxBuyIn), max(Double(minBuyIn), r))
            if tidy != v { amount = tidy }
        }
    }

    private func preset(_ label: String, _ v: Int) -> some View {
        Button(label) { amount = Double(v) }
            .buttonStyle(.bordered)
            .tint(.white)
            .font(.system(.caption, design: .rounded, weight: .bold))
    }
}

// MARK: - Tournament screen

/// A free four-player tournament. When you're knocked out (or win), the lady for your place
/// appears with your prize, and it goes into your safe.
struct TournamentScreen: View {
    let store: GameStore
    let variant: PokerVariant
    let onExit: () -> Void

    @State private var table: PokerTable?
    @State private var task: Task<Void, Never>?
    @State private var place: Int?
    @State private var confirmForfeit = false

    var body: some View {
        ZStack {
            if let table {
                PokerView(table: table, felt: store.save.felt.color) {
                    if place == nil && table.finish == nil { confirmForfeit = true } else { onExit() }
                }
            } else {
                Color.black
            }
            if let place {
                PrizeScene(place: place) {
                    store.award(place: place)
                    Sound.shared.chips()
                    onExit()
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: place)
        .confirmationDialog("Forfeit the tournament?", isPresented: $confirmForfeit, titleVisibility: .visible) {
            Button("Forfeit", role: .destructive) {
                task?.cancel()
                table?.abandon()
                onExit()
            }
        } message: {
            Text("You'll leave without a prize.")
        }
        .onAppear {
            guard table == nil else { return }
            let t = PokerTable(tournament: variant, name: store.save.name, avatar: store.save.avatar)
            t.onHandPlayed = { pot in
                store.save.handsPlayed += 1
            }
            t.onFinish = { place = $0 }
            table = t
            task = Task { await t.run() }
        }
        .onDisappear { task?.cancel() }
    }
}

// MARK: - Trick-taking screen

protocol TrickRunnable: AnyObject {
    func run() async
    func abandon()
}

extension TrickTable: TrickRunnable {}
extension HeartsTable: TrickRunnable {}
extension OhHellTable: TrickRunnable {}
extension PedroTable: TrickRunnable {}
extension CaliforniaJackTable: TrickRunnable {}
extension NinesTable: TrickRunnable {}
extension NinetyNineTable: TrickRunnable {}
extension PistiTable: TrickRunnable {}
extension DiamondsTable: TrickRunnable {}
extension PitchTable: TrickRunnable {}

struct TrickScreen: View {
    let store: GameStore
    let game: TrickGame
    let onExit: () -> Void

    @State private var runner: TrickRunnable?
    @State private var task: Task<Void, Never>?

    private let label = "Tricks or Poker"

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Leave", systemImage: "chevron.left", action: leave)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                Spacer()
                Text("Just for fun")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .foregroundStyle(.white)
            .padding(.horizontal)
            .padding(.vertical, 6)
            .background(Color(red: 0.25, green: 0.05, blue: 0.2))
            content
        }
        .onAppear(perform: start)
        .onDisappear { task?.cancel() }
    }

    @ViewBuilder private var content: some View {
        let felt = store.save.felt.color
        switch runner {
        case let t as HeartsTable: HeartsView(table: t, day: label, felt: felt)
        case let t as OhHellTable: OhHellView(table: t, day: label, felt: felt)
        case let t as PedroTable: PedroView(table: t, day: label, felt: felt)
        case let t as CaliforniaJackTable: CaliforniaJackView(table: t, day: label, felt: felt)
        case let t as NinesTable: NinesView(table: t, day: label, felt: felt)
        case let t as NinetyNineTable: NinetyNineView(table: t, day: label, felt: felt)
        case let t as PistiTable: PistiView(table: t, day: label, felt: felt)
        case let t as DiamondsTable: DiamondsView(table: t, day: label, felt: felt)
        case let t as PitchTable: PitchView(table: t, day: label, felt: felt)
        case let t as TrickTable: TrickView(table: t, day: label, felt: felt)
        default: Color.black
        }
    }

    private func start() {
        guard runner == nil else { return }
        let others = Opponent.pick(game.seats - 1)
        var seats: [(name: String, avatar: Avatar, human: Bool, partner: Bool)] = [(store.save.name, store.save.avatar, true, false)]
        for (k, o) in others.enumerated() {
            // Seat 2 (across from you) is your partner in the partnership games.
            seats.append((o.name, o.avatar, false, k + 1 == 2))
        }
        let sound = Sound.shared
        let r: TrickRunnable
        switch game {
        case .hearts:
            r = HeartsTable(players: seats.enumerated().map { HeartsTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .ohHell:
            r = OhHellTable(players: seats.enumerated().map { OhHellTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .pedro:
            r = PedroTable(players: seats.enumerated().map { PedroTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .californiaJack:
            r = CaliforniaJackTable(players: seats.enumerated().map { CaliforniaJackTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .nines:
            r = NinesTable(players: seats.enumerated().map { NinesTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .ninetyNine:
            r = NinetyNineTable(players: seats.enumerated().map { NinetyNineTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .pisti:
            r = PistiTable(players: seats.enumerated().map { PistiTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .diamonds:
            r = DiamondsTable(players: seats.enumerated().map { DiamondsTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .pitch:
            r = PitchTable(players: seats.enumerated().map { PitchTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        case .spades, .pepper, .dominoHearts, .fourHundred, .allFours, .allFives, .knaves:
            r = TrickTable(game: game, players: seats.enumerated().map { TrickTable.Player(id: $0.offset, name: $0.element.name, avatar: $0.element.avatar, isHuman: $0.element.human, isPartner: $0.element.partner) }, sound: sound, pace: 1)
        }
        runner = r
        task = Task { await r.run() }
    }

    private func leave() {
        task?.cancel()
        runner?.abandon()
        onExit()
    }
}

// MARK: - Profile and avatar

struct ProfileView: View {
    let store: GameStore
    /// True when making a new player; false when editing the current one.
    let firstTime: Bool
    /// Making a new player when others already exist: back to the player list.
    var onCancel: (() -> Void)? = nil
    let onDone: () -> Void

    @State private var name = ""
    @State private var avatar = Avatar.presets[0]
    @State private var confirmReset = false
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if firstTime {
                    if let onCancel {
                        HStack {
                            Button("Players", systemImage: "chevron.left", action: onCancel)
                            Spacer()
                        }
                        .foregroundStyle(.white)
                    }
                    Text(store.profiles.isEmpty ? "Welcome to Tricks or Poker" : "New Player")
                        .font(.system(size: 30, weight: .black, design: .serif))
                        .foregroundStyle(gold)
                        .multilineTextAlignment(.center)
                    Text("Pick a name and an avatar. Your hotel-room safe starts empty — win your first chips in a free tournament.")
                        .font(.system(.callout, design: .rounded))
                        .foregroundStyle(.white.opacity(0.8))
                } else {
                    HStack {
                        Button("Lobby", systemImage: "chevron.left", action: onDone)
                        Spacer()
                    }
                    .foregroundStyle(.white)
                }

                AvatarBadge(avatar: avatar, size: 140, highlight: true)

                TextField("Your name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.title3, design: .rounded))
                    .frame(maxWidth: 320)
                    .multilineTextAlignment(.center)

                Text("Choose an avatar")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.white)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 10) {
                    ForEach(Array(Avatar.presets.enumerated()), id: \.offset) { _, a in
                        Button { avatar = a } label: {
                            AvatarBadge(avatar: a, size: 64, highlight: a == avatar)
                        }
                        .buttonStyle(.plain)
                    }
                }

                customizer

                Button(firstTime ? "Take a Seat" : "Save") { save() }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)

                if !firstTime {
                    HStack(spacing: 20) {
                        Button("Start Over…", role: .destructive) { confirmReset = true }
                        Button("Delete Player…", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    }
                    .font(.system(.footnote, design: .rounded))
                }
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(LinearGradient(colors: [Color(red: 0.05, green: 0.22, blue: 0.13), Color(red: 0.02, green: 0.06, blue: 0.04)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .confirmationDialog("Start over with an empty safe? Your chips and everything you've bought will be lost.", isPresented: $confirmReset) {
            Button("Start Over", role: .destructive) {
                store.resetProfile()
                onDone()
            }
        }
        .confirmationDialog("Delete \(store.save.name)? Their chips and everything they've bought will be gone for good.",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete \(store.save.name)", role: .destructive) {
                store.deletePlayer(store.save.id)
                onDone()
            }
        }
        .onAppear {
            guard !firstTime else { return }
            name = store.save.name
            avatar = store.save.avatar
        }
    }

    private var customizer: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Or make it your own")
                .font(.system(.headline, design: .rounded))
            swatches("Skin", Avatar.skins, $avatar.skin)
            swatches("Hair color", Avatar.hairColors.map(\.1), $avatar.hairColor)
            swatches("Shirt", Avatar.shirts, $avatar.shirt)
            swatches("Background", Avatar.backgrounds, $avatar.background)
            Picker("Hair", selection: $avatar.hair) {
                ForEach(Avatar.Hair.allCases, id: \.self) { Text(String(describing: $0).capitalized).tag($0) }
            }
            Picker("Facial hair", selection: $avatar.facialHair) {
                ForEach(Avatar.FacialHair.allCases, id: \.self) { Text(String(describing: $0).capitalized).tag($0) }
            }
            Picker("Hat", selection: $avatar.hat) {
                ForEach(Avatar.Hat.allCases, id: \.self) { Text(String(describing: $0).capitalized).tag($0) }
            }
            Toggle("Glasses", isOn: $avatar.glasses)
            Toggle("Lipstick", isOn: $avatar.lipstick)
            Toggle("Earrings", isOn: $avatar.earrings)
        }
        .foregroundStyle(.white)
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.08)))
    }

    private func swatches(_ title: String, _ colors: [Color], _ selection: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(.caption, design: .rounded, weight: .bold))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(colors.indices, id: \.self) { i in
                        Circle()
                            .fill(colors[i])
                            .frame(width: 28, height: 28)
                            .overlay(Circle().strokeBorder(selection.wrappedValue == i ? Color.yellow : .white.opacity(0.4), lineWidth: selection.wrappedValue == i ? 3 : 1))
                            .onTapGesture { selection.wrappedValue = i }
                    }
                }
                .padding(2)
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        if firstTime {
            store.createPlayer(name: trimmed, avatar: avatar)
        } else {
            store.save.name = trimmed
            store.save.avatar = avatar
        }
        onDone()
    }
}

// MARK: - Choose a player

/// Everyone who plays on this device: pick who's playing, add a new player, or delete one.
struct PlayerSelectView: View {
    let store: GameStore
    let onNew: () -> Void
    let onChosen: () -> Void

    @State private var pendingDelete: SaveData?

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("Who's Playing?")
                    .font(.system(size: 34, weight: .black, design: .serif))
                    .foregroundStyle(gold)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                    ForEach(store.profiles) { p in
                        HStack(spacing: 12) {
                            Button {
                                store.choose(p.id)
                                onChosen()
                            } label: {
                                HStack(spacing: 12) {
                                    AvatarBadge(avatar: p.avatar, size: 60)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(p.name)
                                            .font(.system(.headline, design: .rounded, weight: .heavy))
                                            .lineLimit(1)
                                        ChipCount(amount: p.chips, size: 15)
                                            .foregroundStyle(.yellow)
                                        Text("\(p.handsPlayed) poker hands played")
                                            .font(.system(.caption, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.6))
                                    }
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Button(role: .destructive) { pendingDelete = p } label: {
                                Image(systemName: "trash")
                                    .font(.title3)
                                    .foregroundStyle(.red)
                                    .padding(8)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Delete \(p.name)")
                        }
                        .foregroundStyle(.white)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.08)))
                    }
                }
                Button(action: onNew) {
                    Label("New Player", systemImage: "person.crop.circle.badge.plus")
                        .font(.system(.title3, design: .rounded, weight: .heavy))
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(LinearGradient(colors: [Color(red: 0.05, green: 0.22, blue: 0.13), Color(red: 0.02, green: 0.06, blue: 0.04)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .confirmationDialog(pendingDelete.map { "Delete \($0.name)? Their chips and everything they've bought will be gone for good." } ?? "",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            if let p = pendingDelete {
                Button("Delete \(p.name)", role: .destructive) {
                    store.deletePlayer(p.id)
                    pendingDelete = nil
                }
            }
        }
    }
}

// MARK: - Shop

struct ShopView: View {
    let store: GameStore
    let onExit: () -> Void

    @State private var notice: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button("Lobby", systemImage: "chevron.left", action: onExit)
                    Spacer()
                    Text("Table Shop")
                        .font(.system(.title, design: .serif, weight: .black))
                        .foregroundStyle(gold)
                    Spacer()
                    ChipCount(amount: store.chips, size: 18)
                        .foregroundStyle(.yellow)
                }
                .foregroundStyle(.white)

                preview

                if let notice {
                    Text(notice)
                        .font(.system(.callout, design: .rounded, weight: .bold))
                        .foregroundStyle(.yellow)
                }

                section("Felt") {
                    ForEach(Felt.allCases) { f in
                        item(name: f.name, price: f.price, owned: store.save.ownedFelts.contains(f), equipped: store.save.felt == f,
                             swatch: AnyView(Ellipse().fill(f.color).frame(width: 60, height: 36))) {
                            if store.save.ownedFelts.contains(f) { store.save.felt = f } else { bought(store.buy(f), f.name, f.price) }
                        }
                    }
                }
                section("Rails") {
                    ForEach(Rail.allCases) { r in
                        item(name: r.name, price: r.price, owned: store.save.ownedRails.contains(r), equipped: store.save.rail == r,
                             swatch: AnyView(Ellipse().strokeBorder(LinearGradient(colors: r.colors, startPoint: .top, endPoint: .bottom), lineWidth: 8).frame(width: 60, height: 36))) {
                            if store.save.ownedRails.contains(r) { store.save.rail = r } else { bought(store.buy(r), r.name, r.price) }
                        }
                    }
                }
                section("Card Backs") {
                    ForEach(CardBack.allCases) { b in
                        item(name: b.name, price: b.price, owned: store.save.ownedBacks.contains(b), equipped: store.save.back == b,
                             swatch: AnyView(CardView(card: Card(rank: 2, suit: .clubs), faceUp: false, width: 30).environment(\.cardBack, b))) {
                            if store.save.ownedBacks.contains(b) { store.save.back = b } else { bought(store.buy(b), b.name, b.price) }
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(LinearGradient(colors: [Color(red: 0.2, green: 0.1, blue: 0.03), Color(red: 0.05, green: 0.02, blue: 0.0)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private var preview: some View {
        GeometryReader { g in
            ZStack {
                CasinoFelt(felt: store.save.felt.color, size: g.size)
                HStack(spacing: 6) {
                    CardView(card: Card(rank: 14, suit: .spades), width: 44)
                    CardView(card: Card(rank: 13, suit: .hearts), width: 44)
                    CardView(card: Card(rank: 2, suit: .clubs), faceUp: false, width: 44)
                }
            }
        }
        .frame(height: 180)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .foregroundStyle(.white)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                content()
            }
        }
    }

    private func item(name: String, price: Int, owned: Bool, equipped: Bool, swatch: AnyView, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            swatch.frame(width: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                if owned {
                    Text(equipped ? "In use" : "Owned")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.green)
                } else {
                    ChipCount(amount: price, size: 12)
                        .foregroundStyle(.yellow)
                }
            }
            Spacer()
            Button(equipped ? "Using" : owned ? "Use" : "Buy", action: action)
                .buttonStyle(.borderedProminent)
                .tint(owned ? .blue : .orange)
                .disabled(equipped || (!owned && store.chips < price))
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(equipped ? 0.16 : 0.07)))
    }

    private func bought(_ ok: Bool, _ name: String, _ price: Int) {
        if ok {
            Sound.shared.chips()
            notice = "You bought the \(name)!"
        } else {
            notice = "You need \(price.formatted()) chips for the \(name)."
        }
    }
}

#Preview {
    ContentView()
}
