import CoreGraphics
import Testing
@testable import DocklingCore

/// A 1440 x 900 screen with a Dock, and optionally a window to climb on.
func testWorld(window: CGRect? = nil) -> World {
    let screen = ScreenInfo(frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visible: CGRect(x: 0, y: 80, width: 1440, height: 790))
    let windows = window.map { [WindowInfo(number: 7, frame: $0, walkable: true)] } ?? []
    return World.build(screens: [screen], dock: CGRect(x: 200, y: 0, width: 1040, height: 80), windows: windows, headroom: 100)
}

struct Runner {
    var pet: Pet
    var senses: Senses
    var landings = 0
    /// Every time stroking started (true) or stopped (false).
    var strokes: [Bool] = []
    var seen: [Particle.Kind] = []
    var maxHeight: CGFloat = 0

    init(seed: UInt64 = 1, world: World = testWorld(), at: CGPoint = CGPoint(x: 700, y: 80)) {
        pet = Pet(at: at, seed: seed)
        senses = Senses(world: world)
        senses.cursor = CGPoint(x: 700, y: 800)
    }

    mutating func run(_ seconds: Double, fps: Double = 60, _ each: (inout Runner, Double) -> Void = { _, _ in }) {
        for i in 0..<Int(seconds * fps) {
            each(&self, Double(i) / fps)
            let wasStanding = pet.ground != nil, wasPetted = pet.isPetted
            pet.step(1 / fps, senses)
            if !wasStanding, pet.ground != nil { landings += 1 }
            if pet.isPetted != wasPetted { strokes.append(pet.isPetted) }
            for p in pet.particles where !seen.contains(p.kind) { seen.append(p.kind) }
            senses.newKeys = 0
            maxHeight = max(maxHeight, pet.position.y)
        }
    }

    /// Runs until something is true, or fails after `limit` seconds.
    mutating func run(until limit: Double, _ done: (Pet) -> Bool) -> Bool {
        for _ in 0..<Int(limit * 60) {
            run(1.0 / 60)
            if done(pet) { return true }
        }
        return false
    }
}

@Suite struct PetTests {
    @Test func fallsAndLandsOnTheDock() {
        var r = Runner(at: CGPoint(x: 700, y: 700))
        r.run(3)
        #expect(r.pet.position.y == 80)
        #expect(r.pet.ground?.id == .dock(screen: 0))
        #expect(r.landings == 1)
    }

    @Test(arguments: [UInt64(1), 2, 3, 4, 5, 6]) func neverLeavesTheWorldInTwentyMinutes(seed: UInt64) {
        let window = CGRect(x: 300, y: 200, width: 700, height: 350)
        var r = Runner(seed: seed, world: testWorld(window: window))
        r.pet.species = Species.allCases[Int(seed) % 4]
        var stood = Set<Surface.ID>()
        var worst: CGFloat = 0
        r.run(1200, fps: 30) { r, _ in
            if let g = r.pet.ground { stood.insert(g.id); worst = max(worst, abs(r.pet.position.y - g.y)) }
            #expect(r.pet.position.x >= 0 && r.pet.position.x <= 1440)
            #expect(r.pet.position.y >= 0 && r.pet.position.y <= 900)
            #expect(r.pet.pose.stretch.isFinite && r.pet.pose.lean.isFinite)
        }
        #expect(worst == 0)
        #expect(stood.contains(.window(7)))
        #expect(stood.contains(.dock(screen: 0)))
    }

    @Test func staysWhereItIsWhenRoamingIsOff() {
        var r = Runner()
        r.senses.roams = false
        r.run(300, fps: 30)
        #expect(r.pet.position.x == 700)
    }

    @Test func ridesAWindowAndFallsWhenItCloses() {
        var window = CGRect(x: 300, y: 200, width: 700, height: 350)
        var r = Runner(world: testWorld(window: window), at: CGPoint(x: 600, y: 560))
        r.senses.roams = false
        r.run(1)
        #expect(r.pet.ground?.id == .window(7))
        for _ in 0..<60 {
            window.origin.x += 3
            window.origin.y += 1
            r.senses.world = testWorld(window: window)
            r.run(1.0 / 60)
        }
        #expect(abs(r.pet.position.x - 780) < 1)
        #expect(r.pet.position.y == window.maxY)
        r.senses.world = testWorld()
        r.run(2)
        #expect(r.pet.ground?.id == .dock(screen: 0))
    }

    @Test func canBePickedUpAndThrown() {
        var r = Runner()
        r.run(1)
        r.senses.cursor = CGPoint(x: 700, y: 110)
        r.pet.grab(at: r.senses.cursor)
        r.run(0.5) { r, t in r.senses.cursor = CGPoint(x: 700 + t * 300, y: 110 + t * 700) }
        #expect(r.pet.isHeld)
        #expect(abs(r.pet.position.x - r.senses.cursor.x) < 2)
        let height = r.pet.position.y
        r.pet.release()
        r.maxHeight = 0
        r.run(3)
        #expect(r.maxHeight > height + 30, "It should keep flying the way it was thrown")
        #expect(r.pet.position.y == 80)
        #expect(r.pet.position.x > 860)
    }

    @Test func droppedBelowTheDockItStandsOnTop() {
        var r = Runner()
        r.pet.grab(at: CGPoint(x: 700, y: 60))
        r.senses.cursor = CGPoint(x: 700, y: 20)
        r.run(0.5)
        r.pet.release()
        r.run(0.1)
        #expect(r.pet.position.y == 80)
        #expect(abs(r.pet.position.x - 700) < 5)
    }

    @Test func strokingMakesItHappyAndPassingByDoesNot() {
        var r = Runner()
        r.senses.roams = false
        r.run(1)
        // The pointer crosses it once.
        r.run(0.5) { r, t in r.senses.cursor = CGPoint(x: 600 + t * 400, y: 110) }
        #expect(r.strokes.isEmpty)
        // Back and forth.
        r.run(1.5) { r, t in r.senses.cursor = CGPoint(x: 700 + sin(t * 12) * 25, y: 115) }
        #expect(r.pet.isPetted)
        #expect(r.pet.pose.eyes == .happy)
        #expect(r.pet.particles.map(\.kind).contains(.heart))
        r.senses.cursor = CGPoint(x: 100, y: 800)
        r.run(1.5)
        #expect(!r.pet.isPetted)
        // Slow, gentle strokes count too.
        r.run(3) { r, t in r.senses.cursor = CGPoint(x: 700 + sin(t * 5) * 22, y: 120) }
        #expect(r.pet.isPetted)
        r.senses.cursor = CGPoint(x: 100, y: 800)
        r.run(1.5)
        #expect(r.strokes == [true, false, true, false])
    }

    @Test func typesAlongAndStopsAfterwards() {
        var r = Runner()
        r.run(1)
        r.run(3) { r, t in if Int(t * 60) % 10 == 0 { r.senses.newKeys = 1 } }
        #expect(r.pet.activity == .typing)
        #expect(r.pet.pose.keyboard > 0.9)
        #expect(r.pet.position.y == 80)
        r.run(4)
        #expect(r.pet.activity != .typing)
        #expect(r.pet.pose.keyboard < 0.1)
    }

    @Test func aFewKeysDoNotDisturbIt() {
        var r = Runner()
        r.run(1)
        r.senses.newKeys = 2
        r.run(0.5)
        #expect(r.pet.activity != .typing)
    }

    @Test func sleepsWhenAloneAndWakesUp() {
        var r = Runner()
        r.run(1)
        r.senses.idle = 200
        let slept = r.run(until: 8) { $0.isAsleep }
        #expect(slept)
        r.run(6)
        #expect(r.pet.isAsleep)
        #expect(r.pet.pose.nightcap > 0.9)
        #expect(r.pet.particles.map(\.kind).contains(.zzz))
        r.senses.idle = 0
        r.run(0.2)
        #expect(!r.pet.isAsleep)
        r.run(4)
        #expect(r.pet.pose.nightcap < 0.05)
    }

    @Test(arguments: [UInt64(1), 2, 3, 4, 5, 6, 7, 8]) func runsToATreatAndEatsIt(seed: UInt64) {
        var r = Runner(seed: seed, world: testWorld(window: CGRect(x: 300, y: 200, width: 700, height: 350)))
        r.run(Double(seed))
        r.pet.giveTreat(in: r.senses.world)
        #expect(r.pet.treat != nil)
        let gone = r.run(until: 15) { $0.treat == nil }
        #expect(gone)
        #expect(r.seen.contains(.crumb))
        #expect(r.seen.contains(.heart))
    }

    @Test func pokingTooMuchMakesItDizzy() {
        var r = Runner()
        r.senses.roams = false
        r.run(1)
        for _ in 0..<5 { r.pet.poke(); r.run(0.5) }
        r.run(0.9)
        #expect(r.pet.pose.eyes == .squeezed)
        r.run(4)
        #expect(r.pet.pose.eyes != .squeezed)
    }

    @Test func lateFramesDoNotBreakIt() {
        var r = Runner(at: CGPoint(x: 700, y: 700))
        r.run(30, fps: 4)
        #expect(r.pet.position.y == 80)
        #expect(abs(r.pet.pose.stretch) < 0.5)
    }
}

@Suite struct WorldTests {
    let screen = ScreenInfo(frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visible: CGRect(x: 0, y: 80, width: 1440, height: 790))

    @Test func usesTheDockAndTheFloorBesideIt() {
        let w = World.build(screens: [screen], dock: CGRect(x: 400, y: 0, width: 640, height: 80), windows: [], headroom: 100)
        #expect(w.surfaces.map(\.id) == [.dock(screen: 0), .floor(screen: 0), .floor(screen: 0)])
        #expect(w.surfaces[0].y == 80)
        #expect(w.surfaces[1].maxX < 400 && w.surfaces[2].minX > 1040)
    }

    @Test func hiddenDockMeansTheFloor() {
        let hidden = ScreenInfo(frame: screen.frame, visible: CGRect(x: 0, y: 0, width: 1440, height: 870))
        let w = World.build(screens: [hidden], dock: CGRect(x: 400, y: 0, width: 640, height: 80), windows: [], headroom: 100)
        #expect(w.surfaces == [Surface(.floor(screen: 0), minX: 0, maxX: 1440, y: 0)])
    }

    @Test func worksWithoutKnowingTheDockSize() {
        let w = World.build(screens: [screen], dock: nil, windows: [], headroom: 100)
        #expect(w.surfaces == [Surface(.dock(screen: 0), minX: 0, maxX: 1440, y: 80)])
    }

    @Test func skipsTheCoveredPartOfAWindow() {
        let back = WindowInfo(number: 1, frame: CGRect(x: 100, y: 200, width: 900, height: 400), walkable: true)
        let front = WindowInfo(number: 2, frame: CGRect(x: 300, y: 150, width: 300, height: 600), walkable: false)
        let w = World.build(screens: [screen], dock: nil, windows: [front, back], headroom: 100)
        let edges = w.surfaces.filter(\.isWindow)
        #expect(edges.count == 2)
        #expect(edges[0].maxX <= 300 && edges[1].minX >= 600)
    }

    @Test func ignoresWindowsWithNoRoomAbove() {
        let tall = WindowInfo(number: 1, frame: CGRect(x: 100, y: 80, width: 900, height: 790), walkable: true)
        let w = World.build(screens: [screen], dock: nil, windows: [tall], headroom: 100)
        #expect(w.surfaces.filter(\.isWindow).isEmpty)
    }
}
