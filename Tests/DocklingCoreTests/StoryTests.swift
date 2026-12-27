import AppKit
import Testing
@testable import DocklingCore

/// Film strips of real behaviour, to judge the movement by eye.
@Suite struct StoryTests {
    private func film(_ name: String, _ start: Runner, seconds: Double, frames: Int, coat: Coat = .peach, fps: Double = 60,
                      follow: Bool = true, _ each: @escaping (inout Runner, Double) -> Void = { _, _ in }) throws {
        var r = start
        var shots: [(Pet, CGPoint)] = []
        let every = max(1, Int(seconds * fps) / frames)
        var tick = 0
        r.run(seconds, fps: fps) { r, t in
            each(&r, t)
            if tick % every == 0, shots.count < frames {
                shots.append((r.pet, CGPoint(x: follow ? r.pet.position.x : start.pet.position.x, y: start.pet.position.y)))
            }
            tick += 1
        }
        let image = Sheet.image(columns: 8, cell: CGSize(width: 140, height: 160), count: shots.count, scale: 1.4) { i, ctx in
            shots[i].0.draw(coat: coat, charm: Charm.allCases[name.count % 4], origin: shots[i].1, in: ctx)
            shots[i].0.drawTreat(origin: shots[i].1, in: ctx)
        }
        try Sheet.save(image, name)
        #expect(shots.count == frames)
    }

    private func settled(_ species: Species, seed: UInt64 = 3) -> Runner {
        var r = Runner(seed: seed)
        r.pet.species = species
        r.senses.roams = false
        r.run(1)
        return r
    }

    @Test func landing() throws {
        var r = Runner(at: CGPoint(x: 700, y: 80))
        r.pet.grab(at: CGPoint(x: 700, y: 170))
        r.senses.cursor = CGPoint(x: 700, y: 420)
        r.run(0.6)
        r.pet.release()
        r.run(0.42)
        var fixed = r
        fixed.pet.species = .cat
        let start = fixed
        // Anchor on the Dock, not on the pet.
        var shots: [Pet] = []
        r = start
        r.run(0.8) { r, _ in shots.append(r.pet) }
        let image = Sheet.image(columns: 8, cell: CGSize(width: 140, height: 160), count: 24, scale: 1.4) { i, ctx in
            shots[i * 2].draw(coat: .peach, origin: CGPoint(x: shots[i * 2].position.x, y: 80), in: ctx)
        }
        try Sheet.save(image, "landing")
    }

    @Test func petting() throws {
        try film("petting", settled(.bunny), seconds: 3, frames: 16, coat: .milk) { r, t in
            r.senses.cursor = t < 2.4 ? CGPoint(x: 700 + sin(t * 12) * 25, y: 115) : CGPoint(x: 100, y: 500)
        }
    }

    @Test func treats() throws {
        var r = settled(.bear, seed: 5)
        r.pet.giveTreat(in: r.senses.world)
        try film("treat", r, seconds: 5.5, frames: 32, coat: .cocoa)
    }

    @Test func typing() throws {
        try film("typing", settled(.duck), seconds: 2, frames: 16, coat: .honey) { r, t in
            if Int(t * 60) % 8 == 0 { r.senses.newKeys = 1 }
        }
    }

    @Test(arguments: Species.allCases) func copying(species: Species) throws {
        let coat = Coat.allCases[Species.allCases.firstIndex(of: species)! + 1]
        // Slow, then faster and faster.
        try film("copy-keys-\(species)", settled(species), seconds: 5, frames: 24, coat: coat) { r, t in
            if Int((t * 60).rounded()) % (t < 1 ? 20 : (t < 2.2 ? 11 : 6)) == 0, t < 4.5 { r.senses.newKeys = 1 }
        }
        try film("copy-mouse-\(species)", settled(species), seconds: 3.4, frames: 16, coat: coat) { r, t in
            let frame = Int((t * 60).rounded())
            if frame == 6 || frame == 38 { r.senses.newClicks = 1 }
            if frame == 62 { r.senses.newRightClicks = 1 }
            if t > 1.3, t < 1.8 { r.senses.newScrolls = 1 }
        }
    }

    @Test func sleeping() throws {
        var r = settled(.cat)
        r.senses.idle = 200
        r.run(3)
        try film("sleeping", r, seconds: 8, frames: 16) { r, t in if t > 4 { r.senses.idle = 0 } }
    }

    /// Claude's own strips: walking, typing, eating, sleeping and being carried.
    @Test func claude() throws {
        var walker = settled(.claude, seed: 5)
        walker.pet.giveTreat(in: walker.senses.world)
        try film("claude-treat", walker, seconds: 5.5, frames: 32)
        var stroller = settled(.claude, seed: 4)
        stroller.senses.roams = true
        try film("claude-roams", stroller, seconds: 16, frames: 48)
        try film("claude-typing", settled(.claude), seconds: 2, frames: 16) { r, t in
            if Int(t * 60) % 8 == 0 { r.senses.newKeys = 1 }
        }
        var sleeper = settled(.claude)
        sleeper.senses.idle = 200
        sleeper.run(3)
        try film("claude-sleep", sleeper, seconds: 8, frames: 16) { r, t in if t > 4 { r.senses.idle = 0 } }
        var held = settled(.claude)
        held.pet.grab(at: CGPoint(x: 700, y: 110))
        try film("claude-held", held, seconds: 1.6, frames: 16) { r, t in
            r.senses.cursor = CGPoint(x: 700 + sin(t * 9) * 120, y: 135)
        }
    }

    @Test func dragging() throws {
        var r = settled(.bunny)
        r.pet.grab(at: CGPoint(x: 700, y: 115))
        try film("dragging", r, seconds: 1.6, frames: 16, coat: .berry) { r, t in
            r.senses.cursor = CGPoint(x: 700 + sin(t * 9) * 120, y: 135)
        }
    }

    @Test func friends() throws {
        var a = Pet(at: CGPoint(x: 655, y: 80), seed: 1), b = Pet(at: CGPoint(x: 745, y: 80), seed: 2)
        a.species = .cat
        b.species = .duck
        var shots: [(Pet, Pet)] = []
        for i in 0..<360 {
            var s = Senses(cursor: CGPoint(x: 700, y: 850), world: testWorld())
            s.roams = false
            s.friends = [b.asFriend]
            a.step(1.0 / 60, s)
            s.friends = [a.asFriend]
            b.step(1.0 / 60, s)
            if i >= 168, i % 12 == 0 { shots.append((a, b)) }
        }
        let image = Sheet.image(columns: 4, cell: CGSize(width: 230, height: 140), count: 16, scale: 1.6) { i, ctx in
            shots[i].0.draw(coat: .peach, charm: .flower, origin: CGPoint(x: 700, y: 80), in: ctx)
            shots[i].1.draw(coat: .berry, charm: .bow, origin: CGPoint(x: 700, y: 80), in: ctx)
        }
        try Sheet.save(image, "friends")
    }

    @Test func snacksAndBubble() throws {
        let image = Sheet.image(columns: 6, cell: CGSize(width: 220, height: 110), count: 6, scale: 1.6) { i, ctx in
            if i < Species.allCases.count {
                ctx.scaleBy(x: 2, y: 2)
                ExtrasArt.drawTreat(Treat(position: .zero), for: Species.allCases[i], in: ctx)
            } else {
                ExtrasArt.drawBubble("Hi, I'm Mochi!\nPet me or pick me up.", pop: 1, in: ctx)
            }
        }
        try Sheet.save(image, "snacks")
    }
}
