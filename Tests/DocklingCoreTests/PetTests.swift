import CoreGraphics
import Foundation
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
            senses.newClicks = 0
            senses.newRightClicks = 0
            senses.newScrolls = 0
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
        r.pet.species = Species.allCases[Int(seed) % Species.allCases.count]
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

    /// Hard throws from everywhere in every direction: some part of the body must stay on a screen, and it must come down.
    @Test(arguments: [PetSize.small, .medium, .large], [false, true]) func thrownHardItStaysOnTheScreens(size: PetSize, twoScreens: Bool) {
        var world = testWorld()
        if twoScreens {
            // A lower and shorter screen beside the first one: there is nothing above or below it.
            let second = ScreenInfo(frame: CGRect(x: 1440, y: 100, width: 1000, height: 600), visible: CGRect(x: 1440, y: 100, width: 1000, height: 600))
            world = World.build(screens: [world.screens[0], second], dock: CGRect(x: 200, y: 0, width: 1040, height: 80), windows: [], headroom: 100)
        }
        for screen in world.screens {
            for fx in [0.0, 0.03, 0.5, 0.97, 1.0] {
                for fy in [0.2, 0.6, 1.0] {
                    for angle in stride(from: 0.0, to: 360, by: 30) {
                        let start = CGPoint(x: screen.frame.minX + fx * (screen.frame.width - 1), y: screen.frame.minY + fy * (screen.frame.height - 1))
                        var r = Runner(world: world, at: start)
                        r.pet.scale = size.scale
                        r.senses.cursor = start
                        r.pet.grab(at: start)
                        r.run(0.3)
                        for _ in 0..<5 {
                            r.senses.cursor.x += cos(angle * .pi / 180) * 60
                            r.senses.cursor.y += sin(angle * .pi / 180) * 60
                            // The pointer itself cannot leave the screen.
                            r.senses.cursor.x = min(max(r.senses.cursor.x, screen.frame.minX), screen.frame.maxX - 1)
                            r.senses.cursor.y = min(max(r.senses.cursor.y, screen.frame.minY), screen.frame.maxY - 1)
                            r.run(1.0 / 60)
                        }
                        r.pet.release()
                        var lost = 0
                        r.run(5) { r, _ in
                            let s = r.pet.scale, p = r.pet.position
                            let body = CGRect(x: p.x - 30 * s, y: p.y, width: 60 * s, height: 78 * s)
                            if !world.screens.contains(where: { $0.frame.intersects(body) }) { lost += 1 }
                        }
                        #expect(lost == 0, "Left the screens from \(start) at \(angle) degrees")
                        #expect(r.pet.ground != nil, "Never landed from \(start) at \(angle) degrees")
                    }
                }
            }
        }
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

    @Test(arguments: Species.allCases) func everyKeyCounts(species: Species) {
        var r = Runner()
        r.pet.species = species
        r.senses.roams = false
        r.run(1)
        r.senses.newKeys = 1
        r.run(1.0 / 60)
        #expect(r.pet.activity == .typing)
        #expect(r.pet.pose.leftKey + r.pet.pose.rightKey > 0.5)
        r.run(0.4)
        #expect(r.pet.pose.keyboard > 0.8)
        r.run(2.4)
        #expect(r.pet.activity != .typing)
        #expect(r.pet.pose.keyboard < 0.1)
    }

    @Test func clicksAlong() {
        var r = Runner()
        r.senses.roams = false
        r.run(1)
        r.senses.newClicks = 1
        r.run(1.0 / 60)
        #expect(r.pet.activity == .clicking)
        #expect(r.pet.pose.leftClick > 0.5)
        #expect(r.pet.pose.rightClick < 0.01)
        r.run(0.5)
        #expect(r.pet.pose.mouse > 0.9)
        r.senses.newRightClicks = 1
        r.run(1.0 / 60)
        #expect(r.pet.pose.rightClick > 0.5)
        #expect(r.pet.pose.leftClick < 0.1)
        r.run(2.6)
        #expect(r.pet.activity != .clicking)
        #expect(r.pet.pose.mouse < 0.1)
    }

    @Test func scrollingTurnsTheWheel() {
        var r = Runner()
        r.senses.roams = false
        r.run(1)
        let before = r.pet.pose.wheel
        r.run(1) { r, _ in r.senses.newScrolls = 1 }
        #expect(r.pet.activity == .clicking)
        #expect(r.pet.pose.wheel > before + 1)
        r.run(2)
        let rest = r.pet.pose.wheel
        r.run(1)
        #expect(abs(r.pet.pose.wheel - rest) < 0.05)
    }

    @Test func aClickOnThePetIsNotCopied() {
        var r = Runner()
        r.senses.roams = false
        r.run(1)
        r.senses.cursor = CGPoint(x: r.pet.position.x, y: r.pet.position.y + 40)
        r.senses.newClicks = 1
        r.run(0.1)
        #expect(r.pet.activity != .clicking)
    }

    @Test func changesBetweenKeyboardAndMouse() {
        var r = Runner()
        r.senses.roams = false
        r.run(1)
        r.senses.newClicks = 1
        r.run(0.3)
        r.senses.newKeys = 1
        r.run(0.1)
        #expect(r.pet.activity == .typing)
        // A click in the middle of typing changes nothing; later it does.
        r.senses.newClicks = 1
        r.run(0.1)
        #expect(r.pet.activity == .typing)
        r.run(0.6)
        r.senses.newClicks = 1
        r.run(0.4)
        #expect(r.pet.activity == .clicking)
        #expect(r.pet.pose.keyboard < 0.3)
    }

    @Test func doesNotCopyWhileHeldOrEating() {
        var r = Runner()
        r.senses.roams = false
        r.run(1)
        r.pet.grab(at: CGPoint(x: 700, y: 120))
        r.senses.newKeys = 1
        r.senses.newClicks = 1
        r.run(0.3)
        #expect(r.pet.isHeld)
        r.pet.release()
        r.run(3)
        r.pet.giveTreat(in: r.senses.world)
        let eating = r.run(until: 10) { $0.activity == .eat }
        #expect(eating)
        r.senses.newKeys = 1
        r.senses.newClicks = 1
        r.run(0.1)
        #expect(r.pet.activity == .eat)
    }

    @Test func fastTypingPutsOnTheSunglasses() {
        func typed(everyFrames n: Int) -> Runner {
            var r = Runner()
            r.senses.roams = false
            r.run(1)
            r.run(4) { r, t in if Int((t * 60).rounded()) % n == 0 { r.senses.newKeys = 1 } }
            return r
        }
        let slow = typed(everyFrames: 24)
        #expect(slow.pet.activity == .typing)
        #expect(slow.pet.pose.shades < 0.01)
        #expect(!slow.seen.contains(.spark))
        var fast = typed(everyFrames: 7)
        #expect(fast.pet.pose.shades > 0.9)
        #expect(fast.pet.pose.glow > 0.9)
        #expect(fast.seen.contains(.spark))
        fast.run(2.5) { r, t in if Int((t * 60).rounded()) % 24 == 0 { r.senses.newKeys = 1 } }
        #expect(fast.pet.activity == .typing)
        #expect(fast.pet.pose.shades < 0.1)
    }

    @Test func onlyClaudeTypesCode() {
        for species in Species.allCases {
            var r = Runner()
            r.pet.species = species
            r.senses.roams = false
            r.run(1)
            r.run(3) { r, t in if Int((t * 60).rounded()) % 12 == 0 { r.senses.newKeys = 1 } }
            #expect(r.seen.contains(.code) == (species == .claude))
        }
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

    /// Claude is lower and wider than the animals.
    @Test func claudeIsTouchedWhereItIsDrawn() {
        var pet = Pet(at: CGPoint(x: 100, y: 0), seed: 1)
        #expect(pet.isTouched(by: CGPoint(x: 100, y: 80)))
        pet.species = .claude
        #expect(!pet.isTouched(by: CGPoint(x: 100, y: 80)))
        #expect(pet.isTouched(by: CGPoint(x: 100, y: 55)))
        #expect(pet.isTouched(by: CGPoint(x: 140, y: 32)))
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

/// Two pets living together.
@Suite struct FriendTests {
    private struct Pair {
        var a: Pet, b: Pet
        var senses = Senses(cursor: CGPoint(x: 700, y: 850), world: testWorld())
        var hellos = 0

        init(_ x: CGFloat, _ y: CGFloat, seed: UInt64) {
            a = Pet(at: CGPoint(x: x, y: 80), seed: seed)
            b = Pet(at: CGPoint(x: y, y: 80), seed: seed + 100)
            b.rank = 1
        }

        mutating func run(_ seconds: Double, _ each: (inout Pair) -> Void = { _ in }) {
            for _ in 0..<Int(seconds * 30) {
                var sa = senses, sb = senses
                sa.friends = [b.asFriend]
                sb.friends = [a.asFriend]
                let before = a.asFriend.isGreeting && b.asFriend.isGreeting
                a.step(1.0 / 30, sa)
                b.step(1.0 / 30, sb)
                if !before, a.asFriend.isGreeting, b.asFriend.isGreeting { hellos += 1 }
                each(&self)
            }
        }
        var gap: CGFloat { abs(a.position.x - b.position.x) }
    }

    @Test(arguments: [UInt64(1), 2, 3, 4]) func theyGreetEachOtherButNotAllTheTime(seed: UInt64) {
        var p = Pair(660, 750, seed: seed)
        p.senses.roams = false
        p.run(20)
        #expect(p.hellos == 1, "Both wave at the same time, once")
        p.run(280)
        #expect(p.hellos >= 2 && p.hellos <= 8)
    }

    @Test(arguments: [UInt64(1), 2, 3, 4]) func theyDoNotStandInsideEachOther(seed: UInt64) {
        var p = Pair(700, 700, seed: seed)
        p.run(6)
        #expect(p.gap > 50)
        // In the corner of the Dock too.
        var corner = Pair(216, 216, seed: seed)
        corner.run(8)
        #expect(corner.gap > 50)
        #expect(corner.a.position.y == 80 || corner.a.activity == .air || corner.a.ground != nil)
    }

    @Test(arguments: [UInt64(1), 2, 3]) func theyNapSideBySide(seed: UInt64) {
        var p = Pair(300, 1000, seed: seed)
        p.run(2)
        for tick in 0..<60 { p.senses.idle = 151 + Double(tick); p.run(1) }
        #expect(p.a.isAsleep && p.b.isAsleep)
        #expect(p.gap > 45 && p.gap < 100)
    }

    @Test(arguments: [UInt64(1), 2, 3, 4]) func theyLiveTogetherForTwentyMinutes(seed: UInt64) {
        var p = Pair(400, 900, seed: seed)
        p.senses.world = testWorld(window: CGRect(x: 300, y: 200, width: 700, height: 350))
        var overlapping = 0
        p.run(1200) { p in
            if p.a.ground?.id == p.b.ground?.id, p.gap < 35 { overlapping += 1 }
            #expect(p.a.position.x >= 0 && p.a.position.x <= 1440 && p.b.position.x >= 0 && p.b.position.x <= 1440)
        }
        #expect(p.hellos >= 3)
        #expect(Double(overlapping) / (1200 * 30) < 0.10)
    }
}

@MainActor @Suite struct SettingsTests {
    /// One settings file per test, used again each time, so they do not pile up.
    private func empty(_ test: String = #function) -> UserDefaults {
        let name = "dockling-tests-\(test.prefix { $0 != "(" })"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func remembersEveryPet() {
        let defaults = empty()
        let first = PetSettings(defaults: defaults)
        #expect(first.pets.count == 1)
        first.addPet()
        first.selected.name = "Luna"
        first.selected.coat = .smoke
        first.pets[0].species = .duck
        let second = PetSettings(defaults: defaults)
        #expect(second.pets.map(\.saved) == first.pets.map(\.saved))
        #expect(second.pets[1].name == "Luna")
    }

    @Test func remembersClaude() {
        let defaults = empty()
        let first = PetSettings(defaults: defaults)
        first.pets[0].species = .claude
        #expect(PetSettings(defaults: defaults).pets[0].species == .claude)
    }

    @Test func keepsBetweenOneAndThreePets() {
        let s = PetSettings(defaults: empty())
        for _ in 0..<5 { s.addPet() }
        #expect(s.pets.count == 3)
        #expect(Set(s.pets.map(\.species)).count == 3)
        for _ in 0..<5 { s.remove(s.selected) }
        #expect(s.pets.count == 1)
        #expect(s.selected.id == s.pets[0].id)
    }

    @Test func brokenSettingsStillGiveAPet() {
        let d = empty()
        d.set("not json", forKey: "pets")
        #expect(PetSettings(defaults: d).pets.count == 1)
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
