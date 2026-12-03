import SwiftUI

// MARK: - Your hotel room

/// Your suite upstairs: the safe where every chip you aren't playing with is kept,
/// and a shelf with the ladies who've handed you tournament prizes.
struct HotelRoomView: View {
    let store: GameStore
    let onExit: () -> Void

    @State private var open = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    Button("Lobby", systemImage: "chevron.left", action: onExit)
                    Spacer()
                    VStack(spacing: 0) {
                        Text("Your Suite")
                            .font(.system(.title, design: .serif, weight: .black))
                            .foregroundStyle(gold)
                        Text("Room \(roomNumber)")
                            .font(.system(.caption, design: .rounded, weight: .bold))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer()
                    Color.clear.frame(width: 70, height: 1)
                }
                .foregroundStyle(.white)

                ZStack(alignment: .bottom) {
                    RoomWindow()
                        .frame(height: 170)
                        .padding(.horizontal, 30)
                        .frame(maxHeight: .infinity, alignment: .top)
                    SafeView(chips: store.chips, open: open)
                        .frame(width: 260, height: 240)
                        .onTapGesture { toggle() }
                }
                .frame(height: 380)

                VStack(spacing: 6) {
                    Text("In the safe")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(.white.opacity(0.7))
                    ChipCount(amount: store.chips, size: 30)
                        .foregroundStyle(.yellow)
                    Text("Chips stay locked in here until you take some to a poker table. Whatever you have left when you get up comes right back.")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                    Button(open ? "Close the Safe" : "Open the Safe", systemImage: open ? "lock.fill" : "lock.open.fill") { toggle() }
                        .buttonStyle(.borderedProminent)
                        .tint(.gray)
                        .font(.system(.headline, design: .rounded))
                }

                trophies
                stats
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(LinearGradient(colors: [Color(red: 0.28, green: 0.12, blue: 0.2), Color(red: 0.08, green: 0.03, blue: 0.07)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    /// Each player keeps the same room.
    private var roomNumber: Int {
        let h = store.save.id.uuidString.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xffff }
        return 1_200 + h % 2_400
    }

    private func toggle() {
        Sound.shared.play(open ? .beep : .chime)
        withAnimation(.spring(duration: 0.8)) { open.toggle() }
    }

    private var trophies: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tournament Prizes")
                .font(.system(.title3, design: .serif, weight: .black))
                .foregroundStyle(gold)
            HStack(spacing: 10) {
                ForEach(1...4, id: \.self) { place in
                    VStack(spacing: 4) {
                        QueenPortrait(style: Hostess.style(place), smile: 1)
                            .aspectRatio(100 / 140, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Hostess.tint(place), lineWidth: 2))
                            .saturation(store.save.finishes[place - 1] > 0 ? 1 : 0.15)
                        Text(place == 4 ? "Consolation" : PokerTable.ordinal(place))
                            .font(.system(.caption, design: .rounded, weight: .heavy))
                            .foregroundStyle(Hostess.tint(place))
                        Text("× \(store.save.finishes[place - 1])")
                            .font(.system(.headline, design: .rounded, weight: .black).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.07)))
    }

    private var stats: some View {
        HStack {
            stat("Poker hands", store.save.handsPlayed.formatted())
            stat("Biggest pot", store.save.biggestPot.formatted())
            stat("Tournaments", store.save.finishes.reduce(0, +).formatted())
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.07)))
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .heavy).monospacedDigit())
                .foregroundStyle(.white)
            Text(title)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
    }
}

/// A steel wall safe. Its door swings open to show the chips inside.
struct SafeView: View {
    let chips: Int
    let open: Bool

    var body: some View {
        ZStack {
            // The body and the shelf inside.
            RoundedRectangle(cornerRadius: 14)
                .fill(LinearGradient(colors: [Color(white: 0.42), Color(white: 0.2)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.6), radius: 12, y: 6)
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(white: 0.07))
                .padding(16)
            VStack(spacing: 6) {
                if chips > 0 {
                    ChipTower(tint: Color(red: 0.2, green: 0.4, blue: 0.95), stacks: min(3, max(1, String(chips).count - 1)))
                        .frame(width: 150, height: 100)
                } else {
                    Text("Empty")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(.white.opacity(0.4))
                }
                ChipCount(amount: chips, size: 16)
                    .foregroundStyle(.yellow)
            }
            door
                .padding(10)
                .rotation3DEffect(.degrees(open ? -105 : 0), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Safe, \(open ? "open" : "closed"), \(chips.formatted()) chips inside")
        .accessibilityAddTraits(.isButton)
    }

    private var door: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(LinearGradient(colors: [Color(white: 0.62), Color(white: 0.36)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(white: 0.75), lineWidth: 2))
            // Hinges.
            VStack {
                Capsule().fill(Color(white: 0.25)).frame(width: 8, height: 30)
                Spacer()
                Capsule().fill(Color(white: 0.25)).frame(width: 8, height: 30)
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
            // The combination dial and handle.
            HStack(spacing: 22) {
                ZStack {
                    Circle().fill(RadialGradient(colors: [Color(white: 0.85), Color(white: 0.4)], center: .topLeading, startRadius: 2, endRadius: 60))
                    Circle().strokeBorder(Color(white: 0.2), lineWidth: 3)
                    ForEach(0..<20, id: \.self) { k in
                        Capsule().fill(Color(white: 0.15))
                            .frame(width: 2, height: k % 5 == 0 ? 10 : 5)
                            .offset(y: -34)
                            .rotationEffect(.degrees(Double(k) * 18))
                    }
                    Circle().fill(Color(white: 0.3)).frame(width: 22)
                }
                .frame(width: 84, height: 84)
                .rotationEffect(.degrees(open ? 220 : 0))
                VStack(spacing: 0) {
                    Circle().fill(Color(white: 0.25)).frame(width: 14)
                    Capsule().fill(LinearGradient(colors: [Color(white: 0.8), Color(white: 0.4)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 10, height: 60)
                }
                .rotationEffect(.degrees(open ? 90 : 0), anchor: .top)
            }
            Text("TRICKS or POKER")
                .font(.system(size: 9, weight: .black, design: .serif))
                .foregroundStyle(gold)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 12)
        }
    }
}

/// The view from your window: the casino strip at night.
private struct RoomWindow: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                     with: .linearGradient(Gradient(colors: [Color(red: 0.05, green: 0.05, blue: 0.2), Color(red: 0.35, green: 0.12, blue: 0.4)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.8, y: h * 0.1, width: 26, height: 26)), with: .color(Color(red: 1, green: 0.97, blue: 0.85)))
            for k in 0..<40 {
                let x = Double((k * 97) % 1000) / 1000 * w, y = Double((k * 53) % 400) / 1000 * h
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)), with: .color(.white.opacity(0.7)))
            }
            // Skyline with lit windows.
            var x = 0.0, k = 0
            while x < w {
                let bw = 28.0 + Double((k * 37) % 30), bh = h * (0.3 + Double((k * 61) % 45) / 100)
                let rect = CGRect(x: x, y: h - bh, width: bw, height: bh)
                ctx.fill(Path(rect), with: .color(Color(red: 0.08, green: 0.06, blue: 0.14)))
                for row in stride(from: h - bh + 8, to: h - 6, by: 10) {
                    for col in stride(from: x + 5, to: x + bw - 6, by: 8) where (Int(row) + Int(col) + k) % 3 != 0 {
                        let warm = (Int(col) + k) % 4 == 0
                        ctx.fill(Path(CGRect(x: col, y: row, width: 3.5, height: 4.5)),
                                 with: .color(warm ? Color(red: 1, green: 0.4, blue: 0.75) : Color(red: 1, green: 0.85, blue: 0.4)))
                    }
                }
                x += bw + 4
                k += 1
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            ZStack {
                RoundedRectangle(cornerRadius: 8).strokeBorder(Color(red: 0.55, green: 0.38, blue: 0.2), lineWidth: 10)
                Rectangle().fill(Color(red: 0.55, green: 0.38, blue: 0.2)).frame(width: 6)
            }
        )
        .overlay(alignment: .top) {
            // Curtains.
            HStack {
                curtain
                Spacer()
                curtain.scaleEffect(x: -1)
            }
            .padding(.horizontal, -18)
        }
    }

    private var curtain: some View {
        LinearGradient(colors: [Color(red: 0.6, green: 0.05, blue: 0.2), Color(red: 0.35, green: 0.0, blue: 0.1), Color(red: 0.6, green: 0.05, blue: 0.2)],
                       startPoint: .leading, endPoint: .trailing)
            .frame(width: 40)
            .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 30))
    }
}
