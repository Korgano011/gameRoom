import SwiftUI

let gold = Color(red: 0.98, green: 0.78, blue: 0.18)

// MARK: - The pin-up ladies

/// A pin-up lady. The Queen of Spades has long, glossy jet-black hair, smoky eyes and red lips;
/// the Queen of Diamonds has long pink hair, a pink gown and a diamond pendant (she also delivers 2nd prize).
/// The other tournament hostesses: emerald hair with diamonds (1st), amber (3rd) and white (consolation).
/// `wink` closes one eye, `pucker` purses her lips, `hand` raises her hand to her lips
/// and `flick` sends it out toward the viewer — everything blowing a kiss needs.
/// `laugh` (how wide her mouth is open) has her squeeze her eyes shut and laugh at you.
struct QueenPortrait: View {
    enum Style { case spades, diamonds, emerald, amber, platinum }

    var style = Style.spades
    var wink = 0.0
    var pucker = 0.0
    var hand = 0.0
    var flick = 0.0
    var laugh = 0.0
    /// A closed-lip smile (0 = none, 1 = full smile).
    var smile = 0.0

    static let skin = Color(red: 0.98, green: 0.84, blue: 0.75)
    static let spadesLips = Color(red: 0.82, green: 0.04, blue: 0.14)
    static let diamondsLips = Color(red: 0.92, green: 0.12, blue: 0.45)

    private var hairMain: Color {
        switch style {
        case .spades: Color(red: 0.07, green: 0.06, blue: 0.09)
        case .diamonds: Color(red: 1, green: 0.48, blue: 0.75)
        case .emerald: Color(red: 0.05, green: 0.62, blue: 0.38)
        case .amber: Color(red: 1, green: 0.62, blue: 0.1)
        case .platinum: Color(red: 0.95, green: 0.95, blue: 0.97)
        }
    }
    private var hairShade: Color {
        switch style {
        case .spades: Color(red: 0.01, green: 0.01, blue: 0.02)
        case .diamonds: Color(red: 0.85, green: 0.25, blue: 0.55)
        case .emerald: Color(red: 0.0, green: 0.34, blue: 0.2)
        case .amber: Color(red: 0.72, green: 0.36, blue: 0.02)
        case .platinum: Color(red: 0.72, green: 0.73, blue: 0.8)
        }
    }
    private var hairShine: Color {
        switch style {
        case .spades: Color(red: 0.4, green: 0.42, blue: 0.55)
        case .diamonds: Color(red: 1, green: 0.8, blue: 0.92)
        case .emerald: Color(red: 0.6, green: 1, blue: 0.8)
        case .amber: Color(red: 1, green: 0.9, blue: 0.6)
        case .platinum: .white
        }
    }
    private var brow: Color {
        switch style {
        case .spades: Color(red: 0.05, green: 0.04, blue: 0.05)
        case .diamonds: Color(red: 0.75, green: 0.25, blue: 0.5)
        case .emerald: Color(red: 0.02, green: 0.3, blue: 0.18)
        case .amber: Color(red: 0.6, green: 0.3, blue: 0.05)
        case .platinum: Color(white: 0.6)
        }
    }
    private var lips: Color {
        switch style {
        case .spades, .emerald: Self.spadesLips
        case .diamonds: Self.diamondsLips
        case .amber: Color(red: 0.95, green: 0.3, blue: 0.25)
        case .platinum: Color(red: 0.85, green: 0.2, blue: 0.4)
        }
    }
    private var gown: Color {
        switch style {
        case .spades: Color(white: 0.05)
        case .diamonds: Color(red: 0.95, green: 0.4, blue: 0.7)
        case .emerald: Color(red: 0.02, green: 0.42, blue: 0.26)
        case .amber: Color(red: 0.85, green: 0.5, blue: 0.08)
        case .platinum: Color(red: 0.82, green: 0.87, blue: 0.95)
        }
    }
    private var iris: Color {
        switch style {
        case .spades, .amber: Color(red: 0.15, green: 0.5, blue: 0.3)
        case .emerald: Color(red: 0.1, green: 0.65, blue: 0.4)
        case .diamonds, .platinum: Color(red: 0.25, green: 0.45, blue: 0.9)
        }
    }
    private var backdrop: [Color] {
        switch style {
        case .spades: [Color(red: 0.5, green: 0.03, blue: 0.1), Color(red: 0.08, green: 0.01, blue: 0.04)]
        case .diamonds: [Color(red: 0.95, green: 0.55, blue: 0.8), Color(red: 0.45, green: 0.05, blue: 0.3)]
        case .emerald: [Color(red: 0.3, green: 0.75, blue: 0.6), Color(red: 0.0, green: 0.15, blue: 0.1)]
        case .amber: [Color(red: 1, green: 0.75, blue: 0.4), Color(red: 0.4, green: 0.15, blue: 0.0)]
        case .platinum: [Color(red: 0.7, green: 0.78, blue: 0.95), Color(red: 0.12, green: 0.14, blue: 0.3)]
        }
    }
    /// Eye shadow.
    private var shadowTone: Color {
        switch style {
        case .spades: Color(red: 0.35, green: 0.2, blue: 0.4)
        case .diamonds: Color(red: 0.95, green: 0.4, blue: 0.75)
        case .emerald: Color(red: 0.1, green: 0.6, blue: 0.4)
        case .amber: Color(red: 0.85, green: 0.5, blue: 0.2)
        case .platinum: Color(red: 0.6, green: 0.65, blue: 0.9)
        }
    }
    /// The color of her jewels: pink diamonds, white diamonds, topaz or pearls.
    var gem: Color {
        switch style {
        case .spades: .black
        case .diamonds: Color(red: 1, green: 0.3, blue: 0.7)
        case .emerald: Color(red: 0.82, green: 0.95, blue: 1)
        case .amber: Color(red: 1, green: 0.55, blue: 0.05)
        case .platinum: Color(white: 0.97)
        }
    }

    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width / 100, size.height / 140)
            ctx.translateBy(x: (size.width - 100 * k) / 2, y: (size.height - 140 * k) / 2)
            ctx.scaleBy(x: k, y: k)
            draw(&ctx)
        }
    }

    private func draw(_ ctx: inout GraphicsContext) {
        let skin = Self.skin
        // Backdrop with a soft spotlight behind her.
        ctx.fill(Path(CGRect(x: 0, y: 0, width: 100, height: 140)),
                 with: .linearGradient(Gradient(colors: backdrop), startPoint: CGPoint(x: 50, y: 0), endPoint: CGPoint(x: 50, y: 140)))
        ctx.fill(Path(ellipseIn: CGRect(x: 10, y: 14, width: 80, height: 90)),
                 with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.5, blue: 0.6).opacity(0.45), .clear]),
                                       center: CGPoint(x: 50, y: 58), startRadius: 0, endRadius: 45))

        // Long waves falling behind her shoulders.
        var back = Path()
        back.move(to: CGPoint(x: 50, y: 16))
        back.addCurve(to: CGPoint(x: 24, y: 50), control1: CGPoint(x: 32, y: 16), control2: CGPoint(x: 24, y: 32))
        back.addCurve(to: CGPoint(x: 20, y: 86), control1: CGPoint(x: 24, y: 64), control2: CGPoint(x: 16, y: 72))
        back.addCurve(to: CGPoint(x: 18, y: 122), control1: CGPoint(x: 24, y: 100), control2: CGPoint(x: 12, y: 110))
        back.addQuadCurve(to: CGPoint(x: 34, y: 118), control: CGPoint(x: 26, y: 126))
        back.addLine(to: CGPoint(x: 66, y: 118))
        back.addQuadCurve(to: CGPoint(x: 82, y: 122), control: CGPoint(x: 74, y: 126))
        back.addCurve(to: CGPoint(x: 80, y: 86), control1: CGPoint(x: 88, y: 110), control2: CGPoint(x: 76, y: 100))
        back.addCurve(to: CGPoint(x: 76, y: 50), control1: CGPoint(x: 84, y: 72), control2: CGPoint(x: 76, y: 64))
        back.addCurve(to: CGPoint(x: 50, y: 16), control1: CGPoint(x: 76, y: 32), control2: CGPoint(x: 68, y: 16))
        ctx.fill(back, with: .linearGradient(Gradient(colors: [hairMain, hairShade]),
                                             startPoint: CGPoint(x: 50, y: 20), endPoint: CGPoint(x: 50, y: 124)))

        // Bare shoulders and neck.
        var shoulders = Path()
        shoulders.move(to: CGPoint(x: 6, y: 140))
        shoulders.addCurve(to: CGPoint(x: 44, y: 94), control1: CGPoint(x: 6, y: 108), control2: CGPoint(x: 30, y: 100))
        shoulders.addLine(to: CGPoint(x: 44, y: 76))
        shoulders.addLine(to: CGPoint(x: 56, y: 76))
        shoulders.addLine(to: CGPoint(x: 56, y: 94))
        shoulders.addCurve(to: CGPoint(x: 94, y: 140), control1: CGPoint(x: 70, y: 100), control2: CGPoint(x: 94, y: 108))
        shoulders.closeSubpath()
        ctx.fill(shoulders, with: .color(skin))
        ctx.fill(Path(ellipseIn: CGRect(x: 43, y: 80, width: 14, height: 8)), with: .color(.black.opacity(0.08)))

        // Strapless gown with a sweetheart neckline.
        var dress = Path()
        dress.move(to: CGPoint(x: 10, y: 140))
        dress.addLine(to: CGPoint(x: 12, y: 124))
        dress.addQuadCurve(to: CGPoint(x: 32, y: 117), control: CGPoint(x: 20, y: 113))
        dress.addQuadCurve(to: CGPoint(x: 50, y: 127), control: CGPoint(x: 44, y: 116))
        dress.addQuadCurve(to: CGPoint(x: 68, y: 117), control: CGPoint(x: 56, y: 116))
        dress.addQuadCurve(to: CGPoint(x: 88, y: 124), control: CGPoint(x: 80, y: 113))
        dress.addLine(to: CGPoint(x: 90, y: 140))
        dress.closeSubpath()
        ctx.fill(dress, with: .color(gown))
        var edge = Path()
        edge.move(to: CGPoint(x: 12, y: 124))
        edge.addQuadCurve(to: CGPoint(x: 32, y: 117), control: CGPoint(x: 20, y: 113))
        edge.addQuadCurve(to: CGPoint(x: 50, y: 127), control: CGPoint(x: 44, y: 116))
        edge.addQuadCurve(to: CGPoint(x: 68, y: 117), control: CGPoint(x: 56, y: 116))
        edge.addQuadCurve(to: CGPoint(x: 88, y: 124), control: CGPoint(x: 80, y: 113))
        ctx.stroke(edge, with: .color(style == .spades ? lips : .white.opacity(0.8)), lineWidth: 1.2)
        if style != .spades {
            for i in 0..<14 {   // sequins
                let x = 16.0 + Double((i * 37) % 70), y = 126.0 + Double((i * 11) % 12)
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.4, height: 1.4)), with: .color(.white.opacity(0.85)))
            }
        }
        // A pendant on a gold chain: a spade, or a little pink diamond.
        var chain = Path()
        chain.move(to: CGPoint(x: 44, y: 92))
        chain.addQuadCurve(to: CGPoint(x: 56, y: 92), control: CGPoint(x: 50, y: 106))
        ctx.stroke(chain, with: .color(gold), lineWidth: 0.6)
        ctx.draw(Text(style == .spades ? "♠" : "♦").font(.system(size: 6)).foregroundStyle(gem),
                 at: CGPoint(x: 50, y: 101))

        // Head and face.
        ctx.fill(Path(ellipseIn: CGRect(x: 31, y: 20, width: 38, height: 46)), with: .color(skin))
        var face = Path()
        face.move(to: CGPoint(x: 50, y: 36))
        face.addCurve(to: CGPoint(x: 34, y: 58), control1: CGPoint(x: 39, y: 36), control2: CGPoint(x: 34, y: 45))
        face.addCurve(to: CGPoint(x: 50, y: 84), control1: CGPoint(x: 34, y: 72), control2: CGPoint(x: 42, y: 84))
        face.addCurve(to: CGPoint(x: 66, y: 58), control1: CGPoint(x: 58, y: 84), control2: CGPoint(x: 66, y: 72))
        face.addCurve(to: CGPoint(x: 50, y: 36), control1: CGPoint(x: 66, y: 45), control2: CGPoint(x: 61, y: 36))
        ctx.fill(face, with: .color(skin))
        for x in [39.0, 61.0] {   // blush
            ctx.fill(Path(ellipseIn: CGRect(x: x - 5, y: 63, width: 10, height: 6)),
                     with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.4, blue: 0.5).opacity(0.5), .clear]),
                                           center: CGPoint(x: x, y: 66), startRadius: 0, endRadius: 5))
        }

        // Hair on top: a side part with a sweeping wave, and long locks framing her face.
        var crown = Path()
        crown.move(to: CGPoint(x: 30, y: 62))
        crown.addCurve(to: CGPoint(x: 50, y: 17), control1: CGPoint(x: 26, y: 36), control2: CGPoint(x: 34, y: 17))
        crown.addCurve(to: CGPoint(x: 70, y: 62), control1: CGPoint(x: 66, y: 17), control2: CGPoint(x: 74, y: 36))
        crown.addCurve(to: CGPoint(x: 64, y: 44), control1: CGPoint(x: 68, y: 52), control2: CGPoint(x: 66, y: 46))
        crown.addCurve(to: CGPoint(x: 42, y: 41), control1: CGPoint(x: 58, y: 38), control2: CGPoint(x: 50, y: 37))
        crown.addCurve(to: CGPoint(x: 36, y: 48), control1: CGPoint(x: 38, y: 43), control2: CGPoint(x: 37, y: 45))
        crown.addCurve(to: CGPoint(x: 30, y: 62), control1: CGPoint(x: 34, y: 52), control2: CGPoint(x: 32, y: 56))
        ctx.fill(crown, with: .linearGradient(Gradient(colors: [hairShine, hairMain, hairShade]),
                                              startPoint: CGPoint(x: 40, y: 18), endPoint: CGPoint(x: 60, y: 60)))
        for (x, dir) in [(31.0, -1.0), (69.0, 1.0)] {
            var lock = Path()
            lock.move(to: CGPoint(x: x + 1 * dir, y: 46))
            lock.addCurve(to: CGPoint(x: x - 1 * dir, y: 76), control1: CGPoint(x: x + 4 * dir, y: 58), control2: CGPoint(x: x - 4 * dir, y: 66))
            lock.addCurve(to: CGPoint(x: x + 2 * dir, y: 104), control1: CGPoint(x: x + 3 * dir, y: 86), control2: CGPoint(x: x - 3 * dir, y: 96))
            lock.addQuadCurve(to: CGPoint(x: x + 9 * dir, y: 98), control: CGPoint(x: x + 8 * dir, y: 106))
            lock.addCurve(to: CGPoint(x: x + 5 * dir, y: 72), control1: CGPoint(x: x + 5 * dir, y: 90), control2: CGPoint(x: x + 9 * dir, y: 80))
            lock.addCurve(to: CGPoint(x: x + 1 * dir, y: 46), control1: CGPoint(x: x + 2 * dir, y: 62), control2: CGPoint(x: x + 5 * dir, y: 54))
            ctx.fill(lock, with: .color(hairMain))
            for y in stride(from: 58.0, through: 96, by: 12) {
                var wave = Path()
                wave.move(to: CGPoint(x: x + 1 * dir, y: y))
                wave.addQuadCurve(to: CGPoint(x: x + 6 * dir, y: y + 4), control: CGPoint(x: x + 5 * dir, y: y - 2))
                ctx.stroke(wave, with: .color(hairShine.opacity(0.5)), lineWidth: 0.6)
            }
        }
        for k in 0..<3 {
            var strand = Path()
            strand.move(to: CGPoint(x: 40 + Double(k) * 5, y: 21 + Double(k)))
            strand.addQuadCurve(to: CGPoint(x: 62 - Double(k) * 2, y: 42), control: CGPoint(x: 64 - Double(k) * 3, y: 24))
            ctx.stroke(strand, with: .color(hairShine.opacity(0.6)), lineWidth: 0.5)
        }
        var gleam = ctx
        gleam.addFilter(.blur(radius: 1.2))
        gleam.fill(Path(ellipseIn: CGRect(x: 38, y: 22, width: 12, height: 5)), with: .color(hairShine.opacity(0.8)))
        if style != .spades {
            // A little diamond tiara in her hair.
            var tiara = Path()
            tiara.move(to: CGPoint(x: 38, y: 26))
            for (i, x) in [41.0, 45.5, 50, 54.5, 59].enumerated() {
                tiara.addLine(to: CGPoint(x: x, y: i == 2 ? 12 : 18))
                tiara.addLine(to: CGPoint(x: x + 2.2, y: 24))
            }
            tiara.addLine(to: CGPoint(x: 62, y: 26))
            tiara.closeSubpath()
            ctx.fill(tiara, with: .color(Color(white: 0.92)))
            ctx.draw(Text("♦").font(.system(size: 5)).foregroundStyle(style == .emerald ? Color(red: 0.4, green: 0.8, blue: 1) : gem), at: CGPoint(x: 50, y: 17))
        }

        // Eyes: smoky shadow, winged lashes. The left one winks.
        for (x, left) in [(42.0, true), (58.0, false)] {
            let laughing = laugh > 0
            let closed = laughing ? 1 : left ? wink : 0
            let dir = left ? -1.0 : 1.0
            ctx.fill(Path(ellipseIn: CGRect(x: x - 5.5, y: 52, width: 11, height: 6)),
                     with: .color(shadowTone.opacity(0.55)))
            let h = 3.2 * (1 - closed)
            var lid = Path()
            lid.move(to: CGPoint(x: x - 4.6, y: 57))
            lid.addQuadCurve(to: CGPoint(x: x + 4.6, y: 57), control: CGPoint(x: x, y: 57 - 2 * h))
            if h > 0.15 {
                var eye = lid
                eye.addQuadCurve(to: CGPoint(x: x - 4.6, y: 57), control: CGPoint(x: x, y: 57 + h * 0.8))
                ctx.fill(eye, with: .color(.white))
                var ir = ctx
                ir.clip(to: eye)
                ir.fill(Path(ellipseIn: CGRect(x: x - 2.4, y: 54.3, width: 4.8, height: 4.8)), with: .color(iris))
                ir.fill(Path(ellipseIn: CGRect(x: x - 1.1, y: 55.6, width: 2.2, height: 2.2)), with: .color(.black))
                ir.fill(Path(ellipseIn: CGRect(x: x - 0.1, y: 55, width: 1, height: 1)), with: .color(.white))
                ctx.stroke(lid, with: .color(.black), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                for j in 0..<4 {
                    let u = 0.35 + Double(j) * 0.2
                    let lx = x + 4.6 * dir * (2 * u - 1)
                    let ly = 57 - 2 * h * 2 * u * (1 - u)
                    var lash = Path()
                    lash.move(to: CGPoint(x: lx, y: ly))
                    lash.addLine(to: CGPoint(x: lx + dir * 0.8 * u, y: ly - 1.4 - 0.6 * u))
                    ctx.stroke(lash, with: .color(.black), style: StrokeStyle(lineWidth: 0.55, lineCap: .round))
                }
            } else if laughing {
                var shut = Path()
                shut.move(to: CGPoint(x: x - 4, y: 57.5))
                shut.addQuadCurve(to: CGPoint(x: x + 4, y: 57.5), control: CGPoint(x: x, y: 53.5))
                ctx.stroke(shut, with: .color(.black), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            } else {
                var shut = Path()
                shut.move(to: CGPoint(x: x - 4, y: 56.5))
                shut.addQuadCurve(to: CGPoint(x: x + 4, y: 56.5), control: CGPoint(x: x, y: 59))
                ctx.stroke(shut, with: .color(.black), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                for j in 0..<4 {
                    let lx = x - 3 + Double(j) * 2
                    var lash = Path()
                    lash.move(to: CGPoint(x: lx, y: 57.6))
                    lash.addLine(to: CGPoint(x: lx - 0.4, y: 59.4))
                    ctx.stroke(lash, with: .color(.black), lineWidth: 0.5)
                }
            }
            var wing = Path()
            let outer = x + 4.6 * dir
            wing.move(to: CGPoint(x: outer, y: 57 - (h > 0.15 ? 0 : -0.5)))
            wing.addLine(to: CGPoint(x: outer + 2 * dir, y: 54.6))
            ctx.stroke(wing, with: .color(.black), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
            var b = Path()
            let by = laughing ? 48 : 49.5 + 1.2 * closed
            b.move(to: CGPoint(x: x - 4.5 * dir, y: by + 1.5))
            b.addQuadCurve(to: CGPoint(x: x + 5 * dir, y: by + 1), control: CGPoint(x: x + 1.5 * dir, y: by - 2))
            ctx.stroke(b, with: .color(brow), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
        }

        if smile > 0 && laugh == 0 {
            // Smiling eyes: her cheeks lift into little arcs under each eye, with rosier blush.
            for x in [42.0, 58.0] {
                var arc = Path()
                arc.move(to: CGPoint(x: x - 4, y: 59.6))
                arc.addQuadCurve(to: CGPoint(x: x + 4, y: 59.6), control: CGPoint(x: x, y: 57.4))
                ctx.stroke(arc, with: .color(Color(red: 0.8, green: 0.5, blue: 0.45).opacity(0.8 * smile)), style: StrokeStyle(lineWidth: 0.6, lineCap: .round))
            }
            for x in [38.5, 61.5] {
                ctx.fill(Path(ellipseIn: CGRect(x: x - 5.5, y: 60.5, width: 11, height: 6.5)),
                         with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.35, blue: 0.55).opacity(0.45 * smile), .clear]),
                                               center: CGPoint(x: x, y: 63.5), startRadius: 0, endRadius: 5.5))
            }
        }

        // Nose.
        var nose = Path()
        nose.move(to: CGPoint(x: 50.5, y: 60))
        nose.addQuadCurve(to: CGPoint(x: 49, y: 67.5), control: CGPoint(x: 51.5, y: 65))
        nose.addQuadCurve(to: CGPoint(x: 52, y: 67.5), control: CGPoint(x: 50.5, y: 68.5))
        ctx.stroke(nose, with: .color(Color(red: 0.75, green: 0.5, blue: 0.42)), lineWidth: 0.6)

        if laugh > 0 {
            // A big open-mouthed laugh: lips, white teeth, pink tongue.
            let mw = 7.5, mh = 2 + 6 * laugh, my = 72.0
            var mouth = Path()
            mouth.move(to: CGPoint(x: 50 - mw, y: my))
            mouth.addQuadCurve(to: CGPoint(x: 50 + mw, y: my), control: CGPoint(x: 50, y: my - 2))
            mouth.addCurve(to: CGPoint(x: 50 - mw, y: my), control1: CGPoint(x: 50 + mw * 0.7, y: my + mh * 1.3), control2: CGPoint(x: 50 - mw * 0.7, y: my + mh * 1.3))
            ctx.fill(mouth, with: .color(lips))
            let inner = mouth.applying(CGAffineTransform(translationX: -50, y: -my)
                .concatenating(CGAffineTransform(scaleX: 0.8, y: 0.72))
                .concatenating(CGAffineTransform(translationX: 50, y: my + 0.9)))
            ctx.fill(inner, with: .color(Color(red: 0.35, green: 0, blue: 0.06)))
            var inside = ctx
            inside.clip(to: inner)
            inside.fill(Path(CGRect(x: 40, y: my, width: 20, height: 2.4)), with: .color(.white))
            inside.fill(Path(ellipseIn: CGRect(x: 45, y: my + mh * 0.7, width: 10, height: 6)), with: .color(Color(red: 0.95, green: 0.45, blue: 0.5)))
            for x in [50 - mw - 0.6, 50 + mw + 0.6] {
                var line = Path()
                line.move(to: CGPoint(x: x, y: my - 2.5))
                line.addQuadCurve(to: CGPoint(x: x, y: my + 2.5), control: CGPoint(x: x + (x < 50 ? -1.2 : 1.2), y: my))
                ctx.stroke(line, with: .color(Color(red: 0.8, green: 0.55, blue: 0.48)), lineWidth: 0.5)
            }
        } else if smile > 0 {
            // An ordinary closed-lip smile: her lips stay together, with the corners turned up.
            let mw = 6.2 + 2.2 * smile, ly = 73.5, cy = ly - 2.6 * smile
            let mid = ly + 0.9 * smile   // the parting dips in the middle, so the line between her lips curves up
            var upper = Path()
            upper.move(to: CGPoint(x: 50 - mw, y: cy))
            upper.addQuadCurve(to: CGPoint(x: 50 - mw * 0.3, y: ly - 2.2), control: CGPoint(x: 50 - mw * 0.7, y: ly - 1.6))
            upper.addQuadCurve(to: CGPoint(x: 50, y: ly - 1.5), control: CGPoint(x: 50 - mw * 0.12, y: ly - 2.4))
            upper.addQuadCurve(to: CGPoint(x: 50 + mw * 0.3, y: ly - 2.2), control: CGPoint(x: 50 + mw * 0.12, y: ly - 2.4))
            upper.addQuadCurve(to: CGPoint(x: 50 + mw, y: cy), control: CGPoint(x: 50 + mw * 0.7, y: ly - 1.6))
            upper.addQuadCurve(to: CGPoint(x: 50 - mw, y: cy), control: CGPoint(x: 50, y: 2 * mid - cy))
            var lower = Path()
            lower.move(to: CGPoint(x: 50 - mw, y: cy))
            lower.addQuadCurve(to: CGPoint(x: 50 + mw, y: cy), control: CGPoint(x: 50, y: 2 * mid - cy))
            lower.addQuadCurve(to: CGPoint(x: 50 - mw, y: cy), control: CGPoint(x: 50, y: 2 * (mid + 2.6) - cy))
            ctx.fill(upper, with: .color(lips))
            ctx.fill(lower, with: .color(lips))
            var parting = Path()
            parting.move(to: CGPoint(x: 50 - mw, y: cy))
            parting.addQuadCurve(to: CGPoint(x: 50 + mw, y: cy), control: CGPoint(x: 50, y: 2 * mid - cy))
            ctx.stroke(parting, with: .color(Color(red: 0.45, green: 0, blue: 0.12)), style: StrokeStyle(lineWidth: 0.55, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: 50 - mw * 0.25, y: mid + 0.9, width: mw * 0.4, height: 0.8)), with: .color(.white.opacity(0.5)))
            for x in [50 - mw - 1, 50 + mw + 1] {   // dimples at the corners of her smile
                var line = Path()
                line.move(to: CGPoint(x: x + (x < 50 ? 0.6 : -0.6), y: cy - 2))
                line.addQuadCurve(to: CGPoint(x: x, y: cy + 2), control: CGPoint(x: x + (x < 50 ? -1 : 1), y: cy))
                ctx.stroke(line, with: .color(Color(red: 0.82, green: 0.58, blue: 0.5)), lineWidth: 0.5)
            }
        } else {
            // Full lips — puckered for the kiss.
            let lw = 6.2 * (1 - 0.45 * pucker), lh = 2.4 * (1 + 0.45 * pucker), ly = 73.5
            var upper = Path()
            upper.move(to: CGPoint(x: 50 - lw, y: ly))
            upper.addQuadCurve(to: CGPoint(x: 50 - lw * 0.35, y: ly - lh), control: CGPoint(x: 50 - lw * 0.75, y: ly - lh * 0.8))
            upper.addQuadCurve(to: CGPoint(x: 50, y: ly - lh * 0.6), control: CGPoint(x: 50 - lw * 0.15, y: ly - lh))
            upper.addQuadCurve(to: CGPoint(x: 50 + lw * 0.35, y: ly - lh), control: CGPoint(x: 50 + lw * 0.15, y: ly - lh))
            upper.addQuadCurve(to: CGPoint(x: 50 + lw, y: ly), control: CGPoint(x: 50 + lw * 0.75, y: ly - lh * 0.8))
            upper.addQuadCurve(to: CGPoint(x: 50 - lw, y: ly), control: CGPoint(x: 50, y: ly + 0.6))
            var lower = Path()
            lower.move(to: CGPoint(x: 50 - lw, y: ly))
            lower.addQuadCurve(to: CGPoint(x: 50 + lw, y: ly), control: CGPoint(x: 50, y: ly + 0.6))
            lower.addCurve(to: CGPoint(x: 50 - lw, y: ly), control1: CGPoint(x: 50 + lw * 0.6, y: ly + lh * 1.7), control2: CGPoint(x: 50 - lw * 0.6, y: ly + lh * 1.7))
            ctx.fill(upper, with: .color(lips))
            ctx.fill(lower, with: .color(lips))
            var parting = Path()
            parting.move(to: CGPoint(x: 50 - lw, y: ly))
            parting.addQuadCurve(to: CGPoint(x: 50 + lw, y: ly), control: CGPoint(x: 50, y: ly + 0.6))
            ctx.stroke(parting, with: .color(Color(red: 0.45, green: 0, blue: 0.06)), lineWidth: 0.5)
            ctx.fill(Path(ellipseIn: CGRect(x: 50 - lw * 0.3, y: ly + lh * 0.45, width: lw * 0.45, height: 0.9)), with: .color(.white.opacity(0.55)))
        }
        // Beauty mark.
        ctx.fill(Path(ellipseIn: CGRect(x: 58.2, y: 68.6, width: 1.2, height: 1.2)), with: .color(Color(red: 0.25, green: 0.12, blue: 0.1)))

        // Earrings peeking out from her hair: pearls, or pink diamonds.
        for x in [35.0, 65.0] {
            let y = 63.0
            ctx.fill(Path(ellipseIn: CGRect(x: x - 0.8, y: y, width: 1.6, height: 1.6)), with: .color(gold))
            if style == .spades || style == .platinum {
                ctx.fill(Path(ellipseIn: CGRect(x: x - 1.4, y: y + 2, width: 2.8, height: 3.4)), with: .color(Color(white: 0.96)))
            } else {
                ctx.draw(Text("♦").font(.system(size: 4.5)).foregroundStyle(gem), at: CGPoint(x: x, y: y + 4))
            }
        }

        // Her hand: up to her lips, then flicked out toward you.
        if hand > 0 {
            let lift = min(1, hand)
            let x = 50 + 22 * flick, y = 140 + (86 - 140) * lift + 6 * flick
            var h = ctx
            h.translateBy(x: x, y: y)
            h.rotate(by: .degrees(-10 - 25 * flick))
            h.scaleBy(x: 1 + 0.25 * flick, y: 1 + 0.25 * flick)
            var palm = Path(roundedRect: CGRect(x: -6, y: -4, width: 12, height: 14), cornerRadius: 5)
            palm.addPath(Path(roundedRect: CGRect(x: -9.5, y: -1, width: 4, height: 9), cornerRadius: 2)
                .applying(CGAffineTransform(rotationAngle: -0.5)))
            let spread = flick * 1.2
            for j in 0..<4 {
                let fx = -5.0 + Double(j) * 3.2 + (Double(j) - 1.5) * spread
                let len = [8.5, 10, 9.5, 7.5][j]
                palm.addPath(Path(roundedRect: CGRect(x: fx - 0.2, y: -4 - len, width: 2.8, height: len + 2), cornerRadius: 1.4))
            }
            h.fill(palm, with: .color(skin))
            h.stroke(palm, with: .color(Color(red: 0.8, green: 0.6, blue: 0.5)), lineWidth: 0.4)
            for j in 0..<4 {
                let fx = -5.0 + Double(j) * 3.2 + (Double(j) - 1.5) * spread
                let len = [8.5, 10, 9.5, 7.5][j]
                h.fill(Path(roundedRect: CGRect(x: fx + 0.2, y: -4 - len + 0.2, width: 2, height: 2.6), cornerRadius: 1), with: .color(lips))
            }
        }
    }
}

/// A big, faceted diamond that glows: pink, or a brilliant white for the tournament winner.
struct PinkDiamond: View {
    var glow = 1.0
    var white = false

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let top = h * 0.12, girdle = h * 0.36, tip = h * 0.95
            let l = w * 0.06, r = w * 0.94, tl = w * 0.28, tr = w * 0.72
            let pink = white ? Color(red: 0.78, green: 0.92, blue: 1) : Color(red: 1, green: 0.35, blue: 0.72)
            let deep = white ? Color(red: 0.35, green: 0.6, blue: 0.9) : Color(red: 0.78, green: 0.05, blue: 0.45)
            let light = white ? Color.white : Color(red: 1, green: 0.8, blue: 0.93)
            // Crown facets.
            var crown = Path()
            crown.move(to: CGPoint(x: tl, y: top)); crown.addLine(to: CGPoint(x: tr, y: top))
            crown.addLine(to: CGPoint(x: r, y: girdle)); crown.addLine(to: CGPoint(x: l, y: girdle)); crown.closeSubpath()
            ctx.fill(crown, with: .linearGradient(Gradient(colors: [light, pink]), startPoint: CGPoint(x: w / 2, y: top), endPoint: CGPoint(x: w / 2, y: girdle)))
            // Pavilion.
            var pav = Path()
            pav.move(to: CGPoint(x: l, y: girdle)); pav.addLine(to: CGPoint(x: r, y: girdle)); pav.addLine(to: CGPoint(x: w / 2, y: tip)); pav.closeSubpath()
            ctx.fill(pav, with: .linearGradient(Gradient(colors: [pink, deep]), startPoint: CGPoint(x: l, y: girdle), endPoint: CGPoint(x: r, y: tip)))
            // Facet lines.
            var lines = Path()
            for x in [tl, w / 2, tr] {
                lines.move(to: CGPoint(x: x, y: top)); lines.addLine(to: CGPoint(x: x == w / 2 ? w / 2 : (x < w / 2 ? w * 0.18 : w * 0.82), y: girdle))
            }
            lines.move(to: CGPoint(x: tl, y: top)); lines.addLine(to: CGPoint(x: w * 0.38, y: girdle))
            lines.move(to: CGPoint(x: tr, y: top)); lines.addLine(to: CGPoint(x: w * 0.62, y: girdle))
            for x in [w * 0.18, w * 0.38, w * 0.62, w * 0.82] {
                lines.move(to: CGPoint(x: x, y: girdle)); lines.addLine(to: CGPoint(x: w / 2, y: tip))
            }
            ctx.stroke(lines, with: .color(.white.opacity(0.55)), lineWidth: max(0.8, w * 0.008))
            ctx.stroke(crown, with: .color(.white.opacity(0.8)), lineWidth: max(1, w * 0.01))
            ctx.stroke(pav, with: .color(.white.opacity(0.6)), lineWidth: max(1, w * 0.01))
            // A glint.
            var glint = ctx
            glint.addFilter(.blur(radius: w * 0.02))
            glint.fill(Path(ellipseIn: CGRect(x: w * 0.32, y: top + h * 0.04, width: w * 0.16, height: h * 0.08)), with: .color(.white.opacity(0.9)))
        }
        .shadow(color: (white ? Color(red: 0.5, green: 0.8, blue: 1) : Color(red: 1, green: 0.3, blue: 0.75)).opacity(0.9 * glow), radius: 30 * glow)
        .shadow(color: (white ? Color.white : Color(red: 1, green: 0.6, blue: 0.9)).opacity(0.7 * glow), radius: 12 * glow)
    }
}

/// A glossy stack of casino chips in the hostess's colors.
struct ChipTower: View {
    var tint: Color
    var stacks = 3

    var body: some View {
        Canvas { ctx, size in
            let w = size.width / Double(stacks) * 0.86
            let h = w * 0.3
            for s in 0..<stacks {
                let x = Double(s) * size.width / Double(stacks) + (size.width / Double(stacks) - w) / 2
                let count = [7, 10, 6][s % 3]
                for k in 0..<count {
                    let y = size.height - h - Double(k) * h * 0.55
                    let rect = CGRect(x: x, y: y, width: w, height: h)
                    let color = k % 2 == 0 ? tint : Color(red: 0.75, green: 0.08, blue: 0.12)
                    ctx.fill(Path(ellipseIn: rect.offsetBy(dx: 0, dy: h * 0.22)), with: .color(color.opacity(0.6)))
                    ctx.fill(Path(ellipseIn: rect), with: .color(color))
                    ctx.stroke(Path(ellipseIn: rect.insetBy(dx: w * 0.16, dy: h * 0.16)), with: .color(.white.opacity(0.85)),
                               style: StrokeStyle(lineWidth: max(1, w * 0.03), dash: [w * 0.08, w * 0.06]))
                }
            }
        }
        .shadow(color: tint.opacity(0.8), radius: 14)
    }
}

// MARK: - Tournament prizes

/// Who delivers each tournament prize: emerald hair with a diamond for 1st,
/// pink for 2nd, amber for 3rd, white for the consolation prize.
enum Hostess {
    static func style(_ place: Int) -> QueenPortrait.Style {
        switch place { case 1: .emerald; case 2: .diamonds; case 3: .amber; default: .platinum }
    }

    static func tint(_ place: Int) -> Color {
        switch place {
        case 1: Color(red: 0.2, green: 0.85, blue: 0.55)
        case 2: Color(red: 1, green: 0.45, blue: 0.78)
        case 3: Color(red: 1, green: 0.66, blue: 0.15)
        default: Color(white: 0.92)
        }
    }

    static func title(_ place: Int) -> String {
        switch place { case 1: "1ST PLACE"; case 2: "2ND PLACE"; case 3: "3RD PLACE"; default: "CONSOLATION PRIZE" }
    }

    static func prize(_ place: Int) -> Int { PokerTable.prizes[min(max(place, 1), PokerTable.prizes.count) - 1] }
}

/// When your tournament ends, the lady for your place rises up, winks, blows you a kiss
/// and presents your prize: a glowing diamond with the chips for the winner, a tower of chips otherwise.
struct PrizeScene: View {
    let place: Int
    let onCollect: () -> Void

    static let blowAt = 2.0
    static let showAt = 3.2

    @State private var start = Date()

    var body: some View {
        GeometryReader { g in
            TimelineView(.animation) { tl in
                scene(t: tl.date.timeIntervalSince(start), size: g.size)
            }
        }
        .ignoresSafeArea()
        .task {
            let s = Sound.shared
            try? await Task.sleep(for: .seconds(Self.blowAt))
            s.play(.kiss)
            try? await Task.sleep(for: .seconds(Self.showAt - Self.blowAt))
            s.play(.sparkle)
            try? await Task.sleep(for: .seconds(0.8))
            s.play(place == 1 ? .fanfare : .chips)
            s.speak(place == 1 ? "Congratulations, champion! \(Hostess.prize(place)) chips." : "\(Hostess.prize(place)) chips for you, darling.")
        }
    }

    @ViewBuilder private func scene(t: Double, size: CGSize) -> some View {
        let tint = Hostess.tint(place)
        let rise = ease(t / 0.8)
        let wink = t < 1.0 ? 0 : t < 1.25 ? (t - 1.0) / 0.25 : t < 1.6 ? 1 : max(0, 1 - (t - 1.6) / 0.2)
        let pucker = clamp((t - 1.5) / 0.3) * (1 - clamp((t - 2.6) / 0.3))
        let hand = ease((t - 1.5) / 0.4) * (1 - ease((t - 2.5) / 0.5))
        let flick = ease((t - Self.blowAt) / 0.35)
        let smile = ease((t - 2.8) / 0.4)
        let fly = clamp((t - Self.blowAt) / 1.4)
        let show = ease((t - Self.showAt) / 0.9)
        let pulse = 0.75 + 0.25 * sin(t * 5)
        let cardW = min(size.width * 0.62, size.height * 0.5 * 0.7, 320)
        ZStack {
            Color.black.opacity(0.75 * rise)
            QueenPortrait(style: Hostess.style(place), wink: wink, pucker: pucker, hand: hand, flick: flick, smile: smile)
                .frame(width: cardW, height: cardW / 0.7)
                .clipShape(RoundedRectangle(cornerRadius: cardW * 0.06))
                .overlay(RoundedRectangle(cornerRadius: cardW * 0.06).stroke(tint, lineWidth: 4))
                .shadow(color: tint.opacity(0.7), radius: 30)
                .scaleEffect(0.18 + 0.82 * rise)
                .rotation3DEffect(.degrees(-180 * (1 - rise)), axis: (x: 0, y: 1, z: 0))
                .offset(y: size.height * 0.25 * (1 - rise) - size.height * 0.12 * show)
            if fly > 0 && fly < 1 {
                Text("💋").font(.system(size: 40))
                    .scaleEffect(0.3 + 4 * fly * fly)
                    .offset(x: cardW * 0.2 * (1 - fly), y: -size.height * 0.05 * (1 - fly))
                    .opacity(fly < 0.7 ? 1 : (1 - fly) / 0.3)
            }
            if show > 0 {
                ZStack {
                    ForEach(0..<12, id: \.self) { i in
                        Capsule()
                            .fill(LinearGradient(colors: [tint.opacity(0.8), .clear], startPoint: .bottom, endPoint: .top))
                            .frame(width: 10, height: cardW * 0.75)
                            .offset(y: -cardW * 0.37)
                            .rotationEffect(.degrees(Double(i) * 30 + t * 20))
                    }
                }
                .opacity(show * pulse)
                .offset(y: size.height * 0.2)
                Group {
                    if place == 1 {
                        HStack(alignment: .bottom, spacing: -cardW * 0.08) {
                            PinkDiamond(glow: pulse, white: true)
                                .frame(width: cardW * 0.6, height: cardW * 0.48)
                            ChipTower(tint: tint, stacks: 2)
                                .frame(width: cardW * 0.4, height: cardW * 0.4)
                        }
                    } else {
                        ChipTower(tint: tint)
                            .frame(width: cardW * 0.7, height: cardW * 0.5)
                    }
                }
                .scaleEffect(0.2 + 0.8 * show)
                .rotation3DEffect(.degrees(360 * (1 - show)), axis: (x: 0, y: 1, z: 0))
                .offset(y: size.height * 0.2)
                ForEach(0..<14, id: \.self) { i in
                    let a = Double(i) / 14 * 2 * .pi + t * 0.8
                    let r = cardW * (0.55 + 0.1 * sin(t * 3 + Double(i)))
                    Image(systemName: "sparkle")
                        .foregroundStyle(.white)
                        .font(.system(size: 14 + 8 * abs(sin(t * 4 + Double(i)))))
                        .offset(x: cos(a) * r, y: sin(a) * r * 0.5 + size.height * 0.2)
                        .opacity(show)
                }
                let words = clamp((t - Self.showAt - 0.8) / 0.3)
                VStack(spacing: 10) {
                    Text(Hostess.title(place))
                        .font(.system(size: 22, weight: .heavy, design: .serif))
                        .foregroundStyle(tint)
                    Text("\(Hostess.prize(place).formatted()) CHIPS!")
                        .font(.system(size: 40, weight: .black, design: .rounded))
                        .foregroundStyle(LinearGradient(colors: [.white, tint], startPoint: .top, endPoint: .bottom))
                        .shadow(color: tint, radius: 10)
                    Button {
                        onCollect()
                    } label: {
                        Label("Put It in My Safe", systemImage: "lock.fill")
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(place == 4 ? .gray : tint)
                    .foregroundStyle(place == 4 || place == 3 ? .black : .white)
                    .disabled(words < 1)
                }
                .scaleEffect(0.5 + 0.5 * ease((t - Self.showAt - 0.8) / 0.4))
                .opacity(words)
                .offset(y: size.height * 0.4 - 10)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private func ease(_ x: Double) -> Double { let c = clamp(x); return c * c * (3 - 2 * c) }
}
