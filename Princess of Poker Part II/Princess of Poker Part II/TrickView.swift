import SwiftUI

/// Where each seat sits around the card table (fractions of the table area), clockwise from Emerald.
let trickSpots4: [CGPoint] = [CGPoint(x: 0.5, y: 0.88), CGPoint(x: 0.13, y: 0.47), CGPoint(x: 0.5, y: 0.12), CGPoint(x: 0.87, y: 0.47)]
/// Where each seat's card lands in the trick, toward that seat.
let trickCardSpots4: [CGPoint] = [CGPoint(x: 0.5, y: 0.6), CGPoint(x: 0.36, y: 0.47), CGPoint(x: 0.5, y: 0.34), CGPoint(x: 0.64, y: 0.47)]

let trickBackground = LinearGradient(colors: [Color(red: 0.05, green: 0.25, blue: 0.15), Color(red: 0.0, green: 0.08, blue: 0.05)],
                                     startPoint: .top, endPoint: .bottom)

struct TrickView: View {
    @Bindable var table: TrickTable
    /// "Day 3 · Morning"
    let day: String
    let felt: Color

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(day) · \(table.game.name) · Hand \(table.handNumber)" + (table.totalHands.map { " of \($0)" } ?? ""))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                Spacer()
                Text("Just for fun")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color("emerald"))
            }
            .foregroundStyle(.white)
            .padding(.horizontal)

            scoreboard
                .padding(.horizontal)

            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    CasinoFelt(felt: felt, size: size)

                    if let c = table.contract {
                        Text(c)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.yellow)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: size.width * 0.55)
                            .position(x: size.width * 0.5, y: size.height * 0.24)
                    }

                    if table.game == .trex && table.trexContract == .trex {
                        trexLayout(width: min(34, size.width * 0.08))
                            .position(x: size.width * 0.5, y: size.height * 0.47)
                    }

                    ForEach(table.trick, id: \.card.id) { play in
                        let p = trickCardSpots4[play.seat]
                        CardView(card: play.card, width: min(50, size.width * 0.12))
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
                        .lineLimit(4)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: size.width * 0.56)
                        .position(x: size.width * 0.5, y: size.height * 0.74)

                    ForEach(Array(table.players.enumerated()), id: \.offset) { i, player in
                        TrickSeat(isPrincess: player.isPrincess, skin: player.skin, look: player.look, label: label(i),
                                  isTurn: table.turn == i, detail: detail(i), note: player.note,
                                  cardsHeld: player.isHuman ? 0 : player.hand.count, dimmed: player.out && table.game == .skat)
                            .position(x: size.width * trickSpots4[i].x, y: size.height * trickSpots4[i].y)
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

            actionBar
                .padding(.horizontal)
                .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .background(trickBackground.ignoresSafeArea())
        .animation(.default, value: table.banner)
    }

    private func label(_ i: Int) -> String {
        let p = table.players[i]
        var name = p.isHuman ? "Emerald" : p.isPrincess ? "Princess" : p.name
        if p.isPrincess && table.partnerships { name += " · partner" }
        if table.maker == i && table.game == .skat { name += " · declarer" }
        if table.dealer == i && table.game != .trex { name += " ·D" }
        return name
    }

    private func detail(_ i: Int) -> String {
        let p = table.players[i]
        let tricks = "\(p.tricks) trick\(p.tricks == 1 ? "" : "s")"
        switch table.game {
        case .threeOhFour, .fortyFives, .put:
            return p.tricks > 0 ? tricks : ""
        case .ninetyNine, .bluke:
            // 99's bids are laid face down: the others' show once the hand is scored.
            let shown = p.isHuman || table.game == .bluke || table.banner != nil
            let bid = shown ? (p.bid.map { "/\($0)" } ?? "") : ""
            return "\(p.score) pts · \(p.tricks)\(bid)"
        case .skat:
            return p.out ? "\(p.score) pts · sitting out" : "\(p.score) pts" + (p.tricks > 0 ? " · \(tricks)" : "")
        case .trex:
            return "\(p.score) pts"
        case .twentyFive:
            return "\(p.score) of 25"
        default:
            return "\(p.score) pts" + (p.tricks > 0 ? " · \(tricks)" : "")
        }
    }

    private var scoreboard: some View {
        HStack(spacing: 10) {
            if table.partnerships {
                ForEach(0..<2, id: \.self) { t in
                    VStack(spacing: 0) {
                        Text(table.teamNames[t]).font(.system(size: 11, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(table.teamScore[t])")
                            .font(.system(size: 16, weight: .heavy, design: .rounded).monospacedDigit())
                            .foregroundStyle(t == 0 ? Color("emerald") : .orange)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text(table.goalText)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(2)
                .frame(maxWidth: table.partnerships ? 130 : .infinity)
        }
        .foregroundStyle(.white)
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
    }

    /// Trex: each suit's run, from its lowest card to its highest.
    private func trexLayout(width: CGFloat) -> some View {
        HStack(spacing: 6) {
            ForEach(Suit.allCases, id: \.self) { s in
                VStack(spacing: 2) {
                    if let r = table.layout[s] {
                        CardView(card: Card(rank: r.upperBound, suit: s), width: width)
                        if r.count > 1 {
                            Text("\(r.count)")
                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            CardView(card: Card(rank: r.lowerBound, suit: s), width: width)
                        }
                    } else {
                        CardView(card: nil, width: width)
                    }
                }
            }
        }
    }

    /// Emerald's cards in a fan: tap to play (or to pick, when the table asks her to choose cards). Cards she can't play are dimmed.
    private var yourHand: some View {
        GeometryReader { geo in
            let hand = table.human.hand
            let w = 50.0
            let step = hand.count > 1 ? min(w + 2, (geo.size.width - w) / Double(hand.count - 1)) : 0
            let picking = table.selecting
            let legal = table.legalForHuman
            HStack(spacing: step - w) {
                ForEach(hand) { card in
                    let raised = picking ? table.selected.contains(card.id) : (table.humanToPlay && legal.contains(card.id))
                    let dim = picking ? !table.selectable.contains(card.id) : (table.humanToPlay && !legal.contains(card.id))
                    Button { table.tap(card) } label: {
                        CardView(card: card, dim: dim, width: w)
                            .overlay {
                                if picking && table.selected.contains(card.id) {
                                    RoundedRectangle(cornerRadius: 5).strokeBorder(Color.yellow, lineWidth: 3)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .offset(y: raised ? -12 : 0)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .frame(height: 86)
    }

    private func waiting(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.system(.callout, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
            Spacer()
        }
        .frame(minHeight: 46)
    }

    @ViewBuilder private var actionBar: some View {
        switch table.ask {
        case .bid(let options):
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(options, id: \.self) { o in
                        Button(o.label) { table.answer(o.value) }
                            .font(.system(.subheadline, design: .rounded, weight: .heavy))
                            .buttonStyle(.borderedProminent)
                            .tint(o.label == "Pass" || o.label == "Fold" || o.label == "Leave it" ? .gray : Color("emerald"))
                    }
                }
            }
            .frame(minHeight: 46)
        case .select(let lo, let hi):
            HStack {
                Text(selectionText(lo, hi))
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button(table.selectButton) { table.confirmSelection() }
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .buttonStyle(.borderedProminent)
                    .tint(Color("emerald"))
                    .disabled(!table.selectReady)
            }
            .frame(minHeight: 46)
        case .play:
            HStack {
                Text("Emerald's turn — tap a raised card to play it.")
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
                if table.canPut {
                    Button("I put!") { table.sayPut() }
                        .font(.system(.subheadline, design: .rounded, weight: .heavy))
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                }
            }
            .frame(minHeight: 46)
        case .none:
            if table.finished {
                Text("The \(table.game.name) game is over.")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.white)
            } else {
                waiting(table.turn.map { "\(table.players[$0].name) is thinking…" } ?? " ")
            }
        }
    }

    private func selectionText(_ lo: Int, _ hi: Int) -> String {
        let n = table.selected.count
        if table.game == .ninetyNine {
            let bid = table.human.hand.filter { table.selected.contains($0.id) }.reduce(0) { $0 + table.code99($1.suit) }
            return "\(n) of 3 picked · bid \(bid)"
        }
        return lo == hi ? "Tap \(lo) card\(lo == 1 ? "" : "s") · \(n) picked" : "Tap up to \(hi) cards · \(n) picked"
    }
}

/// A player's place at the card table: her portrait, name, score line, a note, and her face-down cards.
struct TrickSeat: View {
    let isPrincess: Bool
    let skin: Color
    let look: GirlLook
    let label: String
    let isTurn: Bool
    let detail: String
    let note: String
    let cardsHeld: Int
    var dimmed = false

    var body: some View {
        VStack(spacing: 2) {
            Group {
                if isPrincess { PrincessFace(talking: false) } else { GirlPortrait(skin: skin, look: look) }
            }
            .frame(width: 54, height: 54)
            .background(Circle().fill(Color.white.opacity(0.15)))
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(isTurn ? Color.yellow : Color.white.opacity(0.4), lineWidth: isTurn ? 3 : 1))
            .opacity(dimmed ? 0.45 : 1)
            Text(label)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.yellow)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            if !note.isEmpty {
                Text(note)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(.white.opacity(0.9)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            if cardsHeld > 0 {
                HStack(spacing: -11) {
                    ForEach(0..<min(cardsHeld, 13), id: \.self) { _ in
                        CardView(card: Card(rank: 2, suit: .clubs), faceUp: false, width: 14)
                    }
                }
            }
        }
        .frame(width: 104)
    }
}
