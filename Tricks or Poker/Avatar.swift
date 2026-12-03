import SwiftUI

/// A player's look: drawn, not an image, so every part can be mixed and matched.
struct Avatar: Codable, Hashable {
    enum Hair: Int, Codable, CaseIterable { case short, buzz, long, curly, bun, ponytail, afro, mohawk, bald, bob }
    enum FacialHair: Int, Codable, CaseIterable { case none, mustache, beard, goatee, stubble }
    enum Hat: Int, Codable, CaseIterable { case none, visor, cap, cowboy, fedora, tiara }

    var skin = 1
    var hairColor = 0
    var hair = Hair.short
    var facialHair = FacialHair.none
    var hat = Hat.none
    var glasses = false
    var lipstick = false
    var earrings = false
    var shirt = 0
    var background = 0

    static let skins: [Color] = [
        Color(red: 1.0, green: 0.87, blue: 0.77), Color(red: 0.96, green: 0.8, blue: 0.66),
        Color(red: 0.87, green: 0.68, blue: 0.5), Color(red: 0.72, green: 0.52, blue: 0.36),
        Color(red: 0.55, green: 0.38, blue: 0.25), Color(red: 0.38, green: 0.25, blue: 0.17)]
    static let hairColors: [(String, Color)] = [
        ("Black", Color(red: 0.08, green: 0.07, blue: 0.09)), ("Brown", Color(red: 0.38, green: 0.22, blue: 0.1)),
        ("Auburn", Color(red: 0.6, green: 0.22, blue: 0.08)), ("Blond", Color(red: 0.96, green: 0.82, blue: 0.45)),
        ("Red", Color(red: 0.85, green: 0.3, blue: 0.08)), ("Gray", Color(red: 0.68, green: 0.68, blue: 0.7)),
        ("White", Color(white: 0.95)), ("Pink", Color(red: 1, green: 0.45, blue: 0.72)),
        ("Blue", Color(red: 0.25, green: 0.5, blue: 1)), ("Purple", Color(red: 0.55, green: 0.3, blue: 0.85)),
        ("Green", Color(red: 0.2, green: 0.72, blue: 0.4))]
    static let shirts: [Color] = [
        Color(red: 0.12, green: 0.12, blue: 0.14), Color(red: 0.8, green: 0.1, blue: 0.15), Color(red: 0.15, green: 0.35, blue: 0.8),
        Color(red: 0.1, green: 0.55, blue: 0.3), Color(red: 0.95, green: 0.95, blue: 0.95), Color(red: 0.55, green: 0.25, blue: 0.75),
        Color(red: 0.95, green: 0.55, blue: 0.1), Color(red: 1, green: 0.45, blue: 0.7), Color(red: 0.85, green: 0.68, blue: 0.2)]
    static let backgrounds: [Color] = [
        Color(red: 0.2, green: 0.5, blue: 0.35), Color(red: 0.25, green: 0.35, blue: 0.7), Color(red: 0.6, green: 0.2, blue: 0.3),
        Color(red: 0.45, green: 0.3, blue: 0.6), Color(red: 0.7, green: 0.5, blue: 0.15), Color(red: 0.2, green: 0.2, blue: 0.25)]

    var skinColor: Color { Self.skins[skin % Self.skins.count] }
    var hairTint: Color { Self.hairColors[hairColor % Self.hairColors.count].1 }
    var shirtColor: Color { Self.shirts[shirt % Self.shirts.count] }
    var backgroundColor: Color { Self.backgrounds[background % Self.backgrounds.count] }

    /// A random look for a new face at the table.
    static func random() -> Avatar {
        var a = Avatar()
        a.skin = Int.random(in: 0..<skins.count)
        a.hairColor = Int.random(in: 0..<7)
        a.hair = Hair.allCases.randomElement()!
        let feminine = [.long, .bun, .ponytail, .bob, .curly].contains(a.hair)
        a.facialHair = feminine ? .none : FacialHair.allCases.randomElement()!
        a.lipstick = feminine && Bool.random()
        a.earrings = feminine && Bool.random()
        a.glasses = Int.random(in: 0..<4) == 0
        a.hat = Int.random(in: 0..<3) == 0 ? [.visor, .cap, .cowboy, .fedora].randomElement()! : .none
        a.shirt = Int.random(in: 0..<shirts.count)
        a.background = Int.random(in: 0..<backgrounds.count)
        return a
    }

    /// Ready-made looks on the "choose your avatar" screen.
    static let presets: [Avatar] = [
        Avatar(skin: 1, hairColor: 1, hair: .short, facialHair: .stubble, hat: .visor, shirt: 0, background: 0),
        Avatar(skin: 0, hairColor: 3, hair: .long, lipstick: true, earrings: true, shirt: 1, background: 2),
        Avatar(skin: 4, hairColor: 0, hair: .buzz, facialHair: .goatee, shirt: 2, background: 1),
        Avatar(skin: 2, hairColor: 2, hair: .curly, glasses: true, lipstick: true, shirt: 5, background: 3),
        Avatar(skin: 3, hairColor: 0, hair: .afro, shirt: 6, background: 4),
        Avatar(skin: 0, hairColor: 5, hair: .short, facialHair: .mustache, hat: .fedora, glasses: true, shirt: 0, background: 5),
        Avatar(skin: 5, hairColor: 0, hair: .ponytail, lipstick: true, earrings: true, shirt: 8, background: 0),
        Avatar(skin: 1, hairColor: 4, hair: .bob, glasses: true, lipstick: true, shirt: 3, background: 1),
        Avatar(skin: 2, hairColor: 1, hair: .bald, facialHair: .beard, shirt: 4, background: 2),
        Avatar(skin: 1, hairColor: 7, hair: .mohawk, earrings: true, shirt: 0, background: 3),
        Avatar(skin: 3, hairColor: 1, hair: .bun, hat: .tiara, lipstick: true, earrings: true, shirt: 7, background: 4),
        Avatar(skin: 0, hairColor: 3, hair: .short, hat: .cowboy, shirt: 2, background: 5),
    ]
}

/// A computer player: their own name and look.
struct Opponent: Hashable {
    let name: String
    let avatar: Avatar

    /// The regulars at the Tricks or Poker card room.
    static let roster: [Opponent] = [
        Opponent(name: "Lucky Lou", avatar: Avatar(skin: 1, hairColor: 5, hair: .short, facialHair: .mustache, hat: .fedora, shirt: 1, background: 0)),
        Opponent(name: "Ruby", avatar: Avatar(skin: 0, hairColor: 4, hair: .long, lipstick: true, earrings: true, shirt: 1, background: 2)),
        Opponent(name: "Tex", avatar: Avatar(skin: 2, hairColor: 1, hair: .short, facialHair: .stubble, hat: .cowboy, shirt: 6, background: 4)),
        Opponent(name: "Dolores", avatar: Avatar(skin: 3, hairColor: 6, hair: .bun, glasses: true, lipstick: true, earrings: true, shirt: 5, background: 3)),
        Opponent(name: "Ace", avatar: Avatar(skin: 4, hairColor: 0, hair: .buzz, facialHair: .goatee, glasses: true, shirt: 0, background: 5)),
        Opponent(name: "Penny", avatar: Avatar(skin: 0, hairColor: 3, hair: .ponytail, lipstick: true, shirt: 7, background: 1)),
        Opponent(name: "Big Mike", avatar: Avatar(skin: 1, hairColor: 1, hair: .bald, facialHair: .beard, shirt: 2, background: 0)),
        Opponent(name: "Jade", avatar: Avatar(skin: 2, hairColor: 10, hair: .bob, earrings: true, shirt: 3, background: 3)),
        Opponent(name: "Duke", avatar: Avatar(skin: 5, hairColor: 5, hair: .short, facialHair: .mustache, hat: .visor, shirt: 4, background: 2)),
        Opponent(name: "Stella", avatar: Avatar(skin: 4, hairColor: 0, hair: .afro, lipstick: true, earrings: true, shirt: 8, background: 1)),
        Opponent(name: "Slim", avatar: Avatar(skin: 0, hairColor: 2, hair: .mohawk, facialHair: .stubble, shirt: 0, background: 4)),
        Opponent(name: "Marguerite", avatar: Avatar(skin: 1, hairColor: 9, hair: .curly, glasses: true, lipstick: true, shirt: 5, background: 2)),
        Opponent(name: "Hank", avatar: Avatar(skin: 3, hairColor: 6, hair: .short, facialHair: .beard, hat: .cap, shirt: 1, background: 5)),
        Opponent(name: "Ivy", avatar: Avatar(skin: 2, hairColor: 10, hair: .long, glasses: true, lipstick: true, shirt: 3, background: 0)),
        Opponent(name: "Professor", avatar: Avatar(skin: 0, hairColor: 6, hair: .bald, facialHair: .goatee, glasses: true, shirt: 4, background: 1)),
        Opponent(name: "Coco", avatar: Avatar(skin: 5, hairColor: 7, hair: .bun, hat: .tiara, lipstick: true, earrings: true, shirt: 7, background: 3)),
        Opponent(name: "Diamond Jim", avatar: Avatar(skin: 1, hairColor: 0, hair: .short, facialHair: .mustache, hat: .cowboy, glasses: true, shirt: 8, background: 4)),
        Opponent(name: "Rosa", avatar: Avatar(skin: 3, hairColor: 1, hair: .ponytail, lipstick: true, earrings: true, shirt: 1, background: 5)),
        Opponent(name: "Gus", avatar: Avatar(skin: 2, hairColor: 5, hair: .buzz, facialHair: .stubble, hat: .cap, shirt: 2, background: 2)),
        Opponent(name: "Vera", avatar: Avatar(skin: 0, hairColor: 3, hair: .bob, lipstick: true, shirt: 0, background: 1)),
    ]

    /// `count` different regulars, picked at random.
    static func pick(_ count: Int, avoiding: Set<String> = []) -> [Opponent] {
        Array(roster.filter { !avoiding.contains($0.name) }.shuffled().prefix(count))
    }
}

/// A round head-and-shoulders portrait of an avatar.
struct AvatarView: View {
    let avatar: Avatar

    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width, size.height) / 100
            ctx.translateBy(x: (size.width - 100 * k) / 2, y: (size.height - 100 * k) / 2)
            ctx.scaleBy(x: k, y: k)
            Self.draw(avatar, &ctx)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    static func draw(_ a: Avatar, _ ctx: inout GraphicsContext) {
        let skin = a.skinColor, hair = a.hairTint
        let shade = Color.black.opacity(0.18)
        ctx.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: 100, height: 100)),
                 with: .radialGradient(Gradient(colors: [a.backgroundColor.opacity(0.75), a.backgroundColor]),
                                       center: CGPoint(x: 50, y: 40), startRadius: 0, endRadius: 60))
        var clip = ctx
        clip.clip(to: Path(ellipseIn: CGRect(x: 0, y: 0, width: 100, height: 100)))

        // Hair that falls behind the head.
        switch a.hair {
        case .long:
            clip.fill(Path(roundedRect: CGRect(x: 25, y: 22, width: 50, height: 62), cornerRadius: 20), with: .color(hair))
        case .afro:
            clip.fill(Path(ellipseIn: CGRect(x: 18, y: 6, width: 64, height: 58)), with: .color(hair))
        case .curly:
            for (x, y) in [(28.0, 30.0), (72.0, 30.0), (26.0, 46.0), (74.0, 46.0), (30.0, 60.0), (70.0, 60.0)] {
                clip.fill(Path(ellipseIn: CGRect(x: x - 9, y: y - 9, width: 18, height: 18)), with: .color(hair))
            }
        case .ponytail:
            clip.fill(Path(ellipseIn: CGRect(x: 62, y: 30, width: 16, height: 34)), with: .color(hair))
        case .bob:
            clip.fill(Path(roundedRect: CGRect(x: 27, y: 22, width: 46, height: 44), cornerRadius: 16), with: .color(hair))
        default: break
        }

        // Shoulders, shirt and neck.
        clip.fill(Path(ellipseIn: CGRect(x: 12, y: 76, width: 76, height: 50)), with: .color(a.shirtColor))
        clip.fill(Path(roundedRect: CGRect(x: 43, y: 62, width: 14, height: 18), cornerRadius: 4), with: .color(skin))
        var collar = Path()
        collar.move(to: CGPoint(x: 41, y: 78))
        collar.addLine(to: CGPoint(x: 50, y: 88))
        collar.addLine(to: CGPoint(x: 59, y: 78))
        clip.stroke(collar, with: .color(.white.opacity(0.6)), lineWidth: 1.5)

        // Ears and head.
        for x in [29.5, 70.5] {
            clip.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: 42, width: 7, height: 10)), with: .color(skin))
        }
        clip.fill(Path(ellipseIn: CGRect(x: 31, y: 22, width: 38, height: 46)), with: .color(skin))
        if a.earrings {
            for x in [29.5, 70.5] {
                clip.fill(Path(ellipseIn: CGRect(x: x - 1.8, y: 52, width: 3.6, height: 3.6)), with: .color(Color(red: 1, green: 0.84, blue: 0.3)))
            }
        }

        // Hair on top.
        switch a.hair {
        case .short, .ponytail:
            var top = Path()
            top.move(to: CGPoint(x: 31, y: 42))
            top.addCurve(to: CGPoint(x: 69, y: 42), control1: CGPoint(x: 28, y: 14), control2: CGPoint(x: 72, y: 14))
            top.addQuadCurve(to: CGPoint(x: 52, y: 30), control: CGPoint(x: 64, y: 30))
            top.addQuadCurve(to: CGPoint(x: 31, y: 42), control: CGPoint(x: 36, y: 30))
            clip.fill(top, with: .color(hair))
        case .buzz:
            var top = Path()
            top.move(to: CGPoint(x: 32, y: 38))
            top.addCurve(to: CGPoint(x: 68, y: 38), control1: CGPoint(x: 31, y: 18), control2: CGPoint(x: 69, y: 18))
            top.addQuadCurve(to: CGPoint(x: 32, y: 38), control: CGPoint(x: 50, y: 30))
            clip.fill(top, with: .color(hair.opacity(0.75)))
        case .long, .bob:
            var top = Path()
            top.move(to: CGPoint(x: 30, y: 50))
            top.addCurve(to: CGPoint(x: 70, y: 50), control1: CGPoint(x: 26, y: 12), control2: CGPoint(x: 74, y: 12))
            top.addQuadCurve(to: CGPoint(x: 46, y: 31), control: CGPoint(x: 64, y: 30))
            top.addQuadCurve(to: CGPoint(x: 30, y: 50), control: CGPoint(x: 34, y: 34))
            clip.fill(top, with: .color(hair))
        case .curly, .afro:
            for (x, y) in [(36.0, 28.0), (46.0, 22.0), (56.0, 22.0), (65.0, 28.0), (32.0, 36.0), (68.0, 36.0)] {
                clip.fill(Path(ellipseIn: CGRect(x: x - 8, y: y - 7, width: 16, height: 14)), with: .color(hair))
            }
        case .bun:
            clip.fill(Path(ellipseIn: CGRect(x: 40, y: 8, width: 20, height: 18)), with: .color(hair))
            var top = Path()
            top.move(to: CGPoint(x: 31, y: 42))
            top.addCurve(to: CGPoint(x: 69, y: 42), control1: CGPoint(x: 28, y: 16), control2: CGPoint(x: 72, y: 16))
            top.addQuadCurve(to: CGPoint(x: 31, y: 42), control: CGPoint(x: 50, y: 28))
            clip.fill(top, with: .color(hair))
        case .mohawk:
            var hawk = Path()
            hawk.move(to: CGPoint(x: 44, y: 34))
            for i in 0..<5 {
                let x = 44.0 + Double(i) * 3
                hawk.addLine(to: CGPoint(x: x + 1.5, y: 8 + Double(abs(i - 2)) * 3))
                hawk.addLine(to: CGPoint(x: x + 3, y: 26))
            }
            hawk.addLine(to: CGPoint(x: 56, y: 34))
            hawk.closeSubpath()
            clip.fill(hawk, with: .color(hair))
        case .bald:
            clip.fill(Path(ellipseIn: CGRect(x: 40, y: 25, width: 10, height: 5)), with: .color(.white.opacity(0.3)))
        }

        // Eyes and brows.
        for x in [42.0, 58.0] {
            clip.fill(Path(ellipseIn: CGRect(x: x - 3.6, y: 44, width: 7.2, height: 5)), with: .color(.white))
            clip.fill(Path(ellipseIn: CGRect(x: x - 1.8, y: 44.6, width: 3.6, height: 3.8)), with: .color(Color(red: 0.25, green: 0.18, blue: 0.12)))
            clip.fill(Path(ellipseIn: CGRect(x: x - 0.4, y: 45, width: 1.1, height: 1.1)), with: .color(.white))
            var brow = Path()
            brow.move(to: CGPoint(x: x - 4, y: 41))
            brow.addQuadCurve(to: CGPoint(x: x + 4, y: 41), control: CGPoint(x: x, y: 38.5))
            clip.stroke(brow, with: .color(a.hair == .bald ? shade : hair == Color(white: 0.95) ? .gray : hair), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            if a.lipstick {
                var lash = Path()
                lash.move(to: CGPoint(x: x + (x < 50 ? -3.6 : 3.6), y: 45.5))
                lash.addLine(to: CGPoint(x: x + (x < 50 ? -5.2 : 5.2), y: 44))
                clip.stroke(lash, with: .color(.black), lineWidth: 1)
            }
        }

        // Nose, cheeks and mouth.
        var nose = Path()
        nose.move(to: CGPoint(x: 50, y: 49))
        nose.addQuadCurve(to: CGPoint(x: 49, y: 56), control: CGPoint(x: 52, y: 54))
        clip.stroke(nose, with: .color(shade), lineWidth: 1)
        for x in [38.0, 62.0] {
            clip.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: 53, width: 7, height: 4)), with: .color(.pink.opacity(0.25)))
        }
        var mouth = Path()
        mouth.move(to: CGPoint(x: 44, y: 60))
        mouth.addQuadCurve(to: CGPoint(x: 56, y: 60), control: CGPoint(x: 50, y: 65))
        if a.lipstick {
            mouth.addQuadCurve(to: CGPoint(x: 44, y: 60), control: CGPoint(x: 50, y: 58.5))
            clip.fill(mouth, with: .color(Color(red: 0.85, green: 0.1, blue: 0.25)))
        } else {
            clip.stroke(mouth, with: .color(Color(red: 0.5, green: 0.2, blue: 0.18)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }

        // Facial hair.
        switch a.facialHair {
        case .none: break
        case .mustache:
            var m = Path()
            m.move(to: CGPoint(x: 42, y: 59))
            m.addQuadCurve(to: CGPoint(x: 50, y: 56.5), control: CGPoint(x: 45, y: 55))
            m.addQuadCurve(to: CGPoint(x: 58, y: 59), control: CGPoint(x: 55, y: 55))
            m.addQuadCurve(to: CGPoint(x: 42, y: 59), control: CGPoint(x: 50, y: 58.5))
            clip.fill(m, with: .color(hair))
        case .beard:
            var b = Path()
            b.move(to: CGPoint(x: 31, y: 48))
            b.addQuadCurve(to: CGPoint(x: 50, y: 74), control: CGPoint(x: 32, y: 72))
            b.addQuadCurve(to: CGPoint(x: 69, y: 48), control: CGPoint(x: 68, y: 72))
            b.addLine(to: CGPoint(x: 66, y: 54))
            b.addQuadCurve(to: CGPoint(x: 50, y: 57), control: CGPoint(x: 58, y: 55))
            b.addQuadCurve(to: CGPoint(x: 34, y: 54), control: CGPoint(x: 42, y: 55))
            b.closeSubpath()
            clip.fill(b, with: .color(hair))
            var lip = Path()
            lip.move(to: CGPoint(x: 45, y: 61))
            lip.addQuadCurve(to: CGPoint(x: 55, y: 61), control: CGPoint(x: 50, y: 64))
            clip.stroke(lip, with: .color(Color(red: 0.6, green: 0.25, blue: 0.22)), lineWidth: 1.4)
        case .goatee:
            clip.fill(Path(ellipseIn: CGRect(x: 45, y: 62, width: 10, height: 8)), with: .color(hair))
            var m = Path()
            m.move(to: CGPoint(x: 44, y: 59))
            m.addQuadCurve(to: CGPoint(x: 56, y: 59), control: CGPoint(x: 50, y: 55.5))
            clip.stroke(m, with: .color(hair), lineWidth: 1.6)
        case .stubble:
            var s = Path()
            s.move(to: CGPoint(x: 33, y: 52))
            s.addQuadCurve(to: CGPoint(x: 50, y: 69), control: CGPoint(x: 35, y: 68))
            s.addQuadCurve(to: CGPoint(x: 67, y: 52), control: CGPoint(x: 65, y: 68))
            s.addQuadCurve(to: CGPoint(x: 33, y: 52), control: CGPoint(x: 50, y: 60))
            clip.fill(s, with: .color(hair.opacity(0.3)))
        }

        if a.glasses {
            for x in [42.0, 58.0] {
                clip.stroke(Path(roundedRect: CGRect(x: x - 6, y: 42, width: 12, height: 9), cornerRadius: 3), with: .color(.black), lineWidth: 1.4)
            }
            var bridge = Path()
            bridge.move(to: CGPoint(x: 48, y: 45.5))
            bridge.addLine(to: CGPoint(x: 52, y: 45.5))
            clip.stroke(bridge, with: .color(.black), lineWidth: 1.4)
        }

        // Hats.
        switch a.hat {
        case .none: break
        case .visor:
            // The classic green dealer's visor.
            var band = Path(roundedRect: CGRect(x: 31, y: 30, width: 38, height: 5), cornerRadius: 2)
            band.addPath(Path())
            clip.fill(band, with: .color(Color(red: 0.1, green: 0.55, blue: 0.3)))
            var brim = Path()
            brim.move(to: CGPoint(x: 31, y: 34))
            brim.addQuadCurve(to: CGPoint(x: 69, y: 34), control: CGPoint(x: 50, y: 46))
            brim.closeSubpath()
            clip.fill(brim, with: .color(Color(red: 0.1, green: 0.7, blue: 0.4).opacity(0.75)))
        case .cap:
            var crown = Path()
            crown.move(to: CGPoint(x: 30, y: 36))
            crown.addCurve(to: CGPoint(x: 70, y: 36), control1: CGPoint(x: 30, y: 12), control2: CGPoint(x: 70, y: 12))
            crown.closeSubpath()
            clip.fill(crown, with: .color(a.shirtColor == Avatar.shirts[0] ? .red : Color(red: 0.15, green: 0.2, blue: 0.5)))
            clip.fill(Path(roundedRect: CGRect(x: 26, y: 34, width: 32, height: 5), cornerRadius: 2.5), with: .color(.black.opacity(0.7)))
        case .cowboy:
            clip.fill(Path(ellipseIn: CGRect(x: 14, y: 28, width: 72, height: 12)), with: .color(Color(red: 0.55, green: 0.35, blue: 0.18)))
            var crown = Path()
            crown.move(to: CGPoint(x: 34, y: 33))
            crown.addCurve(to: CGPoint(x: 66, y: 33), control1: CGPoint(x: 32, y: 6), control2: CGPoint(x: 68, y: 6))
            crown.closeSubpath()
            clip.fill(crown, with: .color(Color(red: 0.62, green: 0.4, blue: 0.2)))
            clip.fill(Path(CGRect(x: 34, y: 28, width: 32, height: 3)), with: .color(Color(red: 0.3, green: 0.18, blue: 0.08)))
        case .fedora:
            clip.fill(Path(ellipseIn: CGRect(x: 20, y: 29, width: 60, height: 9)), with: .color(Color(white: 0.15)))
            clip.fill(Path(roundedRect: CGRect(x: 34, y: 12, width: 32, height: 21), cornerRadius: 7), with: .color(Color(white: 0.2)))
            clip.fill(Path(CGRect(x: 34, y: 26, width: 32, height: 4)), with: .color(Color(red: 0.7, green: 0.1, blue: 0.15)))
        case .tiara:
            var t = Path()
            t.move(to: CGPoint(x: 36, y: 30))
            for (i, x) in [40.0, 45, 50, 55, 60].enumerated() {
                t.addLine(to: CGPoint(x: x, y: i == 2 ? 16 : 22))
                t.addLine(to: CGPoint(x: x + 2.5, y: 28))
            }
            t.addLine(to: CGPoint(x: 64, y: 30))
            t.closeSubpath()
            clip.fill(t, with: .color(Color(red: 1, green: 0.85, blue: 0.35)))
            clip.fill(Path(ellipseIn: CGRect(x: 48, y: 20, width: 4, height: 4)), with: .color(.pink))
        }
        ctx = clip
    }
}

/// An avatar in a circle with a coloured ring — used at every table seat.
struct AvatarBadge: View {
    let avatar: Avatar
    var size: CGFloat = 54
    var highlight = false

    var body: some View {
        AvatarView(avatar: avatar)
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(highlight ? Color.yellow : Color.white.opacity(0.5), lineWidth: highlight ? 3 : 1.5))
            .shadow(color: highlight ? .yellow.opacity(0.6) : .clear, radius: 6)
    }
}

#Preview("Avatars") {
    LazyVGrid(columns: Array(repeating: GridItem(.fixed(80)), count: 4)) {
        ForEach(Array(Opponent.roster.enumerated()), id: \.offset) { _, o in
            VStack {
                AvatarBadge(avatar: o.avatar, size: 70)
                Text(o.name).font(.caption)
            }
        }
    }
    .padding()
}
