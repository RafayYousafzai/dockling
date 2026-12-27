import CoreGraphics

/// The little character from Claude Code: a wide orange block with two dark eyes, small arms and four legs.
/// Its proportions follow the one in the terminal, with soft corners so it fits in with the animals.
extension PetArt {
    private static let half: CGFloat = 33
    private static let bottom: CGFloat = 12
    private static let top: CGFloat = 60
    /// Where the four legs stand, as in the terminal: two pairs with a gap between them.
    private static let legs: [CGFloat] = [-24.5, -13.5, 13.5, 24.5]

    static func drawClaude(_ pose: Pose, _ c: Palette, charm: Charm, in ctx: CGContext, front: Bool) {
        drawLegs(pose, c, in: ctx)

        // Head and body are one block, so it nods and tilts as a whole. Asleep it sinks onto its legs.
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: pose.turn * 1.5, y: bottom + pose.nod)
        ctx.rotate(by: pose.tilt * 0.6)
        ctx.translateBy(x: 0, y: -bottom)

        let block = CGPath(
            roundedRect: CGRect(x: -half, y: bottom, width: half * 2, height: top - bottom), cornerWidth: 6, cornerHeight: 6, transform: nil
        )
        let shapes = [block] + arms(pose)
        // One outline around everything: thick lines first, the fill on top hides the inner half.
        ctx.setStrokeColor(c.line)
        ctx.setLineWidth(lineWidth * 2)
        for shape in shapes { ctx.addPath(shape); ctx.strokePath() }
        ctx.saveGState()
        for shape in shapes { ctx.addPath(shape) }
        ctx.clip()
        ctx.drawRadialGradient(
            c.body, startCenter: CGPoint(x: -10, y: 50), startRadius: 0, endCenter: CGPoint(x: 0, y: 36), endRadius: 52,
            options: [.drawsAfterEndLocation]
        )
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.26))
        ctx.addPath(CGPath(roundedRect: CGRect(x: -27, y: top - 6.5, width: 15, height: 3), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
        ctx.fillPath()
        ctx.restoreGState()

        if front { drawClaudeFace(pose, in: ctx) }
        if charm == .scarf { drawScarf(pose, half: half + 2, up: 0, in: ctx) }
        if pose.nightcap > 0.02 {
            drawNightcap(pose, top: top + 6, in: ctx)
        } else if front {
            if charm == .bow { drawBow(pose, .claude, in: ctx) }
            if charm == .flower { drawFlower(pose, .claude, in: ctx) }
        }
    }

    /// Each leg steps with its neighbour's opposite, so it scuttles.
    private static func drawLegs(_ pose: Pose, _ c: Palette, in ctx: CGContext) {
        for (i, x) in legs.enumerated() {
            let step = i % 2 == 0 ? pose.leftFoot : pose.rightFoot
            let foot = CGPoint(x: x + step.x * 0.6, y: 0.8 + step.y)
            let leg = CGRect(x: foot.x - 3.9, y: foot.y, width: 7.8, height: 24)
            paint(CGPath(roundedRect: leg, cornerWidth: 2.4, cornerHeight: 2.4, transform: nil), c.shade, c.line, in: ctx)
        }
    }

    /// Raised arms slide up along its sides, like in the terminal.
    private static func arms(_ pose: Pose) -> [CGPath] {
        guard pose.keyboard < 0.5 else { return [] }
        let sides: [(CGFloat, CGFloat)] = [(-1, pose.leftPaw), (1, pose.rightPaw)]
        return sides.filter { $0.0 < 0 || pose.mouse < 0.5 }.map { (side: CGFloat, raise: CGFloat) in
            var place = CGAffineTransform(translationX: side * (half - 9), y: 32 + 13 * raise).rotated(by: side * raise * 0.35)
            let length = 19.5 + 2 * raise
            let arm = CGRect(x: side > 0 ? 0 : -length, y: -5.5, width: length, height: 11)
            return CGPath(roundedRect: arm, cornerWidth: 3, cornerHeight: 3, transform: &place)
        }
    }

    private static func drawClaudeFace(_ pose: Pose, in ctx: CGContext) {
        let center = CGPoint(x: pose.turn * 9 + pose.look.dx * 2, y: 43 + pose.look.dy * 2)
        let near = 1 - abs(pose.turn) * 0.1
        // It only blushes when it is really happy.
        let blush = max(0, pose.blush - 0.75) * 4
        for side in [-1.0, 1.0] as [CGFloat] {
            if blush > 0.02 {
                ctx.setFillColor(CGColor.hex(0xFF5F6E, 0.42 * blush))
                ctx.fillEllipse(in: oval(center.x + side * 25 * near, center.y - 9, 5, 3))
            }
            drawClaudeEye(pose, at: CGPoint(x: center.x + side * 18.5 * near, y: center.y), side: side, in: ctx)
        }
        drawClaudeMouth(pose, at: CGPoint(x: center.x + pose.turn * 1.5, y: center.y - 8), in: ctx)
        drawShades(pose, at: center, apart: 18.5 * near, lens: CGSize(width: 20, height: 13), corner: 2, in: ctx)
    }

    private static func drawClaudeEye(_ pose: Pose, at p: CGPoint, side: CGFloat, in ctx: CGContext) {
        ctx.setFillColor(ink)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(3.4)
        switch pose.eyes {
        case .happy:
            ctx.move(to: CGPoint(x: p.x - 5, y: p.y - 2.5))
            ctx.addLine(to: CGPoint(x: p.x, y: p.y + 3))
            ctx.addLine(to: CGPoint(x: p.x + 5, y: p.y - 2.5))
            ctx.strokePath()
        case .squeezed:
            ctx.move(to: CGPoint(x: p.x + side * 3.6, y: p.y + 4.6))
            ctx.addLine(to: CGPoint(x: p.x - side * 3.4, y: p.y))
            ctx.addLine(to: CGPoint(x: p.x + side * 3.6, y: p.y - 4.6))
            ctx.strokePath()
        case .asleep:
            ctx.move(to: CGPoint(x: p.x - 4.6, y: p.y - 2))
            ctx.addLine(to: CGPoint(x: p.x + 4.6, y: p.y - 2))
            ctx.strokePath()
        case .open, .wide:
            let big: CGFloat = pose.eyes == .wide ? 1.2 : 1
            let rx = 4.2 * big, ry = max(1.5, 7.4 * big * pose.lid)
            ctx.addPath(CGPath(roundedRect: oval(p.x, p.y, rx, ry), cornerWidth: min(1.8, ry), cornerHeight: min(1.8, ry), transform: nil))
            ctx.fillPath()
            guard pose.lid > 0.6 else { return }
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.92))
            ctx.fillEllipse(in: oval(p.x - 1.1 + pose.look.dx * 0.5, p.y + ry * 0.46, 1.6, 1.9))
        }
    }

    /// It has no mouth, until it eats, shouts or is surprised.
    private static func drawClaudeMouth(_ pose: Pose, at p: CGPoint, in ctx: CGContext) {
        let size: CGSize = switch pose.mouth {
        case .smile: .zero
        case .open: CGSize(width: 8, height: 5.5)
        case .small: CGSize(width: 4, height: 4)
        case .chew(let phase): CGSize(width: 7, height: 1.6 + 4 * abs(phase))
        }
        guard size.height > 0 else { return }
        let r = min(1.8, size.height / 2)
        ctx.setFillColor(CGColor.hex(0x6E2A22))
        ctx.addPath(CGPath(roundedRect: CGRect(x: p.x - size.width / 2, y: p.y - size.height, width: size.width, height: size.height), cornerWidth: r, cornerHeight: r, transform: nil))
        ctx.fillPath()
    }

    /// We see the back of the lid, with the star on it. It glows when the typing gets fast.
    static func drawLaptop(_ pose: Pose, in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: 0, y: -2)
        ctx.scaleBy(x: pose.keyboard, y: pose.keyboard)
        let line = CGColor.hex(0x5C5468)
        paint(CGPath(roundedRect: CGRect(x: -20.5, y: 1, width: 41, height: 26), cornerWidth: 4, cornerHeight: 4, transform: nil), CGColor.hex(0xE9E5EE), line, in: ctx)
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.6))
        ctx.addPath(CGPath(roundedRect: CGRect(x: -17, y: 22.4, width: 13, height: 2), cornerWidth: 1, cornerHeight: 1, transform: nil))
        ctx.fillPath()
        paint(CGPath(roundedRect: CGRect(x: -26, y: -1.4, width: 52, height: 4.6), cornerWidth: 2.2, cornerHeight: 2.2, transform: nil), CGColor.hex(0xCFC8D8), line, in: ctx)

        let middle = CGPoint(x: 0, y: 14.4)
        if pose.glow > 0.02 {
            for (r, alpha) in [(11.0, 0.22), (8.6, 0.3)] as [(CGFloat, CGFloat)] {
                ctx.setFillColor(rainbow(pose.hue, alpha * pose.glow))
                ctx.fillEllipse(in: oval(middle.x, middle.y, r, r))
            }
        }
        for color in [CGColor.hex(0xD97757), rainbow(pose.hue, pose.glow)] {
            ctx.setStrokeColor(color)
            ctx.setLineWidth(1.9)
            for i in 0..<9 {
                let a = CGFloat(i) * .pi * 2 / 9
                ctx.move(to: middle)
                ctx.addLine(to: CGPoint(x: middle.x + sin(a) * 6, y: middle.y + cos(a) * 6))
            }
            ctx.strokePath()
        }
    }
}
