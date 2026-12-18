import SwiftUI

struct NightResult {
    let night: Int
    let departures: [HoldemTable.Departure]
    let profit: Int
    let yourWinnings: Int
    let princessWinnings: Int
    let yourStack: Int
    var errandNext: Bool
    /// The cash box went below zero and kids who reached game 10 on their computers played this game.
    var rescue = false
    /// Rescue: credits the kids brought in, the quarter they take home, and each kid's share by his old name.
    var rescueCredits = 0
    var rescueKidsShare = 0
    var rescueShares: [String: Int] = [:]
    /// A trick-taking game: played just for fun, so no money changes hands.
    var isForFun = false
    /// The trick-taking game's name on a for-fun game.
    var funGame = ""
}

@Observable final class Director {
    enum Mode { case title, story, poker, holdem, blackjack, paigow, banked, tricks, tarot, summary }

    var mode = Mode.title
    var place = Place.hairSalon
    var caption = ""
    var people: [Person] = []
    var you: Person
    /// Lavender, the new Princess of Poker.
    let princess: Person
    var camera = Camera()
    var puffs: [Puff] = []
    var perfume: PerfumeBlast?
    /// Perfume arms lowered from the salon ceiling, one per new girl.
    var sprays: [PerfumeBlast] = []
    var retractMirror = RetractMirror()
    var casinoEmpty = false
    var pushingCarts = 0
    var corralCarts = 0
    var beam: Beam?
    var ship = SalonShip()
    var shipShown = false
    var shipScale = 0.9
    var shipSays: String?
    var shipSaysUntil = Date.distantPast
    var machineOnUntil = Date.distantPast
    var buttonPressT0 = Date.distantPast
    var poker: VideoPokerSession?
    var table: HoldemTable?
    var blackjack: BlackjackTable?
    var paigow: PaiGowTable?
    /// Three Card Poker, Let It Ride, Ultimate Texas Hold'em or Mississippi Stud.
    var banked: BankedTable?
    /// 304, 99, Apples, Bluke, Forty-fives, Put, Skat, Trex or Twenty-five.
    var tricks: TrickTable?
    var tarot: TarotTable?
    /// Credits left on the Princess of Poker app when Edward reached game 6; they go to the house as dollars.
    private var leftoverCredits = 0
    /// The game you've picked for the next session (from day 2 on).
    var chosenGame: HoldemTable.Game?
    /// This session's game at the salon's table, and its wild cards (Shuffle Master poker games only).
    private(set) var tonightGame = HoldemTable.Game.texas
    private(set) var tonightWild = WildOption.none

    /// Each day has a morning game and an afternoon game; then you rest.
    enum Session {
        case morning, afternoon
        var name: String { self == .morning ? "morning" : "afternoon" }
    }
    private(set) var session = Session.morning
    /// The morning game is over and the afternoon game is next, at the same stop.
    private(set) var afternoonPending = false
    private var morningGame = HoldemTable.Game.texas
    /// "Day 3 · Morning", for the table headers.
    var dayLabel: String { "Day \(save.night) · \(session.name.capitalized)" }
    /// The game the picker suggests for the next session.
    var nextGameDefault: HoldemTable.Game {
        afternoonPending ? morningGame.afternoon(day: save.night) : .forNight(save.night + 1)
    }
    /// Groceries and the bank come after the last game of every second day.
    private var errandAfter: Bool { save.night % 2 == 0 && session == .afternoon }
    var nightResult: NightResult?
    var save = SaveData.load()
    var muted = false { didSet { sound.muted = muted } }
    /// The opening story can be skipped straight to the iPad.
    var skippable = false
    /// Today's landing destination.
    var venue = Venue.portCanaveral
    /// Where you've chosen to fly the salon next (from day 2 on).
    var chosenVenue: Venue?
    /// Day 1 lands at Port Canaveral; after that you pick the stop for each new day.
    var nextNightPicksVenue: Bool { !afternoonPending && save.night >= 1 }
    var casinoSecondGirl = false
    var lightsOut = 0.0
    /// A change back can be fast-forwarded.
    var canFastForward = false
    private var fastForwardAsked = false
    /// Tonight's newcomers, kept so the kids can be followed home.
    private var tonight: [Person] = []
    /// The clock on the wall at home: minutes after midnight, running at `clockRate` per second.
    private var clockBase = 21.0 * 60
    private var clockT0: Date?
    private var clockRate = 0.0
    /// Daylight in the window and the yard.
    private(set) var homeDaytime = false
    /// The downloaded game on a kid's computer screen (not used in Part II's story, kept for the kid's room scenery).
    var kidScreen = KidScreen()

    // Edward's world down on Earth.
    /// The boss's salon, where Edward is stuck on maintenance.
    let hairSalonName = "Fenwick's Hair Studio"
    var hairSalonClosed = false
    /// The Princess of Poker Part II app on Edward's coffee table.
    var ipadShown = false
    /// Mr. Fenwick's final warning letter, held up full-screen while Edward reads it.
    var warningLetter = false
    var warningLetterSigned = false
    /// The phone on Edward's side table rings until then.
    var phoneRingUntil = Date.distantPast
    /// Whoever got a douse of perfume, and how strongly he still smells (stink lines).
    var stinky: Person?
    var stinkLevel = 0.0
    /// The boss, Mr. Fenwick.
    private var boss: Person
    /// Calls Edward let ring while he played.
    private var missedCalls = 0

    func clockMinutes(at now: Date) -> Double {
        clockBase + (clockT0.map { now.timeIntervalSince($0) } ?? 0) * clockRate
    }

    func fastForward() { fastForwardAsked = true }

    struct StoryChoice { let prompt: String; let options: [String] }
    /// A decision the player makes during a story scene (shown as buttons under the stage).
    private(set) var storyChoice: StoryChoice?
    private var storyChoiceAnswer: Int?

    private var scrollBase = 0.0
    private var scrollT0: Date?
    private var scrollSpeed = 0.0
    private var task: Task<Void, Never>?
    private var tableTask: Task<Void, Never>?
    let sound = Sound()

    init() {
        you = Director.makeYou(girl: false)
        princess = Person("Lavender", height: 200, skin: .princessSkin,
                          guy: GuyLook(hair: .brown, shirt: .gray, pants: .gray), girl: .princess, isGirl: true, x: 860)
        boss = Director.makeBoss()
    }

    // MARK: Cast

    /// Edward, the salon worker stuck on maintenance — and Emerald, with emerald curls, emerald lipstick and an emerald dress.
    static func makeYou(girl: Bool) -> Person {
        let p = Person(girl ? "Emerald" : "Edward", height: 198, skin: .emeraldSkin,
                       guy: GuyLook(hair: Color(red: 0.22, green: 0.14, blue: 0.08), shirt: Color(red: 0.2, green: 0.2, blue: 0.24),
                                    pants: Color(red: 0.25, green: 0.3, blue: 0.45)),
                       girl: .emerald, isGirl: girl, x: 500)
        p.wasName = "Edward"
        p.girlName = "Emerald"
        p.hairName = "emerald"
        return p
    }

    static func makeBoss() -> Person {
        Person("Mr. Fenwick", height: 204, skin: Color(red: 0.95, green: 0.78, blue: 0.68),
               guy: GuyLook(hair: Color(white: 0.6), shirt: Color(white: 0.95), pants: Color(white: 0.15)),
               girl: .changed(hair: .gray, lips: .red), isGirl: false, x: 1080)
    }

    /// The first Princess of Poker, retiring as the story opens.
    private static func makeRetiredPrincess() -> Person {
        Person("Princess", height: 206, skin: Color(red: 0.98, green: 0.84, blue: 0.74),
               guy: GuyLook(hair: .brown, shirt: .gray, pants: .gray), girl: .retiredPrincess, isGirl: true, x: 700)
    }

    /// A woman at the salon: a stylist or a customer.
    private func makeWoman(x: Double) -> Person {
        let hair = Self.naturalHair.randomElement()!
        let dress = GirlLook.dressColors.randomElement()!
        let skin = Double.random(in: 0..<1) < 0.75 ? Self.skins[Int.random(in: 0...1)] : Self.skins[Int.random(in: 2...4)]
        return Person(["Gina", "Tara", "Donna", "Lisa", "Marie", "Kim"].randomElement()!, height: Double.random(in: 186...198), skin: skin,
                      guy: GuyLook(hair: hair, shirt: .gray, pants: .gray),
                      girl: GirlLook(hair: hair, lips: GirlLook.lipColors.randomElement()!, dress: dress.1, dressHi: dress.2),
                      isGirl: true, x: x)
    }

    private static let skins: [Color] = [Color(red: 0.98, green: 0.85, blue: 0.75), Color(red: 0.92, green: 0.74, blue: 0.6),
                                         Color(red: 0.78, green: 0.58, blue: 0.42), Color(red: 0.55, green: 0.38, blue: 0.26),
                                         Color(red: 0.4, green: 0.27, blue: 0.18)]
    private static let manNames: [(String, String)] = [("Mike", "Michelle"), ("Dan", "Danielle"), ("Joe", "Josephine"), ("Tony", "Toni"),
                                                       ("Chris", "Christina"), ("Bobby", "Roberta"), ("Frank", "Frances"), ("Pat", "Patricia"),
                                                       ("Steve", "Stephanie"), ("Paul", "Paula"), ("Eric", "Erica"), ("Carl", "Carla"),
                                                       ("Ken", "Kendra"), ("Ron", "Veronica"), ("Gary", "Gabby"), ("Nick", "Nicole"),
                                                       ("Elmer", "Ellie")]
    private static let boyNames: [(String, String)] = [("Tommy", "Tammy"), ("Billy", "Billie"), ("Danny", "Dani"), ("Joey", "Jo"),
                                                       ("Andy", "Andrea"), ("Sam", "Samantha"), ("Alex", "Alexa"), ("Charlie", "Charlotte"), ("Elmer", "Ellie")]
    private static let shirts: [Color] = [.blue, .green, .orange, .teal, .indigo, .brown, Color(red: 0.5, green: 0.5, blue: 0.55), .cyan, .mint]
    private static let pants: [Color] = [Color(red: 0.2, green: 0.25, blue: 0.45), Color(red: 0.25, green: 0.25, blue: 0.25),
                                         Color(red: 0.76, green: 0.66, blue: 0.48), Color(red: 0.35, green: 0.3, blue: 0.25)]
    private static let naturalHair: [Color] = [Color(red: 0.15, green: 0.1, blue: 0.05), Color(red: 0.4, green: 0.25, blue: 0.1),
                                               Color(red: 0.75, green: 0.6, blue: 0.3), Color(red: 0.55, green: 0.55, blue: 0.55), Color(red: 0.6, green: 0.2, blue: 0.05)]

    private func makePasserby(kid: Bool, taken: Set<String>) -> Person {
        let pool = (kid ? Self.boyNames : Self.manNames).filter { !taken.contains($0.0) }
        let names = pool.randomElement() ?? (kid ? Self.boyNames : Self.manNames).randomElement()!
        let hair = GirlLook.hairColors.randomElement()!
        // Most passersby are light-skinned: 3 in 4 get one of the two lightest tones.
        let skin = Double.random(in: 0..<1) < 0.75 ? Self.skins[Int.random(in: 0...1)] : Self.skins[Int.random(in: 2...4)]
        let p = Person(names.0, height: kid ? 135 : Double.random(in: 188...210), kid: kid, skin: skin,
                       guy: GuyLook(hair: Self.naturalHair.randomElement()!, shirt: Self.shirts.randomElement()!, pants: Self.pants.randomElement()!),
                       girl: .changed(hair: hair.1, lips: GirlLook.lipColors.randomElement()!), isGirl: false, x: -100)
        p.wasName = names.0
        p.hairName = hair.0
        p.girlName = names.1
        return p
    }

    // MARK: Running scenes

    private func run(_ body: @escaping () async throws -> Void) {
        task?.cancel()
        task = Task { [weak self] in
            do { try await body() } catch {}
            if Task.isCancelled { self?.sound.stopAll() }
        }
    }

    private func wait(_ s: Double) async throws {
        try await Task.sleep(for: .seconds(s))
    }

    @discardableResult
    private func say(_ p: Person, _ text: String, _ voice: Voice) -> Double {
        let d = max(2.2, Double(text.count) * 0.09 + 1.0)
        p.say(text, for: d)
        sound.speak(text, as: voice)
        return d
    }

    private func talk(_ p: Person, _ text: String, _ voice: Voice) async throws {
        try await wait(say(p, text, voice))
    }

    private func voice(for p: Person) -> Voice {
        if p === princess { return .princess }
        if p.isGirl { return p.isKid ? .kidGirl : .girl }
        return p.isKid ? .boy : .guy
    }

    private func shipSay(_ text: String) async throws {
        let d = max(2.4, Double(text.count) * 0.09 + 1.0)
        shipSays = text
        shipSaysUntil = .now + d
        sound.speak(text, as: .princess)
        try await wait(d)
    }

    private func shoot(_ c: CGPoint, zoom: Double, over s: Double) {
        let now = Date.now
        camera.from = camera.shot(at: now)
        camera.to = (c, zoom)
        camera.t0 = now
        camera.dur = s
    }

    private func resetCamera() {
        camera = Camera()
    }

    func streetOffset(at now: Date) -> Double {
        scrollBase + (scrollT0.map { now.timeIntervalSince($0) } ?? 0) * scrollSpeed
    }

    private func startScroll(speed: Double) {
        scrollBase = streetOffset(at: .now)
        scrollT0 = .now
        scrollSpeed = speed
    }

    private func stopScroll() {
        scrollBase = streetOffset(at: .now)
        scrollT0 = nil
    }


    private func pressButton() async throws {
        princess.reachTo = CGPoint(x: SalonSpot.button.x, y: SalonSpot.button.y - 14)
        try await wait(0.5)
        buttonPressT0 = .now
        sound.beep()
        try await wait(0.6)
        princess.reachTo = nil
    }

    private func clearScene() {
        people = []
        you.seated = false
        you.reachTo = nil
        you.lean(to: 0, over: 0)
        puffs = []
        perfume = nil
        sprays = []
        retractMirror = RetractMirror()
        beam = nil
        shipShown = false
        shipSays = nil
        casinoEmpty = false
        casinoSecondGirl = false
        lightsOut = 0
        canFastForward = false
        storyChoice = nil
        ipadShown = false
        warningLetter = false
        warningLetterSigned = false
        stinky = nil
        stinkLevel = 0
        phoneRingUntil = .distantPast
        pushingCarts = 0
        corralCarts = 0
        machineOnUntil = .distantPast
        scrollT0 = nil
        resetCamera()
        sound.stopAll()
    }

    private var beamFactor: Double { save.has(.turboBeam) ? 0.5 : 1 }

    // MARK: Title

    func goToTitle() {
        task?.cancel()
        tableTask?.cancel()
        table?.abandon()
        table = nil
        blackjack?.abandon()
        blackjack = nil
        paigow?.abandon()
        paigow = nil
        banked?.abandon()
        banked = nil
        tricks?.abandon()
        tricks = nil
        tarot?.abandon()
        tarot = nil
        poker = nil
        clearScene()
        mode = .title
    }

    func resetSalon() {
        SaveData.erase()
        save = SaveData()
        afternoonPending = false
    }

    // MARK: The story begins

    func startShift() {
        sound.prepare()
        run { [weak self] in try await self?.prologue() }
    }

    private func prologue() async throws {
        clearScene()
        mode = .story
        skippable = true
        missedCalls = 0

        // Inside the flying salon: the Princess of Poker retires and Lavender takes over.
        place = .salon
        let old = Self.makeRetiredPrincess()
        old.place(x: 640)
        princess.girl = .lavender
        princess.visible = true
        princess.mood = .happy
        princess.reachTo = nil
        princess.place(height: 0)
        princess.place(x: 400)
        people = [princess, old]
        caption = "Inside the flying beauty salon, the Princess of Poker has some news for Lavender…"
        try await wait(2.4)
        try await talk(old, "Lavender, honey, I have played my last hand. I am retiring.", .princess)
        try await talk(princess, "Retiring? But who will be the Princess of Poker?", .girl)
        try await talk(old, "You will, honey. The tiara is yours.", .princess)
        old.walk(to: 470, speed: 80)
        try await wait(max(0.6, old.moveDur))
        old.reachTo = princess.headTop(at: .now)
        shoot(princess.face(at: .now), zoom: 2.4, over: 0.8)
        try await wait(0.9)
        old.girl.tiara = false
        princess.girl = .princess
        sound.chime()
        caption = "Lavender takes over as the Princess of Poker!"
        try await wait(1.4)
        old.reachTo = nil
        shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 0.8)
        try await talk(princess, "Thank you, Princess! I will make you proud.", .girl)
        try await talk(princess, "But I'm going to need a new sidekick.", .girl)
        try await talk(old, "Put the game out there, honey. Whoever makes it to game six is your new sidekick.", .princess)
        old.walk(to: 1100, speed: 90)
        caption = "The old Princess of Poker waves goodbye and heads off into retirement."
        try await wait(4)

        // Down on Earth: Edward, a salon worker stuck on maintenance.
        place = .hairSalon
        homeDaytime = true
        hairSalonClosed = false
        boss = Self.makeBoss()
        you = Self.makeYou(girl: false)
        let stylist = makeWoman(x: HairSalonSpot.chairX[0] + 70)
        let client = makeWoman(x: HairSalonSpot.chairX[0])
        let waiting = makeWoman(x: HairSalonSpot.chairX[1])
        client.strapped = false
        you.place(x: 120)
        people = [client, stylist, waiting, you]
        caption = "Meanwhile, at \(hairSalonName)… Edward loves doing hair, but the boss keeps him on maintenance."
        you.walk(to: 230, speed: 50)
        try await wait(3.4)
        try await talk(you, "Mop the floors. Fix the sinks. Take out the trash. I could do hairstyles better than anybody here.", .guy)
        try await talk(waiting, "Excuse me? Could you do my hair? Everyone else is busy.", .girl)
        try await talk(you, "I would love to!", .guy)
        you.walk(to: HairSalonSpot.chairX[1] + 60, speed: 110)
        try await wait(max(0.6, you.moveDur))
        you.reachTo = waiting.headTop(at: .now)
        caption = "Edward sneaks in a hairstyle…"
        try await wait(1.6)
        try await talk(waiting, "Ooh, I love it!", .girl)
        boss.place(x: HairSalonSpot.doorX)
        boss.visible = true
        boss.mood = .worried
        people.append(boss)
        sound.clunk()
        boss.walk(to: 760, speed: 140)
        caption = "…and the boss, Mr. Fenwick, catches him!"
        try await wait(max(1, boss.moveDur))
        you.reachTo = nil
        you.mood = .shocked
        try await talk(boss, "Edward! What do you think you are doing?", .guy)
        try await talk(you, "She was waiting, Mr. Fenwick. I was just doing a quick style.", .guy)
        try await talk(boss, "You are on maintenance, not hairstyles! This is your final warning.", .guy)
        // He makes it official: a final warning letter, in writing.
        try await talk(boss, "And I want it in writing.", .guy)
        boss.reachTo = you.face(at: .now)
        sound.clunk()
        caption = "Mr. Fenwick hands Edward a final warning letter."
        try await wait(1.2)
        boss.reachTo = nil
        warningLetter = true
        caption = "Edward reads the letter…"
        try await wait(7)
        try await talk(you, "A final warning? For one hairstyle?", .guy)
        try await talk(boss, "It is not one hairstyle, Edward. It is the fifth time. Sign it. One more time and you are fired.", .guy)
        caption = "Edward signs the letter…"
        try await wait(0.8)
        warningLetterSigned = true
        sound.clunk()
        try await wait(2.2)
        warningLetter = false
        warningLetterSigned = false
        try await wait(0.4)
        try await talk(boss, "Now go home. You are done for the day.", .guy)
        you.mood = .worried
        try await talk(you, "Yes, Mr. Fenwick.", .guy)
        you.walk(to: -80, speed: 90)
        caption = "Edward goes home for the day."
        try await wait(3.4)

        // The next morning, at home.
        try await morningAtHome()
    }

    /// Edward's living room the next morning: the new app on his iPad.
    private func morningAtHome() async throws {
        clearScene()
        mode = .story
        skippable = true
        place = .edwardHome
        homeDaytime = true
        clockBase = 8.5 * 60
        clockT0 = .now
        clockRate = 0.2
        you = Self.makeYou(girl: false)
        you.place(x: 80)
        people = [you]
        ipadShown = true
        caption = "The next morning…"
        you.walk(to: 560, speed: 100)
        try await wait(max(2.4, you.moveDur))
        try await talk(you, "Huh? There's a new app on my iPad. Princess of Poker Part Two?", .guy)
        shoot(CGPoint(x: 670, y: 436), zoom: 3, over: 1)
        try await wait(1.2)
        try await talk(you, "Two hundred free credits. Let's play!", .guy)
        startPoker()
    }

    func skipIntro() {
        guard skippable else { return }
        task?.cancel()
        clearScene()
        you = Self.makeYou(girl: false)
        startPoker()
    }

    func startPoker() {
        sound.prepare()
        skippable = false
        let s = VideoPokerSession(sound: sound)
        s.caller = "Mr. Fenwick (work)"
        s.onEnd = { [weak self] ending in
            guard let self else { return }
            self.missedCalls += self.poker?.missedCalls ?? 0
            if ending == .qualified {
                self.leftoverCredits = self.poker?.credits ?? 0
                self.run { [weak self] in try await self?.gameSix() }
            } else if ending == .cashedOut || ending == .notMaxBet {
                let credits = self.poker?.credits ?? 0
                self.run { [weak self] in try await self?.putDown(credits: credits, auto: ending == .notMaxBet) }
            }
        }
        poker = s
        mode = .poker
        s.begin()
    }

    /// Edward cashes out (or the app cashes him out when he doesn't qualify for game 6) and puts the iPad down.
    private func putDown(credits: Int, auto: Bool) async throws {
        try await wait(auto ? 7.5 : 4)
        poker = nil
        clearScene()
        mode = .story
        place = .edwardHome
        homeDaytime = true
        ipadShown = true
        you = Self.makeYou(girl: false)
        you.place(x: 560)
        people = [you]
        caption = auto ? "The app cashes Edward out automatically: \(credits) credits." : "Edward cashes out with \(credits) credits."
        try await wait(2)
        phoneRingUntil = .now + 5
        sound.ring()
        try await talk(you, "That's the boss again. I'll let it ring.", .guy)
        try await talk(you, "I'll try again tomorrow, Princess.", .guy)
        try await wait(1)
        goToTitle()
    }

    // MARK: Game 6

    private func gameSix() async throws {
        try await wait(7.5)
        poker = nil
        clearScene()
        mode = .story
        place = .edwardHome
        homeDaytime = true
        ipadShown = true
        you = Self.makeYou(girl: false)
        you.place(x: 560)
        you.mood = .happy
        people = [you]
        caption = "Game 6! Edward made it!"
        try await wait(1.2)
        try await talk(you, "Game six! I made it! I made it!", .guy)
        sound.hum(true)
        you.mood = .shocked
        caption = "Suddenly, a humming sound comes from the back yard…"
        try await talk(you, "What is that noise out back?", .guy)
        you.walk(to: -80, speed: 160)
        try await wait(1.8)

        place = .backyard
        you.place(x: BackyardSpot.doorX)
        you.mood = .happy
        ship = SalonShip(x: BackyardSpot.shipX, y0: -320, y1: -320)
        shipScale = 0.85
        shipShown = true
        ship.move(to: Stage.ground, over: 3.5)
        caption = "A flying hair salon lands in Edward's back yard!"
        you.walk(to: 360, speed: 110)
        try await wait(2.2)
        you.mood = .shocked
        try await wait(1.5)
        ship.flying = false
        sound.hum(false)
        sound.clunk()
        try await talk(you, "A flying hair salon? In my back yard?!", .guy)
        ship.doorOpen = true
        try await wait(0.5)
        caption = "…and it takes him inside!"
        say(you, "Whoa!", .guy)
        sound.beam(true)
        you.walk(to: ship.x, speed: 170)
        try await wait(max(1.8, you.moveDur + 0.1))
        you.visible = false
        ship.doorOpen = false
        sound.beam(false)
        sound.clunk()
        try await wait(1.2)

        // Inside the salon
        shipShown = false
        place = .salon
        people = [you]
        you.visible = true
        you.place(x: SalonSpot.chairX[1])
        you.mood = .shocked
        sound.clunk()
        you.strapped = true
        caption = "He is strapped to a chair."
        try await wait(1.3)
        try await talk(you, "Oh my gosh!", .guy)
        princess.place(x: 1060)
        princess.place(height: 0)
        princess.visible = true
        princess.mood = .happy
        princess.reachTo = nil
        princess.girl = .princess
        people.append(princess)
        princess.walk(to: 690, speed: 120)
        caption = "Then Lavender, the new Princess of Poker, comes in…"
        try await wait(3.2)
        try await talk(princess, "Welcome, Edward. I am the Princess of Poker. Here comes the final game.", .princess)
        try await talk(princess, "I need a new sidekick, honey, and you made it to game six. That makes it you.", .princess)
        // Unlike Mr. Fenwick, she sees what he's good at.
        try await talk(princess, "And I've had my eye on you, Edward. That hairstyle you snuck in at the salon? Gorgeous.", .princess)
        try await talk(princess, "You have real talent, honey. Somebody should have told you that a long time ago.", .princess)
        try await talk(princess, "On my salon, nobody hands you a mop. You'll do hair every single day, and you'll be appreciated for it.", .princess)
        try await talk(princess, "And I promise I won't call you \(max(missedCalls, 3)) times a day.", .princess)
        you.mood = .happy
        try await talk(you, "Really? Nobody's ever said that to me before.", .guy)
        try await talk(princess, "Well, get used to it, honey. You're going to shine.", .princess)
        you.mood = .worried
        let left = leftoverCredits
        leftoverCredits = 0
        if left > 0 {
            save.cash += left
            save.store()
            sound.coin()
            caption = "Edward's \(left) leftover credits go to the house: $\(left) in the salon's cash box."
            try await talk(princess, "And the \(left) credits you had left on my game? They go to the house, honey.", .princess)
        }
        caption = "She slowly walks to press the yellow button…"
        princess.walk(to: 822, speed: 30)
        try await talk(you, "That all sounds great… but why am I strapped to this chair?", .guy)
        try await wait(max(0.3, princess.moveDur - 3.6))
        try await pressButton()
        machineOnUntil = .now + 19.6
        sound.zap(true)
        you.changeToGirl(body: 8.9, face: 10)
        caption = "The machine starts turning him into a girl, starting with the feet…"
        try await wait(4)
        caption = "…up through a sparkling emerald dress…"
        try await wait(4.4)
        shoot(you.face(at: .now), zoom: 3.6, over: 0.8)
        caption = "…to thick emerald curls and emerald lipstick to match."
        try await talkOver(10.9, [
            (you, "My face! What's happening to my face?!", .guy),
            (princess, "Hold still, honey. Here come your emerald curls.", .princess),
            (you, "Is that… emerald lipstick?!", .girl)])
        sound.zap(false)
        sound.chime()
        try await wait(1)
        shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 1)
        try await wait(1)
        caption = "The transformation is complete."
        try await talk(princess, "All done, honey! Go look in the mirror.", .princess)
        you.strapped = false
        sound.clunk()
        caption = "She gets up and walks over to the mirror on the wall…"
        you.walk(to: SalonSpot.mirrorStand, speed: 90)
        try await wait(max(1.2, you.moveDur + 0.4))
        try await mirrorCloseUp()
        caption = ""
        try await talk(you, "You turned me into a girl!", .girl)
        shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 1)
        you.mood = .happy
        try await talk(princess, "Edward is gone, honey. From now on, your name is Emerald, and you're my sidekick.", .princess)
        you.name = "Emerald"
        caption = "Edward is now Emerald."
        try await talk(you, "Emerald… I love it! And no more mopping floors!", .girl)
        caption = ""
        try await talk(princess, "Our games are girls poker games, played on a table in a separate room.", .princess)
        try await talk(princess, "Each day we fly the salon somewhere new, and ask men as they come by if they want to play a girls poker game with us.", .princess)
        try await talk(princess, "If they accept, we bring them aboard. Then I surprise them by turning them into girls.", .princess)
        save.reachedSalon = true
        save.store()
        try await wait(1.5)
        afternoonPending = false
        try await nextSession()
    }

    // MARK: The boss finds Emerald

    /// Day 1: Mr. Fenwick comes looking for Edward, who hasn't answered his calls. He finds Emerald, gets mad that
    /// Edward abandoned his job, and gets a douse of perfume. Back at his salon nobody wants a hairstyle anymore
    /// because of the smell, and it puts him out of business.
    private func bossFindsEmerald() async throws {
        clearScene()
        mode = .story
        place = .backyard
        homeDaytime = true
        ship = SalonShip(x: BackyardSpot.shipX, y0: Stage.ground, y1: Stage.ground, flying: false)
        shipScale = 0.85
        shipShown = true
        boss = Self.makeBoss()
        boss.place(x: BackyardSpot.doorX)
        boss.mood = .worried
        you.visible = false
        you.place(height: 0)
        you.place(x: ship.x)
        you.mood = .happy
        people = [boss, you]
        let calls = max(missedCalls, 3)
        caption = "Day 1. Mr. Fenwick drives over to find out why Edward hasn't answered any of his \(calls) calls…"
        boss.walk(to: 330, speed: 100)
        try await wait(max(2.8, boss.moveDur))
        try await talk(boss, "Edward! why are you not returning my phone calls?", .guy)
        ship.doorOpen = true
        sound.clunk()
        you.visible = true
        you.walk(to: 520, speed: 110)
        caption = "Out of the flying salon steps Emerald."
        try await wait(max(1.4, you.moveDur))
        ship.doorOpen = false
        try await talk(boss, "Who are you? And what is that thing in Edward's yard?", .guy)
        try await talk(you, "It's me, Mr. Fenwick. I was Edward. Now I'm Emerald.", .girl)
        boss.mood = .shocked
        try await talk(boss, "Edward?! You abandoned your job! Who is going to mop my floors?", .guy)
        try await talk(boss, "You get back to the salon right now, or else!", .guy)
        try await talk(you, "You never let me do hairstyles anyway. Have this instead.", .girl)
        // Emerald gives him a douse of perfume.
        let face = boss.face(at: .now)
        let hand = CGPoint(x: you.x(at: .now) - 20, y: you.face(at: .now).y + 70)
        perfume = PerfumeBlast(cabinet: hand, nozzle: CGPoint(x: face.x + 110, y: face.y - 10), target: face,
                               t0: Date.now.addingTimeInterval(1.0), dur: 6)
        caption = "Emerald pulls out a bottle of perfume…"
        shoot(CGPoint(x: (face.x + hand.x) / 2, y: face.y + 20), zoom: 1.8, over: 0.8)
        try await wait(1.0)
        sound.perfume(true)
        caption = "Pssssht! A douse of perfume right in his face!"
        try await talkOver(5.6, [(boss, "Hey! Stop that! Ack!", .guy), (boss, "What is that smell?!", .guy)])
        sound.perfume(false)
        perfume = nil
        stinky = boss
        stinkLevel = 1
        shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 0.8)
        boss.mood = .scared
        try await talk(boss, "I smell like a flower shop exploded!", .guy)
        // Emerald gets a big laugh out of it.
        you.mood = .happy
        caption = "Emerald bursts out laughing!"
        shoot(you.face(at: .now), zoom: 1.6, over: 0.6)
        sound.laugh()
        you.say("Ha ha ha ha ha! Haaa!", for: 3.4)
        try await wait(3.6)
        shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 0.6)
        try await talk(boss, "It's not funny!", .guy)
        try await talk(you, "Bye bye, Mr. Fenwick!", .girl)
        boss.walk(to: -100, speed: 130)
        caption = "Mr. Fenwick storms back to his salon."
        try await wait(3)

        // Back at the hair salon.
        place = .hairSalon
        shipShown = false
        let clients = [makeWoman(x: HairSalonSpot.chairX[0]), makeWoman(x: HairSalonSpot.chairX[1])]
        let stylists = [makeWoman(x: HairSalonSpot.chairX[0] + 70), makeWoman(x: HairSalonSpot.chairX[1] + 70)]
        boss.place(x: HairSalonSpot.doorX)
        boss.mood = .worried
        people = clients + stylists + [boss]
        sound.clunk()
        boss.walk(to: 790, speed: 110)
        caption = "Mr. Fenwick walks into \(hairSalonName)…"
        try await wait(max(1.6, boss.moveDur))
        try await talk(boss, "All right, everybody, back to work!", .guy)
        for p in clients + stylists { p.mood = .shocked }
        try await talk(clients[0], "Ew! What is that smell?", .girl)
        try await talk(clients[1], "I am not getting my hair done in here!", .girl)
        // Before anyone leaves, the whole salon has a good laugh at him.
        boss.mood = .scared
        for p in clients + stylists { p.mood = .happy }
        caption = "Everyone in the salon bursts out laughing at Mr. Fenwick!"
        sound.laugh()
        let laughs = ["Ha ha ha ha!", "Hee hee hee!", "Ha ha! You smell like a flower shop!", "Ha ha ha! Oh, that's too funny!"]
        for (p, l) in zip(clients + stylists, laughs) { p.say(l, for: 3.4) }
        try await wait(3.6)
        try await talk(boss, "Stop laughing! It's not funny!", .guy)
        for p in clients + stylists { p.mood = .shocked }
        for (i, p) in clients.enumerated() { p.walk(to: 1120 + Double(i) * 40, speed: 150) }
        caption = "The customers run out the door…"
        try await wait(2.4)
        // The stylists tell him why Edward really left.
        try await talk(boss, "First Edward walks out on me, and now this!", .guy)
        try await talk(stylists[0], "You know why Edward left? You undervalued him! He was great with hair, and you only let him mop the floors!", .girl)
        try await talk(stylists[0], "And you were calling him way too much! \(calls) calls? Leave the poor guy alone!", .girl)
        try await talk(stylists[0], "Mr. Fenwick, you stink! I quit!", .girl)
        try await talk(stylists[1], "Me too!", .girl)
        for (i, p) in stylists.enumerated() { p.walk(to: 1120 + Double(i) * 40, speed: 150) }
        caption = "…and so do the stylists."
        try await wait(2.6)
        let walkIn = makeWoman(x: 1080)
        people.append(walkIn)
        walkIn.walk(to: 880, speed: 120)
        try await wait(1.8)
        walkIn.mood = .shocked
        try await talk(walkIn, "Phew! No thank you!", .girl)
        walkIn.walk(to: 1120, speed: 160)
        try await wait(1.4)
        hairSalonClosed = true
        sound.clunk()
        boss.mood = .worried
        caption = "No one wants hairstyles anymore because of the smell, and \(hairSalonName) goes out of business."
        try await talk(boss, "Nobody wants a hairstyle anymore. I'm out of business!", .guy)
        try await wait(1.2)
        stinky = nil
        stinkLevel = 0
        homeDaytime = false
    }

    // MARK: Nights at the salon

    func continueSalon() {
        sound.prepare()
        you = Self.makeYou(girl: true)
        run { [weak self] in try await self?.nextSession() }
    }

    func nextNight() {
        let errand = nightResult?.errandNext ?? false
        nightResult = nil
        run { [weak self] in
            guard let self else { return }
            if errand { try await self.errand() }
            try await self.nextSession()
        }
    }

    /// The afternoon game if the morning's is done, otherwise a new day's morning game.
    private func nextSession() async throws {
        if afternoonPending {
            afternoonPending = false
            session = .afternoon
            try await night(afternoon: true)
        } else {
            session = .morning
            try await night(afternoon: false)
        }
    }

    private func night(afternoon: Bool) async throws {
        if afternoon {
            tonightGame = chosenGame ?? morningGame.afternoon(day: save.night)
        } else {
            save.night += 1
            save.store()
            tonightGame = chosenGame ?? .forNight(save.night)
            morningGame = tonightGame
        }
        chosenGame = nil
        if save.night == 1 && !afternoon {
            try await bossFindsEmerald()
        }
        if !afternoon {
            venue = chosenVenue ?? Venue.forNight(save.night)
            chosenVenue = nil
        }
        let when = "Day \(save.night), \(session.name)."
        clearScene()
        mode = .story
        place = .venue
        shipScale = 0.8
        shipShown = true
        // You or the Princess stands outside the salon door to invite the passersby.
        let host = Bool.random() ? you : princess
        host.mood = .happy
        host.reachTo = nil
        host.place(height: 0)
        if afternoon {
            // The salon is still parked from the morning.
            ship = SalonShip(x: 840, y0: Stage.ground, y1: Stage.ground, flying: false)
            host.visible = true
            host.place(x: 735)
            people = [host]
        } else {
            // The flying salon travels to tonight's venue and lands in the last spot.
            ship = SalonShip(x: 840, y0: -320, y1: -320)
            ship.move(to: Stage.ground, over: 3.5)
            sound.hum(true)
            caption = "\(when) The flying salon lands \(venue.whereAt)…"
            try await wait(3.7)
            ship.flying = false
            sound.hum(false)
            sound.clunk()
            try await wait(0.6)
            ship.doorOpen = true
            host.visible = true
            host.place(x: ship.x)
            people = [host]
            host.walk(to: 735, speed: 120)
            try await wait(1.0)
            ship.doorOpen = false
        }
        caption = "\(when) The Princess's salon is open \(venue.whereAt). "
            + (host === you ? "Emerald stands outside to invite players…" : "Lavender, the Princess of Poker, stands outside to invite players…")
        try await wait(3.2)

        var newcomers: [Person] = []
        let passers = 6 + (save.has(.champagne) ? 2 : 0)
        let acceptance = 0.55 + (save.has(.neonSign) ? 0.15 : 0)
        // Up to three passersby join each game; at least one always does.
        let fun = tonightGame.isForFun
        let seats = tonightGame.newcomerSeats, need = fun ? seats : 1
        for n in 0..<passers where newcomers.count < seats {
            people.removeAll { !$0.visible || ($0.x1 > 1050 && !$0.isWalking(at: .now)) }
            // Some day a kid's brother turns up wanting his own turn; otherwise a man or a boy comes along on his own.
            if n == 0, let b = brotherTurnsUp() {
                let p = b.person
                p.place(x: -80)
                people.append(p)
                p.walk(to: 620, speed: 130)
                caption = "Here comes a boy named \(p.name)… \(b.record.sibling)'s brother!"
                try await wait(5.4)
                try await talk(host, "Well, hi there! Aren't you \(b.record.siblingGirl)'s brother? I mean… \(b.record.sibling)'s brother?", voice(for: host))
                try await talk(p, "Yes! \(b.record.sibling) told me all about it. Now it's my turn! Can I play \(tonightGame.pitch) and be a girl too? Please?", .boy)
                try await talk(host, "Of course you can, sweetie! Come right in.", voice(for: host))
                ship.doorOpen = true
                sound.clunk()
                caption = "\(p.name) finally gets his chance — and steps into the salon!"
                p.walk(to: ship.x, speed: 150)
                try await wait(2.0)
                p.visible = false
                ship.doorOpen = false
                sound.clunk()
                newcomers.append(p)
                try await wait(0.8)
                continue
            }
            let kid = Double.random(in: 0..<1) < 0.35
            let p = makePasserby(kid: kid, taken: Set(newcomers.map(\.wasName)))
            p.place(x: -80)
            people.append(p)
            p.walk(to: 620, speed: 130)
            caption = kid ? "Here comes a boy named \(p.name)." : "Here comes \(p.name)."
            try await wait(5.4)
            try await talk(host, kid ? "Hi there, sweetie! Want to play \(tonightGame.pitch) with us?"
                                     : "Hey there, handsome! Want to play \(tonightGame.pitch) with us?", voice(for: host))
            let last = passers - n <= need - newcomers.count
            if last || Double.random(in: 0..<1) < acceptance {
                let game = tonightGame.name
                let yes = fun
                    ? (kid ? ["Cool! I love \(game.lowercased())!", "\(game)? Awesome!", "Sure, I'll play!"]
                           : ["Sure, why not!", "\(game)? Count me in!", "I haven't played \(game.lowercased()) in years!", "Deal me in!"])
                    : (kid ? ["Cool! Can I really play?", "\(tonightGame == .royalMatch ? tonightGame.name : "Poker")? Awesome!", "Sure, I'll play!"]
                           : ["Sure, why not!", "\(tonightGame == .royalMatch ? tonightGame.name : "A poker game")? Count me in!", "I'm feeling lucky today!", "Deal me in!"])
                try await talk(p, yes.randomElement()!, voice(for: p))
                ship.doorOpen = true
                sound.clunk()
                caption = "\(p.name) accepts — and steps into the salon!"
                p.walk(to: ship.x, speed: 130)
                try await wait(2.0)
                p.visible = false
                ship.doorOpen = false
                sound.clunk()
                newcomers.append(p)
                try await wait(0.8)
            } else {
                try await talk(p, (kid ? ["No thanks! I have to get home to my mom.", "Uh… no thanks!", fun ? "My mom's waiting for me!" : "My mom says no poker!"]
                                       : ["No thanks!", "Not today, lady.", "Uh… I'm good.", "I've got to get home."]).randomElement()!, voice(for: p))
                p.walk(to: 1120 + Double.random(in: 0...60), speed: 150)
                caption = "\(p.name) walks on by."
                try await wait(2.4)
            }
        }
        // The host heads inside for the adjustment.
        ship.doorOpen = true
        host.walk(to: ship.x, speed: 130)
        try await wait(1.0)
        host.visible = false
        ship.doorOpen = false
        sound.clunk()
        try await wait(0.6)
        tonight = newcomers
        try await adjustment(newcomers)
    }

    /// Close-up on the girl under the wall mirror: her face and her reflection side by side.
    private func mirrorCloseUp(_ mirror: CGPoint = CGPoint(x: SalonSpot.mirrorX + 90, y: SalonSpot.mirrorY)) async throws {
        shoot(CGPoint(x: mirror.x, y: mirror.y + 50), zoom: 2.1, over: 0.8)
        try await wait(1.0)
    }

    /// Grown-ups change back from girls to men over 30 seconds (it can be fast-forwarded), head first, feet last.
    private func changeBack(_ group: [Person]) async throws {
        guard !group.isEmpty else { return }
        caption = "…then the transformation starts to wear off!"
        sound.chime()
        for p in group {
            p.mood = .shocked
            p.change(toGirl: false, over: 30)
        }
        let faces = group.map { $0.face(at: .now) }
        let minX = faces.map(\.x).min()!, maxX = faces.map(\.x).max()!
        shoot(CGPoint(x: (minX + maxX) / 2, y: faces.map(\.y).reduce(0, +) / Double(faces.count)),
              zoom: min(3.2, Stage.W / (maxX - minX + 260)), over: 1.2)
        canFastForward = true
        fastForwardAsked = false
        let start = Date.now
        let a = group[0], b = group.count > 1 ? group[1] : group[0]
        var lines: [(Double, Person, String)] = [
            (1, a, "Whoa — something's happening to me!"), (6, b, "My curls are disappearing!"),
            (11, a, "My lipstick is fading away!"), (17, b, "The dress is turning back into my clothes!"),
            (23, a, "My feet are tingling!")]
        var zoomedOut = false
        while group.contains(where: { $0.girlness(at: .now) > 0 }) {
            let elapsed = Date.now.timeIntervalSince(start)
            if fastForwardAsked {
                fastForwardAsked = false
                canFastForward = false
                lines.removeAll()
                for p in group { p.change(toGirl: false, over: 4) }
            }
            if !zoomedOut && (elapsed > 12 || !canFastForward) {
                zoomedOut = true
                for p in group { p.mood = .worried }
                shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 1.5)
            }
            if let l = lines.first, elapsed >= l.0 {
                lines.removeFirst()
                say(l.1, l.2, voice(for: l.1))
            }
            let left = Int((group.map { $0.girlness(at: .now) }.max()! * 30).rounded(.up))
            caption = "The transformation is wearing off… 0:" + String(format: "%02d", left) + " to go."
            try await wait(0.25)
        }
        canFastForward = false
        for p in group {
            p.name = p.wasName
            p.mood = .happy
        }
        sound.chime()
        caption = group.count == 1 ? "\(a.wasName) is a man again!" : group.map(\.wasName).joined(separator: " and ") + " are men again!"
        try await wait(1.6)
    }

    /// After a game the grown-ups step out of the salon still girls, change back over 30 seconds, then head home.
    private func grownUpsHeadOut(_ adults: [Person]) async throws {
        clearScene()
        mode = .story
        place = .venue
        ship = SalonShip(x: 840, y0: Stage.ground, y1: Stage.ground, flying: false)
        shipScale = 0.8
        shipShown = true
        ship.doorOpen = true
        sound.clunk()
        for (i, p) in adults.enumerated() {
            p.visible = true
            p.opacity = 1
            p.strapped = false
            p.mood = .happy
            p.place(height: 0)
            p.place(x: ship.x - Double(i) * 20)
            p.walk(to: 600 - Double(i) * 130, speed: 120)
        }
        people = adults
        caption = "The game is over. " + adults.map(\.name).joined(separator: ", ") + (adults.count == 1 ? " steps" : " step")
            + " out of the salon — still " + (adults.count == 1 ? "a girl…" : "girls…")
        try await wait(3.6)
        ship.doorOpen = false
        sound.clunk()
        try await changeBack(adults)
        let done = ["I'm me again!", "Wait till I tell the guys about this.", "That was the strangest card game of my life.", "Same time tomorrow?"]
        for (p, line) in zip(adults, done.shuffled()) { try await talk(p, line, .guy) }
        for (i, p) in adults.enumerated() { p.walk(to: -120 - Double(i) * 60, speed: 130) }
        caption = adults.count == 1 ? "He heads home." : "They head home."
        try await wait(3.4)
    }

    /// Runs lines of dialogue during a fixed stretch of time (the face morph), then waits out the rest.
    private func talkOver(_ total: Double, _ lines: [(Person, String, Voice)]) async throws {
        let start = Date.now
        try await wait(0.6)
        for (p, text, v) in lines {
            let left = total - Date.now.timeIntervalSince(start)
            if left < 2.2 { break }
            try await wait(min(say(p, text, v), left))
        }
        let left = total - Date.now.timeIntervalSince(start)
        if left > 0 { try await wait(left) }
    }

    private func makeCoworker(taken: Set<String>) -> Person {
        let p = makePasserby(kid: false, taken: taken)
        p.guy = GuyLook(hair: p.guy.hair, shirt: Color(red: 0.8, green: 0.05, blue: 0.1), pants: Color(red: 0.76, green: 0.66, blue: 0.48), nameTag: true)
        return p
    }

    /// The summary line for a kid who went home: the perfume for Mom, the change back, and the Princess's gadget.
    func homeNote(for wasName: String) -> String {
        "brought Mom a bottle of princess perfume, and changed back into \(wasName) an hour later."
            + " Kept the Princess's gadget to turn into a girl any time."
    }

    /// A boy goes home to his mother and brother still a girl, with princess perfume for Mom from the Princess.
    /// His brother is there too. An hour later the change wears off over 30 seconds,
    /// and then he shows off the Princess's gadget that turns him into a girl any time he wants.
    private func kidGoesHome(_ kid: Person) async throws {
        clearScene()
        mode = .story
        place = .home
        // After a morning game he's home before lunch; after an afternoon game it's evening.
        homeDaytime = session == .morning
        let arrive = homeDaytime ? 11.5 * 60 : 21.0 * 60
        clockBase = arrive
        clockT0 = nil
        let mom = makeMom(for: kid, x: 700)
        let brother = makeBrother(for: kid, x: 860)
        kid.visible = true
        kid.opacity = 1
        kid.strapped = false
        kid.mood = .happy
        kid.place(height: 0)
        kid.place(x: 80)
        people = [mom, brother, kid]
        caption = "\(kid.name) heads home to Mom — still a girl."
        kid.walk(to: 420, speed: 120)
        try await wait(3.2)
        mom.mood = .shocked
        mom.handsToFace = true
        brother.mood = .shocked
        try await talk(mom, "Aaah! Who are you?! Where is my son?", .girl)
        try await talk(kid, "Mom, it's me, \(kid.wasName)! The Princess of Poker turned me into a girl!", .kidGirl)
        try await talk(mom, "You smell like a girl.", .girl)
        try await talk(mom, "Oh no! My baby! What did they do to you?", .girl)
        mom.handsToFace = false
        mom.mood = .worried
        // The Princess's present for Mom.
        kid.reachTo = mom.face(at: .now)
        sound.chime()
        caption = "\(kid.name) hands Mom a pink bottle of princess perfume."
        try await talk(kid, "Don't worry, Mom! Look — the Princess of Poker sent you a present. Real princess perfume!", .kidGirl)
        kid.reachTo = nil
        sound.perfume(true)
        caption = "Pssht! Mom tries a little on her wrist…"
        try await wait(1.2)
        sound.perfume(false)
        mom.mood = .happy
        try await talk(mom, "Ooh… that smells heavenly! Well… I suppose she can't be all bad.", .girl)
        try await talk(brother, ["\(kid.wasName)?! You're wearing a dress!", "No way! My brother's a girl now!",
                                 "Ha! Look at your hair, \(kid.wasName)!"].randomElement()!, .boy)
        brother.mood = .happy
        try await talk(kid, "It's actually kind of fun, \(brother.wasName).", .kidGirl)
        try await talk(brother, "Just don't make me wear a dress!", .boy)

        let family = [kid]
        rememberBrother(brother, of: kid)
        caption = "One hour later…"
        try await wait(2.4)
        clockBase = arrive + 60
        caption = "…the transformation starts to disappear!"
        let changeStart = clockBase
        sound.chime()
        for p in family {
            p.mood = .shocked
            p.change(toGirl: false, over: 30)
        }
        clockT0 = .now
        clockRate = 5.0 / 30
        shoot(kid.face(at: .now), zoom: 3.2, over: 1.2)
        canFastForward = true
        fastForwardAsked = false
        let start = Date.now
        var lines: [(Double, Person, String, Voice)] = [
            (1, mom, "Something's happening to you!", .girl), (5, kid, "My face feels funny!", .kidGirl),
            (10, mom, "Your hair… it's going back!", .girl), (15, kid, "Is it working, Mom?", .boy),
            (20, mom, "Almost there, sweetheart. Hold still!", .girl), (25, kid, "My feet are tingling!", .boy)]
        var zoomedOut = false
        while family.contains(where: { $0.girlness(at: .now) > 0 }) {
            let elapsed = Date.now.timeIntervalSince(start)
            if fastForwardAsked {
                fastForwardAsked = false
                canFastForward = false
                lines.removeAll()
                for p in family { p.change(toGirl: false, over: 4) }
                clockBase = clockMinutes(at: .now)
                clockT0 = .now
                clockRate = max(0, changeStart + 5 - clockBase) / 4
            }
            if !zoomedOut && (elapsed > 12 || !canFastForward) {
                zoomedOut = true
                for p in family { p.mood = .worried }
                shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 1.5)
            }
            if let l = lines.first, elapsed >= l.0 {
                lines.removeFirst()
                say(l.1, l.2, l.3)
            }
            let left = Int((family.map { $0.girlness(at: .now) }.max()! * 30).rounded(.up))
            caption = "The transformation is wearing off… \(left / 60):" + String(format: "%02d", left % 60) + " to go."
            try await wait(0.25)
        }
        canFastForward = false
        clockBase = changeStart + 5
        clockT0 = nil
        for p in family {
            p.name = p.wasName
            p.mood = .happy
        }
        mom.mood = .happy
        sound.chime()
        caption = "The reversal is complete — \(kid.wasName) is a boy again!"
        try await talk(mom, "Oh, thank goodness! My little boy is back!", .girl)
        try await talk(kid, "I'm me again!", .boy)
        try await talk(mom, "Now go take a shower and wash that perfume off.", .girl)

        // The Princess's gadget: a girl again any time he wants.
        let girlName = kid.girlName
        try await talk(kid, "Wait, Mom — the Princess gave me something else too. Watch this!", .boy)
        caption = "\(kid.wasName) presses the sparkly pink button on the Princess's gadget…"
        sound.zap(true)
        kid.mood = .shocked
        kid.change(toGirl: true, over: 4)
        try await wait(4.3)
        sound.zap(false)
        sound.chime()
        kid.name = girlName
        kid.mood = .happy
        mom.mood = .shocked
        caption = "Zing! \(kid.wasName) is \(girlName) again!"
        try await talk(kid, "See? I can be a girl any time I want!", .kidGirl)
        try await talk(mom, "Oh my goodness. That Princess…", .girl)
        try await talk(brother, "Whoa! Okay, that's pretty cool.", .boy)
        caption = "One more press of the button…"
        sound.zap(true)
        kid.change(toGirl: false, over: 4)
        try await wait(4.3)
        sound.zap(false)
        sound.chime()
        kid.name = kid.wasName
        mom.mood = .happy
        try await talk(kid, "…and back again. Don't worry, Mom — I'll only use it on weekends.", .boy)
        try await talk(mom, "Shower. Now.", .girl)
        try await wait(1)
    }

    /// The kid's brother: a boy with the same skin, and a girl's name waiting if he's changed.
    private func makeBrother(for kid: Person, x: Double) -> Person {
        let names = Self.boyNames.filter { $0.0 != kid.wasName }.randomElement()!
        let hair = GirlLook.hairColors.randomElement()!
        let b = Person(names.0, height: Double.random(in: 128...150), kid: true, skin: kid.skin,
                       guy: GuyLook(hair: kid.guy.hair, shirt: Self.shirts.randomElement()!, pants: Self.pants.randomElement()!),
                       girl: .changed(hair: hair.1, lips: GirlLook.lipColors.randomElement()!), isGirl: false, x: x)
        b.wasName = names.0
        b.hairName = hair.0
        b.girlName = names.1
        return b
    }

    /// Remembers a kid's brother so he can turn up on a later day wanting to play.
    private func rememberBrother(_ brother: Person, of kid: Person) {
        var list = save.brothers ?? []
        list.append(BrotherRecord(name: brother.wasName, girlName: brother.girlName, sibling: kid.wasName, siblingGirl: kid.girlName,
                                  skin: Self.skins.firstIndex(of: brother.skin) ?? 0,
                                  hair: Self.naturalHair.firstIndex(of: brother.guy.hair) ?? 0, day: save.night))
        save.brothers = list
        save.store()
    }

    /// On a day after he was met, a waiting brother sometimes turns up first in line (about one game in three).
    private func brotherTurnsUp() -> (person: Person, record: BrotherRecord)? {
        var list = save.brothers ?? []
        guard let i = list.indices.first(where: { list[$0].day < save.night }), Double.random(in: 0..<1) < 0.35 else { return nil }
        let r = list.remove(at: i)
        save.brothers = list
        save.store()
        let hair = GirlLook.hairColors.randomElement()!
        let p = Person(r.name, height: Double.random(in: 128...150), kid: true, skin: Self.skins[min(r.skin, Self.skins.count - 1)],
                       guy: GuyLook(hair: Self.naturalHair[min(r.hair, Self.naturalHair.count - 1)], shirt: Self.shirts.randomElement()!,
                                    pants: Self.pants.randomElement()!),
                       girl: .changed(hair: hair.1, lips: GirlLook.lipColors.randomElement()!), isGirl: false, x: -100)
        p.wasName = r.name
        p.hairName = hair.0
        p.girlName = r.girlName
        return (p, r)
    }

    private func makeMom(for kid: Person, x: Double) -> Person {
        Person("Mom", height: 194, skin: kid.skin, guy: GuyLook(hair: .brown, shirt: .gray, pants: .gray),
               girl: GirlLook(hair: Self.naturalHair.randomElement()!, lips: Color(red: 0.8, green: 0.1, blue: 0.2),
                              dress: Color(red: 0.2, green: 0.45, blue: 0.75), dressHi: Color(red: 0.6, green: 0.8, blue: 1)),
               isGirl: true, x: x)
    }

    /// Lean in from the right (or the left with `left`) and kiss `p` on that cheek, then step back to `home`.
    private func kissCheek(_ kisser: Person, _ p: Person, back home: Double, left: Bool = false) async throws {
        let stance = kisser.kissStance(for: p.cheek(at: .now, left: left), fromLeft: left)
        kisser.walk(to: stance.x, speed: 120)
        try await wait(max(0.4, kisser.moveDur))
        shoot(p.face(at: .now), zoom: 2.6, over: 0.6)
        try await wait(0.7)
        kisser.lean(to: stance.angle, over: 0.7)
        kisser.float(to: stance.rise, over: 0.7)
        try await wait(0.8)
        if left { p.kissMarkLeft = kisser.girl.lips } else { p.kissMark = kisser.girl.lips }
        p.mood = .shocked
        sound.chime()
        try await wait(1.1)
        kisser.lean(to: 0, over: 0.6)
        kisser.float(to: 0, over: 0.6)
        try await wait(0.9)
        p.mood = .happy
        shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 0.6)
        kisser.walk(to: home, speed: 120)
        try await wait(max(0.6, kisser.moveDur))
    }

    /// Wait for the player to pick one of the options shown under the stage.
    private func ask(_ prompt: String, _ options: [String]) async throws -> Int {
        storyChoiceAnswer = nil
        storyChoice = StoryChoice(prompt: prompt, options: options)
        while storyChoiceAnswer == nil { try await wait(0.2) }
        storyChoice = nil
        return storyChoiceAnswer ?? 0
    }

    func choose(_ i: Int) { storyChoiceAnswer = i }

    private func adjustment(_ newcomers: [Person]) async throws {
        clearScene()
        place = .salon
        you.place(x: 60)
        you.visible = true
        you.mood = .happy
        princess.place(x: 822)
        princess.visible = true
        princess.reachTo = nil
        for (i, p) in newcomers.enumerated() {
            p.visible = true
            p.place(height: 0)
            p.place(x: SalonSpot.chairX[i])
            p.mood = .worried
            p.strapped = true
        }
        people = newcomers + [you, princess]
        sound.clunk()
        caption = "The new players are strapped into the salon chairs."
        try await wait(1.6)
        // The change is a surprise: she doesn't tell them what the machine does.
        try await talk(princess, "Welcome, " + (newcomers.count == 1 ? "honey" : "everybody") + "! This is \(tonightGame.pitch). "
                       + "Sit back and relax. I have a little surprise for " + (newcomers.count == 1 ? "you" : "all of you") + " before we play.", .princess)
        // Each of them answers — no two alike.
        var menSay = ["A surprise? What kind of surprise?", "Uh… what are the straps for?", "Is this part of the game?",
                      "Okay… I guess?", "I just wanted to play cards!", "What's that button do?"]
        var boysSay = ["A surprise? Cool!", "Why do I have to be strapped in?", "Is it a prize?", "Can't I just play cards?"]
        for p in newcomers {
            var pool = p.isKid ? boysSay : menSay
            let line = pool.remove(at: Int.random(in: 0..<pool.count))
            if p.isKid { boysSay = pool } else { menSay = pool }
            try await talk(p, line, voice(for: p))
        }
        try await pressButton()
        // Each of them reacts three times: as it starts at the feet, in the middle, and as it reaches the face.
        // The change runs long enough for every newcomer to get a word in at each stage.
        let n = Double(newcomers.count)
        let body = 3.2 + 5 * n, face = max(10, 3.4 + 2.9 * n)
        machineOnUntil = .now + body + face + 0.8
        sound.zap(true)
        for p in newcomers { p.changeToGirl(body: body, face: face) }
        caption = "Starting with the feet, the machine turns " + (newcomers.count == 1 ? "him into a girl…" : "them into girls…")
        for p in newcomers { p.mood = .shocked }
        let zapStart = Date.now
        try await talk(princess, "Surprise!", .princess)
        func pick(_ men: [String], _ boys: [String]) -> [(Person, String, Voice)] {
            var men = men.shuffled(), boys = boys.shuffled()
            return newcomers.map { p in (p, p.isKid ? boys.removeFirst() : men.removeFirst(), p.isKid ? Voice.boy : .guy) }
        }
        let starts = pick(["Hey! What's that humming?", "Whoa! My feet are tingling!", "What's going on down there?!",
                           "Hey! My shoes are changing!", "What did you just do?!", "Something's crawling up my legs!",
                           "My work boots! Where'd my work boots go?!", "Why are my toenails pink?!", "Is this chair plugged in?!",
                           "Lady, I just came in for a card game!", "My socks are gone! Who took my socks?!", "That's a lot of sparkles for a poker game!",
                           "Hey, my ankles are glowing!", "I knew those straps were a bad sign!"],
                          ["Whoa! My feet feel funny!", "Hey! My sneakers are changing!", "What's that buzzing?!", "It tickles!",
                           "My toes are all glittery!", "Is this a ride? Cool!", "Hey! Where'd my shoelaces go?", "Make it stop! No, wait, it's kinda fun!"])
        let middles = pick(["Is this a dress?! Where are my pants?!", "Are those… high heels?!", "My legs are all smooth!",
                            "Why am I sparkling?!", "Somebody call my wife!", "This is not the surprise I wanted!",
                            "My wallet was in those pants!", "I've got a bowling league tonight!", "Is that a bow?! Why is there a bow?!",
                            "This dress actually fits… that's the scary part!", "My buddies are never gonna believe this!",
                            "My hairy legs! They're gone!", "Ruffles?! I'm wearing ruffles!", "I want to speak to the manager!"],
                           ["Hey! I'm wearing a dress!", "Mom's gonna kill me!", "It's all sparkly!", "Are those girl shoes?!",
                            "My baseball shirt turned into a dress!", "It's so twirly!", "My brother's gonna laugh at me!", "Is this permanent?!"])
        try await talkOver(body * 0.5 - Date.now.timeIntervalSince(zapStart), starts)
        caption = "…sparkling dresses, then thick curly hair and lipstick…"
        for p in newcomers { p.mood = .scared }
        try await talkOver(body - Date.now.timeIntervalSince(zapStart), middles)
        // Close-up on the faces as they morph from guy to girl.
        for p in newcomers { p.mood = .shocked }
        let faces = newcomers.map { $0.face(at: .now) }
        let midX = (faces.map(\.x).min()! + faces.map(\.x).max()!) / 2
        let midY = faces.map(\.y).reduce(0, +) / Double(faces.count)
        let spread = faces.map(\.x).max()! - faces.map(\.x).min()!
        shoot(CGPoint(x: midX, y: midY), zoom: min(3.6, Stage.W / (spread + 260)), over: 0.8)
        var faceLines = pick(["Hey! What's happening to my face?!", "My hair… it's all curly!", "Is that… lipstick?!",
                              "My eyelashes are getting longer!", "My face feels so soft!", "My mustache! Where's my mustache?!",
                              "My beard! I spent years on that beard!", "Why do my lips taste like strawberries?!",
                              "My hair's growing down my back!", "My voice! What happened to my voice?!", "I haven't had hair this thick since high school!",
                              "My stubble's gone! I'm so smooth!"],
                             ["My face feels all tingly!", "I'm growing curls!", "Is that lipstick?!", "My freckles are sparkly!",
                              "My hair's getting so long!", "My lips feel all sticky!", "My voice sounds funny!", "Do I have eyelashes now?!"])
            .map { ($0.0, $0.1, voice(for: $0.0)) }
        faceLines.insert((princess, ["Don't fight it, girls. Every girl at my table needs a pretty face.",
                                     "Ooh, those curls are coming in beautifully, honey!",
                                     "Hold still, sweetie. Lipstick is the hardest part.",
                                     "You're going to look gorgeous at my table!",
                                     "Trust me, honey, you'll thank me after the first hand."].randomElement()!, .princess), at: 1)
        try await talkOver(face + 0.9, faceLines)
        sound.zap(false)
        sound.chime()
        for p in newcomers { p.mood = .shocked }
        try await wait(0.6)
        shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 1)
        try await wait(1)
        for p in newcomers { p.name = p.girlName }
        caption = newcomers.map { "\($0.wasName) is now \($0.name), with \($0.hairName) curls" }.joined(separator: " · ")
        try await wait(2.2)
        // The retractable mirror comes down from the ceiling and the new girls line up under it to look all at once.
        try await talk(princess, newcomers.count == 1 ? "All done, honey! Come stand under the mirror." : "All done, girls! Line up under the mirror.", .princess)
        let spots = newcomers.count == 1 ? [SalonSpot.lineUp[1]] : newcomers.count == 2 ? [SalonSpot.lineUp[0] + 50, SalonSpot.lineUp[2] - 50] : SalonSpot.lineUp
        for (p, x) in zip(newcomers, spots) {
            p.strapped = false
            p.walk(to: x, speed: 110)
        }
        sound.clunk()
        caption = "The straps pop open and the new girls line up side by side…"
        try await wait(max(1.0, (newcomers.map(\.moveDur).max() ?? 0) + 0.3))
        retractMirror = RetractMirror(from: 0, to: 1, t0: .now, dur: 2.4)
        sound.hum(true)
        caption = "…as a wide mirror lowers from the ceiling!"
        try await wait(2.5)
        sound.hum(false)
        sound.chime()
        let glass = SalonSpot.retractRect
        shoot(CGPoint(x: 500, y: glass.midY + 95), zoom: 1.55, over: 0.8)
        try await wait(1.0)
        caption = "They all look in the mirror at once…"
        var manSees = ["I'm a girl!", "Look at all this hair!", "Is that lipstick?", "What happened to my clothes?", "Look at us!"]
        var kidSees = ["I'm a girl now!", "Look at my curly hair!", "Wait till Mom sees this!"]
        for p in newcomers {
            var pool = p.isKid ? kidSees : manSees
            var line = pool.remove(at: Int.random(in: 0..<pool.count))
            if line == "Look at all this hair!" { line = "Look at all this \(p.hairName) hair!" }
            if p.isKid { kidSees = pool } else { manSees = pool }
            p.handsToFace = true
            try await talk(p, line, voice(for: p))
            p.handsToFace = false
            p.mood = .happy
        }
        try await wait(0.6)
        shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 0.8)
        retractMirror = RetractMirror(from: 1, to: 0, t0: .now, dur: 2.0)
        sound.hum(true)
        caption = "The mirror rises back into the ceiling…"
        try await wait(2.1)
        sound.hum(false)
        // Then gold arms come down from the ceiling and give each of them a spray of perfume.
        caption = "…and gold arms come down from the ceiling, each holding a perfume bottle!"
        let start = Date.now.addingTimeInterval(1.4)
        sprays = newcomers.map { p in
            let face = p.face(at: .now)
            let nozzle = CGPoint(x: face.x + 85, y: face.y - 28)
            return PerfumeBlast(cabinet: CGPoint(x: nozzle.x + 18, y: 30), nozzle: nozzle, target: face, t0: start, dur: 5)
        }
        for p in newcomers { p.mood = .shocked }
        try await wait(1.4)
        sound.perfume(true)
        caption = "Pssssht! A spray of perfume for every new girl!"
        try await wait(2.6)
        caption = "They smell like a flower garden!"
        try await wait(2.4)
        sound.perfume(false)
        try await wait(0.4)
        sprays = []
        for p in newcomers { p.mood = .happy }
        let sniffer = newcomers.randomElement()!
        try await talk(sniffer, "Ooh, I smell like a girl.", voice(for: sniffer))
        caption = ""
        try await talk(princess, tonightGame.isForFun
                       ? "Now, to the card room, girls! This \(session.name)'s game is \(tonightGame.name) — just for fun, no money on the table."
                       : "Now, to the \(tonightGame == .royalMatch ? "card" : "poker") room, girls! This \(session.name)'s game is \(tonightGame.name). Every buy-in is fifty dollars.", .princess)
        tonightWild = .none
        if tonightGame.offersWild {
            caption = "Emerald gets to choose the wild cards."
            let k = try await ask("Wild cards for \(tonightGame.name)?", WildOption.allCases.map(\.name))
            tonightWild = WildOption(rawValue: k) ?? .none
            caption = ""
            try await talk(princess, tonightWild == .none ? "No wild cards. A straight game it is, girls!"
                           : tonightWild == .joker ? "One wild joker in the deck, girls!" : "Deuces are wild, girls!", .princess)
        }
        try await wait(0.8)
        startTable(newcomers)
    }

    private func startTable(_ newcomers: [Person]) {
        if tonightGame == .frenchTarot {
            startTarot(newcomers)
            return
        }
        if tonightGame.isTrickTaking {
            startTricks(newcomers)
            return
        }
        switch tonightGame {
        case .royalMatch:
            startBlackjack(newcomers)
            return
        case .paigow:
            startPaiGow(newcomers)
            return
        case .threeCard, .letItRide, .mississippiStud, .ultimateTexas, .redDog, .crazy4:
            startBanked(newcomers)
            return
        default: break
        }
        var seats = [HoldemTable.Seat(id: 0, name: "Emerald", wasName: "Edward", skin: you.skin, look: you.girl, isHuman: true, stack: HoldemTable.buyIn)]
        for (i, p) in newcomers.enumerated() {
            seats.append(HoldemTable.Seat(id: i + 1, name: p.name, wasName: p.wasName, skin: p.skin, look: p.girl, isHuman: false,
                                          stack: HoldemTable.buyIn, isKid: p.isKid, aggression: Double.random(in: 0.2...0.85)))
        }
        seats.append(HoldemTable.Seat(id: seats.count, name: "Princess", wasName: "Princess", skin: princess.skin, look: princess.girl,
                                      isHuman: false, stack: HoldemTable.buyIn, isPrincess: true, aggression: 0.55))
        let t = HoldemTable(seats: seats, sound: sound, pace: save.has(.shuffler) ? 1.6 : 1, looseness: save.has(.snackBar) ? 1 : 0,
                            game: tonightGame, wild: tonightWild)
        t.onFinished = { [weak self] in self?.finishNight() }
        table = t
        clearScene()
        mode = .holdem
        tableTask = Task { await t.run() }
    }

    /// Blackjack: you choose to play a seat or be the house; whoever isn't the house plays against her hand.
    private func startBlackjack(_ newcomers: [Person]) {
        var players = [BlackjackTable.Player(id: 0, name: "Emerald", wasName: "Edward", skin: you.skin, look: you.girl, isHuman: true)]
        for (i, p) in newcomers.enumerated() {
            players.append(BlackjackTable.Player(id: i + 1, name: p.name, wasName: p.wasName, skin: p.skin, look: p.girl, isKid: p.isKid,
                                                 aggression: Double.random(in: 0.2...0.85)))
        }
        players.append(BlackjackTable.Player(id: players.count, name: "Princess", wasName: "Princess", skin: princess.skin, look: princess.girl,
                                             isPrincess: true, aggression: 0.55))
        let t = BlackjackTable(players: players, sound: sound, pace: save.has(.shuffler) ? 1.6 : 1)
        t.onFinished = { [weak self] in
            guard let self, let t = self.blackjack else { return }
            self.blackjack = nil
            self.finishMoneyGame(departures: t.departures, yourWinnings: t.yourWinnings, princessWinnings: t.princessWinnings, yourStack: t.human.stack)
        }
        blackjack = t
        clearScene()
        mode = .blackjack
        tableTask = Task { await t.run() }
    }

    /// Pai gow poker: the Princess banks; you and the newcomers set seven cards against hers.
    private func startPaiGow(_ newcomers: [Person]) {
        var players = [PaiGowTable.Player(id: 0, name: "Emerald", wasName: "Edward", skin: you.skin, look: you.girl, isHuman: true)]
        for (i, p) in newcomers.enumerated() {
            players.append(PaiGowTable.Player(id: i + 1, name: p.name, wasName: p.wasName, skin: p.skin, look: p.girl, isKid: p.isKid,
                                              aggression: Double.random(in: 0.2...0.85)))
        }
        players.append(PaiGowTable.Player(id: players.count, name: "Princess", wasName: "Princess", skin: princess.skin, look: princess.girl,
                                          isPrincess: true))
        let t = PaiGowTable(players: players, sound: sound, pace: save.has(.shuffler) ? 1.6 : 1, wild: tonightWild)
        t.onFinished = { [weak self] in
            guard let self, let t = self.paigow else { return }
            self.paigow = nil
            self.finishMoneyGame(departures: t.departures, yourWinnings: t.yourWinnings, princessWinnings: t.princessWinnings, yourStack: t.human.stack)
        }
        paigow = t
        clearScene()
        mode = .paigow
        tableTask = Task { await t.run() }
    }

    /// Three card poker, let it ride or red dog: the Princess banks; you and the newcomers bet against the house.
    private func startBanked(_ newcomers: [Person]) {
        var players = [BankedTable.Player(id: 0, name: "Emerald", wasName: "Edward", skin: you.skin, look: you.girl, isHuman: true)]
        for (i, p) in newcomers.enumerated() {
            players.append(BankedTable.Player(id: i + 1, name: p.name, wasName: p.wasName, skin: p.skin, look: p.girl, isKid: p.isKid,
                                              aggression: Double.random(in: 0.2...0.85)))
        }
        players.append(BankedTable.Player(id: players.count, name: "Princess", wasName: "Princess", skin: princess.skin, look: princess.girl,
                                          isPrincess: true))
        let t = BankedTable(game: tonightGame, players: players, sound: sound, pace: save.has(.shuffler) ? 1.6 : 1, wild: tonightWild)
        t.onFinished = { [weak self] in
            guard let self, let t = self.banked else { return }
            self.banked = nil
            self.finishMoneyGame(departures: t.departures, yourWinnings: t.yourWinnings, princessWinnings: t.princessWinnings, yourStack: t.human.stack)
        }
        banked = t
        clearScene()
        mode = .banked
        tableTask = Task { await t.run() }
    }

    /// A trick-taking game: Emerald across from the Princess, a newcomer on each side (99: one newcomer on the left). Nobody bets.
    private func startTricks(_ newcomers: [Person]) {
        let seat = { (i: Int, p: Person) in
            TrickTable.Player(id: i, name: p.name, wasName: p.wasName, skin: p.skin, look: p.girl, isKid: p.isKid)
        }
        var players = [TrickTable.Player(id: 0, name: "Emerald", wasName: "Edward", skin: you.skin, look: you.girl, isHuman: true)]
        players.append(seat(1, newcomers[0]))
        players.append(TrickTable.Player(id: 2, name: "Princess", wasName: "Princess", skin: princess.skin, look: princess.girl, isPrincess: true))
        if tonightGame.trickSeats == 4 {
            players.append(seat(3, newcomers.count > 1 ? newcomers[1] : newcomers[0]))
        }
        let t = TrickTable(game: tonightGame, players: players, sound: sound, pace: save.has(.shuffler) ? 1.6 : 1)
        t.onFinished = { [weak self] in self?.finishTricks() }
        tricks = t
        clearScene()
        mode = .tricks
        tableTask = Task { await t.run() }
    }

    private func finishTricks() {
        guard let t = tricks else { return }
        let departures = t.players.filter { !$0.isHuman && !$0.isPrincess }.map { p in
            HoldemTable.Departure(name: p.name, wasName: p.wasName, takeaway: 0,
                                  reason: t.partnerships ? "finished the \(t.game.name) game" : "finished the \(t.game.name) game with \(p.score) points", isKid: p.isKid)
        }
        let yours = t.partnerships ? t.teamScore[0] : t.human.score
        nightResult = NightResult(night: save.night, departures: departures, profit: 0, yourWinnings: 0, princessWinnings: 0,
                                  yourStack: yours, errandNext: errandAfter, isForFun: true, funGame: t.game.name)
        tricks = nil
        afterTable(departures)
    }

    /// French tarot: four players, the taker alone against the other three.
    private func startTarot(_ newcomers: [Person]) {
        let seat = { (i: Int, p: Person) in
            TarotTable.Player(id: i, name: p.name, wasName: p.wasName, skin: p.skin, look: p.girl, isKid: p.isKid)
        }
        let players = [TarotTable.Player(id: 0, name: "Emerald", wasName: "Edward", skin: you.skin, look: you.girl, isHuman: true),
                       seat(1, newcomers[0]),
                       TarotTable.Player(id: 2, name: "Princess", wasName: "Princess", skin: princess.skin, look: princess.girl, isPrincess: true),
                       seat(3, newcomers.count > 1 ? newcomers[1] : newcomers[0])]
        let t = TarotTable(players: players, sound: sound, pace: save.has(.shuffler) ? 1.6 : 1)
        t.onFinished = { [weak self] in
            guard let self, let t = self.tarot else { return }
            let departures = t.players.filter { !$0.isHuman && !$0.isPrincess }.map { p in
                HoldemTable.Departure(name: p.name, wasName: p.wasName, takeaway: 0,
                                      reason: "finished the French tarot game with \(p.score) points", isKid: p.isKid)
            }
            self.nightResult = NightResult(night: self.save.night, departures: departures, profit: 0, yourWinnings: 0, princessWinnings: 0,
                                           yourStack: t.human.score, errandNext: self.errandAfter, isForFun: true, funGame: "French tarot")
            self.tarot = nil
            self.afterTable(departures)
        }
        tarot = t
        clearScene()
        mode = .tarot
        tableTask = Task { await t.run() }
    }

    /// A banked money game is over: what you and the Princess won goes in the cash box.
    private func finishMoneyGame(departures: [HoldemTable.Departure], yourWinnings: Int, princessWinnings: Int, yourStack: Int) {
        let profit = yourWinnings + princessWinnings
        save.cash += profit
        save.totalProfit += profit
        save.store()
        nightResult = NightResult(night: save.night, departures: departures, profit: profit,
                                  yourWinnings: yourWinnings, princessWinnings: princessWinnings,
                                  yourStack: yourStack, errandNext: errandAfter)
        afterTable(departures)
    }

    private func finishNight() {
        guard let t = table else { return }
        let profit = t.revenue
        save.cash += profit
        save.totalProfit += profit
        save.store()
        nightResult = NightResult(night: save.night, departures: t.departures, profit: profit,
                                  yourWinnings: t.yourWinnings, princessWinnings: t.princessWinnings,
                                  yourStack: t.human.stack, errandNext: errandAfter)
        table = nil
        afterTable(t.departures)
    }

    private func afterTable(_ departures: [HoldemTable.Departure]) {
        // Boys go home to their moms, still girls, before the summary.
        let kids = departures.filter(\.isKid).compactMap { d in tonight.first { $0.wasName == d.wasName } }
        // Grown-ups step outside and change back over 30 seconds.
        let adults = departures.filter { !$0.isKid }.compactMap { d in tonight.first { $0.wasName == d.wasName } }
        // Once the day's last game is done, it's time to rest.
        let dayDone = session == .afternoon
        afternoonPending = !dayDone
        if kids.isEmpty && adults.isEmpty && !dayDone {
            mode = .summary
        } else {
            let first = save.night == 1
            run { [weak self] in
                if !adults.isEmpty { try await self?.grownUpsHeadOut(adults) }
                if !kids.isEmpty { try await self?.princessGifts(kids) }
                for k in kids { try await self?.kidGoesHome(k) }
                if dayDone { try await self?.bedtime(first: first) }
                self?.mode = .summary
            }
        }
    }

    /// Before the boys head home, the Princess gives each of them a bottle of princess perfume for his mom
    /// and a little gadget that turns him into a girl any time he wants.
    private func princessGifts(_ kids: [Person]) async throws {
        clearScene()
        mode = .story
        place = .venue
        ship = SalonShip(x: 840, y0: Stage.ground, y1: Stage.ground, flying: false)
        shipScale = 0.8
        shipShown = true
        ship.doorOpen = true
        sound.clunk()
        princess.visible = true
        princess.opacity = 1
        princess.strapped = false
        princess.reachTo = nil
        princess.mood = .happy
        princess.place(height: 0)
        princess.place(x: ship.x)
        princess.walk(to: 620, speed: 120)
        for (i, k) in kids.enumerated() {
            k.visible = true
            k.opacity = 1
            k.strapped = false
            k.mood = .happy
            k.place(height: 0)
            k.place(x: ship.x - 30 - Double(i) * 20)
            k.walk(to: 480 - Double(i) * 110, speed: 120)
        }
        people = [princess] + kids
        let girls = kids.count == 1 ? "girl" : "girls"
        caption = "Before " + (kids.count == 1 ? "she heads" : "they head") + " home, the Princess of Poker has a surprise…"
        try await wait(3.2)
        try await talk(princess, "Wait, \(girls)! I have something for " + (kids.count == 1 ? "you" : "each of you") + ".", .princess)
        for k in kids {
            princess.reachTo = k.face(at: .now)
            sound.chime()
            caption = "The Princess hands \(k.name) a pink bottle of princess perfume."
            try await talk(princess, "This is real princess perfume, \(k.name). Give it to your mother.", .princess)
            caption = "…and a little gadget with a sparkly pink button."
            try await talk(princess, "And this gadget is just for you. Press the button and you'll turn into a girl — any time you want. Press it again to change back.", .princess)
            princess.reachTo = nil
            try await talk(k, ["Wow! Thank you, Princess!", "Any time I want? Cool!", "Mom's going to love this perfume!"].randomElement()!, .kidGirl)
        }
        try await talk(princess, "Now run along home, \(girls). Your moms are waiting!", .princess)
        for (i, k) in kids.enumerated() { k.walk(to: -120 - Double(i) * 60, speed: 130) }
        caption = kids.count == 1 ? "She heads home with her presents." : "They head home with their presents."
        try await wait(3.2)
    }

    /// After the day's games the Princess shows you to your room so you can both get some rest.
    /// The first time, Emerald has a good look at herself in the bedroom mirror.
    private func bedtime(first: Bool) async throws {
        clearScene()
        mode = .story
        place = .bedroom
        for p in [you, princess] {
            p.visible = true
            p.opacity = 1
            p.strapped = false
            p.reachTo = nil
            p.mood = .happy
            p.place(height: 0)
        }
        you.place(x: 40)
        princess.place(x: -30)
        people = [you, princess]
        caption = first ? "After the first day's games, Lavender shows Emerald to her room."
                        : "Day \(save.night) is done — both games are over. Time to rest."
        sound.clunk()
        you.walk(to: 470, speed: 120)
        princess.walk(to: 230, speed: 120)
        try await wait(3.8)
        if first {
            try await talk(princess, "Here's your room, honey. We both need some rest after a day like this.", .princess)
            try await talk(you, "It's beautiful! Thank you, Princess.", .girl)
        } else {
            try await talk(princess, "Two games in one day! You were wonderful, honey. Let's get some rest.", .princess)
            try await talk(you, "I'm so tired. Goodnight, Princess.", .girl)
        }
        try await talk(princess, "Sweet dreams. See you in the morning!", .princess)
        princess.walk(to: -60, speed: 120)
        try await wait(2.4)
        princess.visible = false
        sound.clunk()
        caption = ""
        try await wait(0.6)
        if first {
            try await talk(you, "What a day this has been.", .girl)
            caption = "Emerald walks over to the mirror in her bedroom…"
            you.walk(to: BedroomSpot.mirrorStand, speed: 100)
            try await wait(max(0.4, you.moveDur + 0.3))
            try await mirrorCloseUp(CGPoint(x: BedroomSpot.mirrorX - 100, y: BedroomSpot.mirrorY))
            caption = ""
            try await talk(you, "This really beats mopping floors.", .girl)
            try await talk(you, "Ooh I really love my new look.", .girl)
            try await wait(0.6)
            shoot(CGPoint(x: Stage.W / 2, y: Stage.H / 2), zoom: 1, over: 1)
            try await wait(1)
        }
        you.walk(to: 520, speed: 110)
        try await wait(3.3)
        caption = "Time for some rest. Goodnight!"
        for k in 1...20 {
            lightsOut = Double(k) / 20
            try await wait(0.08)
        }
        try await wait(2.2)
    }

    func buy(_ u: Upgrade) {
        guard !save.has(u), save.cash + save.bank >= u.price else { return }
        let fromCash = min(max(save.cash, 0), u.price)
        save.cash -= fromCash
        save.bank -= u.price - fromCash
        save.owned.insert(u)
        save.store()
        sound.coin()
    }

    // MARK: Groceries and the bank

    private func errand() async throws {
        clearScene()
        mode = .story
        place = .town
        ship = SalonShip(x: 500, y0: 250, y1: 250)
        shipScale = 0.72
        shipShown = true
        sound.hum(true)
        you.visible = true
        you.mood = .happy
        princess.visible = true
        princess.reachTo = nil
        you.place(x: 470)
        princess.place(x: 535)
        for p in [you, princess] {
            p.place(height: Stage.ground - 250)
            p.float(to: 0, over: 2.4 * beamFactor)
        }
        people = [you, princess]
        beam = Beam(x: 500, top: 250, bottom: Stage.ground + 10)
        sound.beam(true)
        caption = "Every two nights, you and the Princess beam down to buy groceries and make a bank deposit."
        try await wait(2.6 * beamFactor)
        beam = nil
        sound.beam(false)
        sound.hum(false)

        you.walk(to: 285, speed: 120)
        princess.walk(to: 325, speed: 120)
        try await wait(2.0)
        caption = "Groceries at the Fresh Market…"
        you.visible = false
        princess.visible = false
        try await wait(2.2)
        let groceries = 40
        let fromCash = min(max(save.cash, 0), groceries)
        save.cash -= fromCash
        save.bank -= groceries - fromCash
        you.visible = true
        princess.visible = true
        caption = "Groceries: $\(groceries)."
        try await wait(1.2)
        you.walk(to: 790, speed: 130)
        princess.walk(to: 830, speed: 130)
        try await wait(4.2)
        you.visible = false
        princess.visible = false
        caption = "…and a deposit at First National Bank."
        try await wait(2)
        let deposit = max(0, save.cash - 50)
        save.cash -= deposit
        save.bank += deposit
        save.store()
        sound.coin()
        you.visible = true
        princess.visible = true
        caption = deposit > 0 ? "Deposited $\(deposit). Bank balance: $\(save.bank)." : "Nothing extra to deposit tonight. Bank balance: $\(save.bank)."
        try await talk(princess, deposit > 0 ? "A lovely deposit, honey!" : "We'll need more players to lose, honey.", .princess)
        you.walk(to: 470, speed: 130)
        princess.walk(to: 535, speed: 130)
        try await wait(2.6)
        beam = Beam(x: 500, top: 250, bottom: Stage.ground + 10)
        sound.beam(true)
        sound.hum(true)
        for p in [you, princess] { p.float(to: Stage.ground - 250, over: 2.4 * beamFactor) }
        try await wait(2.5 * beamFactor)
        beam = nil
        sound.beam(false)
        sound.hum(false)
        you.place(height: 0)
        princess.place(height: 0)
    }
}
