import AppKit
import Testing
@testable import DocklingCore

@Suite struct ArtTests {
    static let poses: [(String, Pose)] = {
        var list: [(String, Pose)] = [("rest", Pose())]
        var p = Pose(); p.turn = 0.9; p.lean = -0.08; p.leftFoot = CGPoint(x: 4, y: 5); p.rightFoot = CGPoint(x: -4, y: 0); p.earSwing = 0.15
        list.append(("walk", p))
        p = Pose(); p.eyes = .happy; p.mouth = .open; p.blush = 1; p.stretch = -0.08; list.append(("happy", p))
        p = Pose(); p.stretch = -0.35; p.eyes = .squeezed; p.earLift = 0.4; list.append(("squash", p))
        p = Pose(); p.stretch = 0.25; p.eyes = .wide; p.mouth = .small; p.hang = 1; p.lean = 0.2; p.shadow = 0; p.lift = 12; p.leftFoot = CGPoint(x: 2, y: -4); p.rightFoot = CGPoint(x: -1, y: -3); p.earLift = -0.4
        list.append(("held", p))
        p = Pose(); p.stretch = -0.24; p.eyes = .asleep; p.nightcap = 1; p.earLift = -0.6; list.append(("sleep", p))
        p = Pose(); p.keyboard = 1; p.leftKey = 1; p.look = CGVector(dx: 0, dy: -0.8); list.append(("type", p))
        p = Pose(); p.leftPaw = 1; p.mouth = .open; p.tail = 1; list.append(("wave", p))
        p = Pose(); p.spin = -0.8; list.append(("back", p))
        return list
    }()

    @Test func drawsEveryAnimalInEveryPose() throws {
        let columns = Self.poses.count
        let image = Sheet.image(columns: columns, cell: CGSize(width: 112, height: 140), count: columns * Species.allCases.count, scale: 1.7) { i, ctx in
            let species = Species.allCases[i / columns]
            PetArt.draw(Self.poses[i % columns].1, species: species, coat: [.peach, .milk, .cocoa, .honey, .smoke][i / columns], charm: Charm.allCases[(i / columns + i % columns) % 4], in: ctx)
        }
        try Sheet.save(image, "poses")
        #expect(image.width > 0)
    }

    @Test func drawsEveryCoat() throws {
        let image = Sheet.image(columns: 6, cell: CGSize(width: 125, height: 125), count: Species.allCases.count * 6, scale: 1.7) { i, ctx in
            PetArt.draw(Pose(), species: Species.allCases[i / 6], coat: Coat.allCases[i % 6], in: ctx)
        }
        try Sheet.save(image, "coats")
        // The size it really has on a normal screen.
        let small = Sheet.image(columns: 12, cell: CGSize(width: 90, height: 115), count: Species.allCases.count * 6, scale: 1) { i, ctx in
            ctx.scaleBy(x: 0.88, y: 0.88)
            PetArt.draw(Pose(), species: Species.allCases[i / 6], coat: Coat.allCases[i % 6], charm: Charm.allCases[i % 4], in: ctx)
        }
        try Sheet.save(small, "real-size")
        #expect(image.width > 0)
    }

    private func pixels(_ species: Species, _ coat: Coat, _ pose: Pose = Pose()) -> [UInt8] {
        let image = Sheet.image(columns: 1, cell: CGSize(width: 140, height: 140), count: 1, scale: 1) { _, ctx in
            PetArt.draw(pose, species: species, coat: coat, in: ctx)
        }
        // Without the unused bytes at the end of each row.
        let data = [UInt8](image.dataProvider!.data! as Data)
        return (0..<image.height).flatMap { data[($0 * image.bytesPerRow)..<($0 * image.bytesPerRow + image.width * 4)] }
    }

    /// Core Graphics rounds the same drawing up to 2 steps (of 255) differently from one time to the next.
    private func looksSame(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs(Int($0) - Int($1)) <= 4 }
    }

    @Test func claudeIsAlwaysOrange() {
        let typing = Self.poses.first { $0.0 == "type" }!.1
        for coat in Coat.allCases {
            #expect(looksSame(pixels(.claude, coat), pixels(.claude, .peach)))
            #expect(looksSame(pixels(.claude, coat, typing), pixels(.claude, .peach, typing)))
        }
        #expect(!looksSame(pixels(.cat, .milk), pixels(.cat, .peach)))
    }

    @Test func onlyClaudeHasNoCoats() {
        #expect(Species.allCases.filter { !$0.hasCoats } == [.claude])
    }
}
