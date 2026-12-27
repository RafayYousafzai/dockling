import CoreGraphics
import Foundation

/// Draws the pet in code, so it stays sharp at every size and can squash and stretch freely.
/// It is built like a little plush toy: a big round head on a tiny body.
/// The context's origin is the point the pet stands on, y points up.
enum PetArt {
    static let height: CGFloat = 78
    static let lineWidth: CGFloat = 1.7
    private static let neck = CGPoint(x: 0, y: 27)
    static let ink = CGColor.hex(0x3B2A30)
    private static let beak = CGColor.hex(0xFFA545)
    private static let beakLine = CGColor.hex(0xCF7A2A)

    static func draw(_ pose: Pose, species: Species, coat: Coat, charm: Charm = .none, in ctx: CGContext) {
        let c = Palette.of(species, coat)
        drawShadow(pose, in: ctx)

        ctx.saveGState()
        defer { ctx.restoreGState() }
        let pivot = pose.hang * height
        ctx.translateBy(x: 0, y: pivot + pose.lift)
        ctx.rotate(by: pose.lean)
        ctx.translateBy(x: 0, y: -pivot)
        let tall = max(0.45, 1 + pose.stretch)
        ctx.scaleBy(x: pow(tall, -0.75) * max(0.12, abs(pose.spin)), y: tall)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        let front = pose.spin > 0

        if species == .claude {
            drawClaude(pose, c, charm: charm, in: ctx, front: front)
        } else {
            drawAnimal(pose, species, c, charm: charm, in: ctx, front: front)
        }
        if species == .claude {
            if front, pose.keyboard > 0.5 { drawTypingPaws(pose, species, c, in: ctx) }
            if pose.keyboard > 0.02 { drawLaptop(pose, in: ctx) }
        } else {
            if pose.keyboard > 0.02 { drawKeyboard(pose, in: ctx) }
            if front, pose.keyboard > 0.5 { drawTypingPaws(pose, species, c, in: ctx) }
        }
        if pose.mouse > 0.02 { drawMouse(pose, species, c, in: ctx) }
    }

    private static func drawAnimal(_ pose: Pose, _ species: Species, _ c: Palette, charm: Charm, in ctx: CGContext, front: Bool) {
        // Body
        if front { drawTail(pose, species, c, in: ctx) }
        drawFeet(pose, species, c, in: ctx)
        if front { drawArms(pose, species, c, in: ctx, raised: true) }
        drawBody(c, in: ctx, front: front)
        if charm == .scarf { drawScarf(pose, in: ctx) }
        if front { drawArms(pose, species, c, in: ctx, raised: false) } else { drawTail(pose, species, c, in: ctx) }

        // Head, with its own tilt and bob
        ctx.saveGState()
        ctx.translateBy(x: neck.x + pose.turn * 1.5, y: neck.y + pose.nod)
        ctx.rotate(by: pose.tilt)
        ctx.translateBy(x: -neck.x, y: -neck.y)
        drawEars(pose, species, c, in: ctx, front: front)
        drawHead(species, c, in: ctx, front: front)
        if front { drawFace(pose, species, c, in: ctx) }
        if pose.nightcap > 0.02 {
            drawNightcap(pose, in: ctx)
        } else if front {
            if charm == .bow { drawBow(pose, species, in: ctx) }
            if charm == .flower { drawFlower(pose, species, in: ctx) }
        }
        ctx.restoreGState()
    }

    // MARK: - Body

    static func paint(_ path: CGPath, _ fill: CGColor, _ line: CGColor, in ctx: CGContext) {
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.setStrokeColor(line)
        ctx.setLineWidth(lineWidth)
        ctx.drawPath(using: .fillStroke)
    }

    static func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGRect {
        CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)
    }

    private static func drawShadow(_ pose: Pose, in ctx: CGContext) {
        let near = pose.shadow * (1 - min(1, pose.lift / 60))
        guard near > 0.02 else { return }
        let wide = pow(max(0.45, 1 + pose.stretch), -0.75)
        for (grow, alpha) in [(1.0, 0.07), (0.84, 0.08), (0.64, 0.09)] as [(CGFloat, CGFloat)] {
            ctx.setFillColor(CGColor(srgbRed: 0.12, green: 0.06, blue: 0.08, alpha: alpha * near))
            ctx.fillEllipse(in: oval(0, 0.2, 28 * wide * grow * (0.55 + 0.45 * near), 3.4 * grow))
        }
    }

    /// A smooth rounded shape: flat at the bottom, widest at `waist` (0...1 of its height).
    private static func blob(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, waist: CGFloat, bottom: CGFloat, top: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let mid = y + h * waist
        p.move(to: CGPoint(x: x, y: y))
        p.addCurve(to: CGPoint(x: x + w, y: mid), control1: CGPoint(x: x + w * bottom, y: y), control2: CGPoint(x: x + w, y: mid - h * waist * 0.62))
        p.addCurve(to: CGPoint(x: x, y: y + h), control1: CGPoint(x: x + w, y: mid + h * (1 - waist) * 0.62), control2: CGPoint(x: x + w * top, y: y + h))
        p.addCurve(to: CGPoint(x: x - w, y: mid), control1: CGPoint(x: x - w * top, y: y + h), control2: CGPoint(x: x - w, y: mid + h * (1 - waist) * 0.62))
        p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x - w, y: mid - h * waist * 0.62), control2: CGPoint(x: x - w * bottom, y: y))
        p.closeSubpath()
        return p
    }
    nonisolated(unsafe) private static let bodyShape = blob(x: 0, y: 1, w: 21.5, h: 38, waist: 0.34, bottom: 0.72, top: 0.66)
    nonisolated(unsafe) private static let headShape = blob(x: 0, y: 22, w: 38, h: 55, waist: 0.40, bottom: 0.70, top: 0.60)

    private static func drawBody(_ c: Palette, in ctx: CGContext, front: Bool) {
        ctx.saveGState()
        ctx.addPath(bodyShape)
        ctx.clip()
        ctx.drawRadialGradient(
            c.body, startCenter: CGPoint(x: -4, y: 20), startRadius: 0, endCenter: CGPoint(x: 0, y: 16), endRadius: 28,
            options: [.drawsAfterEndLocation]
        )
        if front {
            ctx.setFillColor(c.belly.copy(alpha: 0.85)!)
            ctx.fillEllipse(in: oval(0, 9, 13, 14))
        }
        // The head's soft shadow on the chest
        ctx.setFillColor(c.line.copy(alpha: 0.16)!)
        ctx.fillEllipse(in: oval(0, 31, 24, 7))
        ctx.restoreGState()
        ctx.addPath(bodyShape)
        ctx.setStrokeColor(c.line)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }

    private static func drawFeet(_ pose: Pose, _ species: Species, _ c: Palette, in ctx: CGContext) {
        for (side, offset) in [(-1.0, pose.leftFoot), (1.0, pose.rightFoot)] as [(CGFloat, CGPoint)] {
            let foot = oval(side * 11.5 + offset.x, 3.6 + offset.y, 8.6, 5)
            paint(CGPath(ellipseIn: foot, transform: nil), species == .duck ? beak : (species == .cat ? c.belly : c.base), species == .duck ? beakLine : c.line, in: ctx)
        }
    }

    /// A soft, bendy limb: a thick curve with an outline.
    private static func limb(
        from a: CGPoint, bend b: CGPoint, to end: CGPoint, width: CGFloat, fill: CGColor, line: CGColor, in ctx: CGContext
    ) {
        for (color, w) in [(line, width + lineWidth * 2), (fill, width)] {
            ctx.setStrokeColor(color)
            ctx.setLineWidth(w)
            ctx.move(to: a)
            ctx.addQuadCurve(to: end, control: b)
            ctx.strokePath()
        }
    }

    /// Resting arms hang in front of the body, raised ones come up from behind the cheeks.
    private static func drawArms(_ pose: Pose, _ species: Species, _ c: Palette, in ctx: CGContext, raised: Bool) {
        guard pose.keyboard < 0.5 else { return }
        let rx: CGFloat = species == .duck ? 6.2 : 5, ry: CGFloat = species == .duck ? 10 : 8.6
        for (side, raise) in [(-1.0, pose.leftPaw), (1.0, pose.rightPaw)] as [(CGFloat, CGFloat)]
        where (raise > 0.25) == raised && !(side > 0 && pose.mouse > 0.5) {
            ctx.saveGState()
            ctx.translateBy(x: side * (18.5 + 8 * raise), y: 25 + 2 * raise)
            ctx.rotate(by: side * (0.38 + raise * 1.75))
            let arm = CGRect(x: -rx, y: -ry * 2 + 3 - raise * 7, width: rx * 2, height: ry * 2 + raise * 7)
            paint(CGPath(roundedRect: arm, cornerWidth: rx, cornerHeight: min(ry, rx * 1.3), transform: nil), c.base, c.line, in: ctx)
            ctx.restoreGState()
        }
    }

    private static func drawTail(_ pose: Pose, _ species: Species, _ c: Palette, in ctx: CGContext) {
        let side: CGFloat = pose.turn > 0 ? -1 : 1
        switch species {
        case .cat:
            let sway = pose.tail
            let from = CGPoint(x: side * 14, y: 8), bend = CGPoint(x: side * (41 + sway * 4), y: 4)
            let to = CGPoint(x: side * (37 + sway * 12), y: 34 - abs(sway) * 3)
            limb(from: from, bend: bend, to: to, width: 8.6, fill: c.base, line: c.line, in: ctx)
            // A pale tip: the last part of the same curve
            func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
            let last = mix(bend, to, 0.72), start = mix(mix(from, bend, 0.72), last, 0.72)
            ctx.setStrokeColor(c.belly)
            ctx.setLineWidth(8.6)
            ctx.move(to: start)
            ctx.addQuadCurve(to: to, control: last)
            ctx.strokePath()
        case .bunny, .bear:
            let r: CGFloat = species == .bunny ? 8 : 5.5
            paint(CGPath(ellipseIn: oval(side * (21 + pose.tail * 1.6), 11, r, r), transform: nil), species == .bunny ? c.belly : c.base, c.line, in: ctx)
        case .claude: break
        case .duck:
            ctx.saveGState()
            ctx.translateBy(x: side * 17, y: 13)
            ctx.rotate(by: side * (0.2 + pose.tail * 0.3))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 0, y: -7))
            p.addQuadCurve(to: CGPoint(x: side * 15, y: 8), control: CGPoint(x: side * 15, y: -6))
            p.addQuadCurve(to: CGPoint(x: 0, y: 8), control: CGPoint(x: side * 6, y: 6))
            p.closeSubpath()
            paint(p, c.base, c.line, in: ctx)
            ctx.restoreGState()
        }
    }

    // MARK: - Head

    private static func drawHead(_ species: Species, _ c: Palette, in ctx: CGContext, front: Bool) {
        ctx.saveGState()
        ctx.addPath(headShape)
        ctx.clip()
        ctx.drawRadialGradient(
            c.body, startCenter: CGPoint(x: -8, y: 60), startRadius: 0, endCenter: CGPoint(x: 0, y: 50), endRadius: 47,
            options: [.drawsAfterEndLocation]
        )
        if front, species == .cat {
            // Three soft stripes on the forehead
            ctx.setStrokeColor(c.shade.copy(alpha: 0.85)!)
            ctx.setLineWidth(3.8)
            for (x, length) in [(-7.5, 5.0), (0.0, 8.0), (7.5, 5.0)] as [(CGFloat, CGFloat)] {
                ctx.move(to: CGPoint(x: x, y: 75))
                ctx.addLine(to: CGPoint(x: x * 0.88, y: 74 - length))
            }
            ctx.strokePath()
        }
        // A soft shine
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.38))
        ctx.translateBy(x: -20, y: 67)
        ctx.rotate(by: 0.6)
        ctx.fillEllipse(in: oval(0, 0, 7, 2.8))
        ctx.restoreGState()
        ctx.addPath(headShape)
        ctx.setStrokeColor(c.line)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }

    private static func drawEars(_ pose: Pose, _ species: Species, _ c: Palette, in ctx: CGContext, front: Bool) {
        let shift = pose.turn * 2
        for side in [-1.0, 1.0] as [CGFloat] {
            switch species {
            case .cat:
                ctx.saveGState()
                ctx.translateBy(x: side * 22 + shift, y: 64)
                ctx.rotate(by: pose.earSwing * 0.5 - side * (0.16 - pose.earLift * 0.25))
                paint(roundedTriangle(CGPoint(x: -15, y: -5), CGPoint(x: side * 5, y: 30), CGPoint(x: 15, y: -5), radius: 6), c.base, c.line, in: ctx)
                if front {
                    ctx.addPath(roundedTriangle(CGPoint(x: -9, y: 1), CGPoint(x: side * 4.2, y: 23), CGPoint(x: 10, y: 1), radius: 4))
                    ctx.setFillColor(c.inner)
                    ctx.fillPath()
                }
                ctx.restoreGState()
            case .bunny:
                let root = CGPoint(x: side * 13 + shift, y: 70)
                let angle = pose.earSwing * 1.1 - side * (0.17 - pose.earLift * 0.7)
                let mid = CGPoint(x: root.x - sin(angle * 0.45) * 23, y: root.y + cos(angle * 0.45) * 23)
                let tip = CGPoint(x: root.x - sin(angle) * 36, y: root.y + max(-0.2, cos(angle)) * 36)
                limb(from: root, bend: mid, to: tip, width: 15.5, fill: c.base, line: c.line, in: ctx)
                if front {
                    ctx.setStrokeColor(c.inner)
                    ctx.setLineWidth(7)
                    ctx.move(to: root)
                    ctx.addQuadCurve(to: CGPoint(x: root.x + (tip.x - root.x) * 0.95, y: root.y + (tip.y - root.y) * 0.95), control: mid)
                    ctx.strokePath()
                }
            case .bear:
                let at = CGPoint(x: side * 26 + shift - pose.earSwing * 6, y: 70 + pose.earLift * 3)
                paint(CGPath(ellipseIn: oval(at.x, at.y, 11, 11), transform: nil), c.base, c.line, in: ctx)
                if front {
                    ctx.setFillColor(c.inner)
                    ctx.fillEllipse(in: oval(at.x, at.y, 6, 6))
                }
            case .claude: break
            case .duck:
                // A tuft of fluff instead of ears
                let tip = CGPoint(x: shift - pose.earSwing * 22 + side * 6.5, y: 87 + pose.earLift * 6)
                limb(
                    from: CGPoint(x: shift * 0.5, y: 73), bend: CGPoint(x: shift - side * 1.5, y: 85), to: tip,
                    width: 3.6, fill: c.base, line: c.line, in: ctx
                )
            }
        }
    }

    private static func drawFace(_ pose: Pose, _ species: Species, _ c: Palette, in ctx: CGContext) {
        // Everything sits low on the head and far apart: that is what makes a face look like a baby's.
        let center = CGPoint(x: pose.turn * 8 + pose.look.dx * 1.6, y: 42 + pose.look.dy * 1.6)
        let near = 1 - abs(pose.turn) * 0.12

        if species == .bear || species == .cat {
            ctx.setFillColor(c.belly.copy(alpha: species == .bear ? 1 : 0.8)!)
            ctx.fillEllipse(in: oval(center.x, center.y - 5.6, 10.5, 7.4))
        }
        for side in [-1.0, 1.0] as [CGFloat] {
            let x = center.x + side * 26 * near
            ctx.setFillColor(CGColor.hex(0xFF7A95, 0.24 * pose.blush))
            ctx.fillEllipse(in: oval(x, center.y - 6.5, 7.6, 5))
            ctx.setFillColor(CGColor.hex(0xFF7A95, 0.42 * pose.blush))
            ctx.fillEllipse(in: oval(x, center.y - 6.5, 5.4, 3.3))
        }
        if species == .cat {
            // Short, fine whiskers; the side turned away hides its own
            ctx.setStrokeColor(c.line.copy(alpha: 0.75)!)
            ctx.setLineWidth(1.3)
            for side in [-1.0, 1.0] as [CGFloat] where pose.turn * side < 0.45 {
                for (y, slope) in [(-4.2, 1.4), (-8.6, -1.0)] as [(CGFloat, CGFloat)] {
                    ctx.move(to: CGPoint(x: center.x + side * 30, y: center.y + y))
                    ctx.addLine(to: CGPoint(x: center.x + side * 41, y: center.y + y + slope))
                }
            }
            ctx.strokePath()
        }
        for side in [-1.0, 1.0] as [CGFloat] {
            drawEye(pose, at: CGPoint(x: center.x + side * 17 * near, y: center.y + 3.5), side: side, in: ctx)
        }
        if species == .duck {
            drawBeak(pose, at: CGPoint(x: center.x + pose.turn * 2, y: center.y - 3.5), in: ctx)
        } else {
            drawMuzzle(pose, species, at: CGPoint(x: center.x + pose.turn * 1.5, y: center.y - 2.4), in: ctx)
        }
        drawShades(pose, at: CGPoint(x: center.x, y: center.y + 3.5), apart: 17 * near, lens: CGSize(width: 23, height: 15), corner: 6, in: ctx)
    }

    private static func drawEye(_ pose: Pose, at point: CGPoint, side: CGFloat, in ctx: CGContext) {
        ctx.setStrokeColor(ink)
        ctx.setFillColor(ink)
        ctx.setLineWidth(2.9)
        switch pose.eyes {
        case .happy:
            ctx.move(to: CGPoint(x: point.x - 6.6, y: point.y - 2.6))
            ctx.addQuadCurve(to: CGPoint(x: point.x + 6.6, y: point.y - 2.6), control: CGPoint(x: point.x, y: point.y + 9))
            ctx.strokePath()
        case .asleep:
            ctx.move(to: CGPoint(x: point.x - 6.2, y: point.y - 1))
            ctx.addQuadCurve(to: CGPoint(x: point.x + 6.2, y: point.y - 1), control: CGPoint(x: point.x, y: point.y - 7.5))
            ctx.strokePath()
        case .squeezed:
            ctx.move(to: CGPoint(x: point.x + side * 5.5, y: point.y + 5))
            ctx.addLine(to: CGPoint(x: point.x - side * 4.5, y: point.y))
            ctx.addLine(to: CGPoint(x: point.x + side * 5.5, y: point.y - 5))
            ctx.strokePath()
        case .open, .wide:
            let big: CGFloat = pose.eyes == .wide ? 1.12 : 1
            let rx = 7.3 * big, ry = 9 * big * pose.lid
            let at = CGPoint(x: point.x + pose.look.dx * 1.8, y: point.y + pose.look.dy * 1.4)
            guard ry > 2.2 else {
                ctx.move(to: CGPoint(x: at.x - 6.2, y: at.y))
                ctx.addQuadCurve(to: CGPoint(x: at.x + 6.2, y: at.y), control: CGPoint(x: at.x, y: at.y - 3.4))
                ctx.strokePath()
                return
            }
            let lid = pose.lid
            ctx.saveGState()
            ctx.addEllipse(in: oval(at.x, at.y, rx, ry))
            ctx.clip()
            ctx.fill(oval(at.x, at.y, rx, ry))
            // Light glows up from the bottom of the eye
            ctx.setFillColor(CGColor.hex(0x7A4A50))
            ctx.fillEllipse(in: oval(at.x, at.y - ry * 0.62, rx * 0.86, ry * 0.62))
            ctx.setFillColor(CGColor.hex(0xD98F86))
            ctx.fillEllipse(in: oval(at.x, at.y - ry * 0.88, rx * 0.62, ry * 0.36))
            ctx.restoreGState()
            // One big sparkle, one small, and a glint
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            let g = CGPoint(x: pose.look.dx * 0.9, y: pose.look.dy * 0.6)
            ctx.fillEllipse(in: oval(at.x - 2.3 + g.x, at.y + ry * 0.36 + g.y, 3.1, 3.4 * lid))
            ctx.fillEllipse(in: oval(at.x + 2.9 + g.x, at.y - ry * 0.20 + g.y, 1.7, 1.8 * lid))
        }
    }

    private static func drawMuzzle(_ pose: Pose, _ species: Species, at p: CGPoint, in ctx: CGContext) {
        let bear = species == .bear
        ctx.setFillColor(bear ? ink : CGColor.hex(0xEE7F95))
        ctx.fillEllipse(in: oval(p.x, p.y, bear ? 3.4 : 2.5, bear ? 2.4 : 1.8))
        let top = p.y - (bear ? 2.2 : 1.6)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(1.9)
        switch pose.mouth {
        case .smile:
            for side in [-1.0, 1.0] as [CGFloat] {
                ctx.move(to: CGPoint(x: p.x, y: top - 0.6))
                ctx.addQuadCurve(to: CGPoint(x: p.x + side * 5.4, y: top - 1), control: CGPoint(x: p.x + side * 3, y: top - 5.4))
            }
            ctx.strokePath()
        case .open:
            let mouth = CGMutablePath()
            mouth.move(to: CGPoint(x: p.x - 5, y: top - 0.9))
            mouth.addQuadCurve(to: CGPoint(x: p.x + 5, y: top - 0.9), control: CGPoint(x: p.x, y: top - 2.4))
            mouth.addCurve(to: CGPoint(x: p.x - 5, y: top - 0.9), control1: CGPoint(x: p.x + 4.4, y: top - 10.4), control2: CGPoint(x: p.x - 4.4, y: top - 10.4))
            ctx.saveGState()
            ctx.addPath(mouth)
            ctx.clip()
            ctx.setFillColor(CGColor.hex(0xA33B50))
            ctx.fill(CGRect(x: p.x - 8, y: top - 13, width: 16, height: 14))
            ctx.setFillColor(CGColor.hex(0xFF95A6))
            ctx.fillEllipse(in: oval(p.x, top - 8.2, 3.8, 3))
            ctx.restoreGState()
            ctx.addPath(mouth)
            ctx.strokePath()
        case .small:
            ctx.setFillColor(CGColor.hex(0xA33B50))
            ctx.addEllipse(in: oval(p.x, top - 3.6, 2, 2.4))
            ctx.drawPath(using: .fillStroke)
        case .chew(let phase):
            let open = 1.5 + 2.6 * abs(phase)
            ctx.setFillColor(CGColor.hex(0xA33B50))
            ctx.addEllipse(in: CGRect(x: p.x - 3.2, y: top - 1.4 - open, width: 6.4, height: open))
            ctx.drawPath(using: .fillStroke)
        }
    }

    private static func drawBeak(_ pose: Pose, at p: CGPoint, in ctx: CGContext) {
        let gap: CGFloat = switch pose.mouth {
        case .smile: 0
        case .open: 5
        case .small: 2.5
        case .chew(let phase): 3.6 * abs(phase)
        }
        if gap > 0.4 { paint(CGPath(ellipseIn: oval(p.x, p.y - 1.4 - gap, 5.4, 3.2), transform: nil), CGColor.hex(0xEC8240), beakLine, in: ctx) }
        let top = CGMutablePath()
        top.move(to: CGPoint(x: p.x - 8.4, y: p.y - 1.4))
        top.addCurve(to: CGPoint(x: p.x + 8.4, y: p.y - 1.4), control1: CGPoint(x: p.x - 5.6, y: p.y + 6.6), control2: CGPoint(x: p.x + 5.6, y: p.y + 6.6))
        top.addCurve(to: CGPoint(x: p.x - 8.4, y: p.y - 1.4), control1: CGPoint(x: p.x + 5.6, y: p.y - 5.4), control2: CGPoint(x: p.x - 5.6, y: p.y - 5.4))
        paint(top, beak, beakLine, in: ctx)
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.5))
        ctx.fillEllipse(in: oval(p.x - 1.8, p.y + 2, 2.1, 0.9))
    }

    // MARK: - Things to wear

    /// `half` is half the width of the neck it goes around, `up` moves it higher.
    static func drawScarf(_ pose: Pose, half: CGFloat = 21, up: CGFloat = 0, in ctx: CGContext) {
        let red = CGColor.hex(0xF2647C), dark = CGColor.hex(0xB23A54)
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: 0, y: up)
        ctx.saveGState()
        ctx.translateBy(x: half - 12 + pose.turn * 3, y: 20)
        ctx.rotate(by: 0.16 - pose.earSwing * 0.8)
        paint(CGPath(roundedRect: CGRect(x: -5, y: -15, width: 10, height: 16), cornerWidth: 3.5, cornerHeight: 3.5, transform: nil), red, dark, in: ctx)
        ctx.setStrokeColor(CGColor.hex(0xFFD3DB))
        ctx.setLineWidth(2)
        ctx.move(to: CGPoint(x: -3.4, y: -10.6))
        ctx.addLine(to: CGPoint(x: 3.4, y: -10.6))
        ctx.strokePath()
        ctx.restoreGState()
        paint(CGPath(roundedRect: CGRect(x: -half, y: 14.5, width: half * 2, height: 11), cornerWidth: 5.2, cornerHeight: 5.2, transform: nil), red, dark, in: ctx)
    }

    /// Where a bow or flower sits: beside the ear, or on top for the tuft.
    private static func charmSpot(_ pose: Pose, _ species: Species) -> CGPoint {
        switch species {
        case .duck: CGPoint(x: 19 + pose.turn * 2, y: 71)
        case .bunny: CGPoint(x: 21 + pose.turn * 2, y: 69)
        case .claude: CGPoint(x: 21 + pose.turn * 2, y: 60)
        default: CGPoint(x: 15 + pose.turn * 2, y: 74)
        }
    }

    static func drawBow(_ pose: Pose, _ species: Species, in ctx: CGContext) {
        let pink = CGColor.hex(0xFF7F9F), dark = CGColor.hex(0xBE4568)
        let spot = charmSpot(pose, species)
        ctx.saveGState()
        ctx.translateBy(x: spot.x, y: spot.y)
        ctx.rotate(by: -0.32 + pose.earSwing * 0.3)
        for side in [-1.0, 1.0] as [CGFloat] {
            let wing = CGMutablePath()
            wing.move(to: .zero)
            wing.addCurve(to: CGPoint(x: side * 13, y: 6.5), control1: CGPoint(x: side * 4, y: 4), control2: CGPoint(x: side * 8, y: 10))
            wing.addCurve(to: CGPoint(x: side * 13, y: -6.5), control1: CGPoint(x: side * 16, y: 3), control2: CGPoint(x: side * 16, y: -3))
            wing.addCurve(to: .zero, control1: CGPoint(x: side * 8, y: -10), control2: CGPoint(x: side * 4, y: -4))
            wing.closeSubpath()
            paint(wing, pink, dark, in: ctx)
        }
        paint(CGPath(ellipseIn: oval(0, 0, 4, 4.4), transform: nil), CGColor.hex(0xFFA3BA), dark, in: ctx)
        ctx.restoreGState()
    }

    static func drawFlower(_ pose: Pose, _ species: Species, in ctx: CGContext) {
        let spot = charmSpot(pose, species)
        ctx.saveGState()
        ctx.translateBy(x: spot.x, y: spot.y)
        ctx.rotate(by: 0.2 + pose.earSwing * 0.3)
        var petals: CGPath = CGPath(ellipseIn: oval(0, 0, 3, 3), transform: nil)
        for i in 0..<5 {
            let a = CGFloat(i) * .pi * 2 / 5
            petals = petals.union(CGPath(ellipseIn: oval(sin(a) * 6, cos(a) * 6, 4.7, 4.7), transform: nil))
        }
        paint(petals, CGColor.hex(0xFFFFFF), CGColor.hex(0xB58A9A), in: ctx)
        paint(CGPath(ellipseIn: oval(0, 0, 3.5, 3.5), transform: nil), CGColor.hex(0xFFD04F), CGColor.hex(0xD9A02B), in: ctx)
        ctx.restoreGState()
    }

    // MARK: - Props

    private static func drawTypingPaws(_ pose: Pose, _ species: Species, _ c: Palette, in ctx: CGContext) {
        for (side, key) in [(-1.0, pose.leftKey), (1.0, pose.rightKey)] as [(CGFloat, CGFloat)] {
            // Claude's hands show at both sides of the laptop.
            let paw = species == .claude ? oval(side * 29, 10 - 5 * key, 6, 5.4) : oval(side * 14, 16 - 5.5 * key, 6.2, 5.8)
            let shape = species == .claude ? CGPath(roundedRect: paw, cornerWidth: 2.2, cornerHeight: 2.2, transform: nil) : CGPath(ellipseIn: paw, transform: nil)
            paint(shape, c.base, c.line, in: ctx)
        }
    }

    private static func drawKeyboard(_ pose: Pose, in ctx: CGContext) {
        let pop = pose.keyboard
        ctx.saveGState()
        ctx.translateBy(x: 0, y: -2)
        ctx.scaleBy(x: pop, y: pop)
        let slab = CGPath(roundedRect: CGRect(x: -31, y: -1, width: 62, height: 13), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil)
        ctx.addPath(slab)
        ctx.setFillColor(CGColor.hex(0xF4F1F6))
        ctx.setStrokeColor(CGColor.hex(0x6D6478))
        ctx.setLineWidth(lineWidth)
        ctx.drawPath(using: .fillStroke)
        for row in 0..<2 {
            for column in 0..<9 {
                let x = -27 + CGFloat(column) * 6.1, y = 1.8 + CGFloat(row) * 4.6
                let pressed = column < 4 ? pose.leftKey : (column > 4 ? pose.rightKey : 0)
                let glow = (column + row) % 2 == 0 ? pressed : 0
                let key = CGPath(roundedRect: CGRect(x: x, y: y, width: 4.8, height: 3.4), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil)
                ctx.setFillColor(glow > 0.3 ? CGColor.hex(0xFF9CB4) : CGColor.hex(0xCFC8D8))
                ctx.addPath(key)
                ctx.fillPath()
                if pose.glow > 0.02 {
                    ctx.setFillColor(rainbow(CGFloat(column) / 11 + CGFloat(row) * 0.06 + pose.hue, pose.glow))
                    ctx.addPath(key)
                    ctx.fillPath()
                }
            }
        }
        ctx.restoreGState()
    }

    /// A bright colour from around the colour wheel.
    static func rainbow(_ turn: CGFloat, _ alpha: CGFloat) -> CGColor {
        func part(_ shift: CGFloat) -> CGFloat { 0.68 + 0.32 * cos((turn + shift) * 2 * .pi) }
        return CGColor(srgbRed: part(0), green: part(-1.0 / 3), blue: part(1.0 / 3), alpha: alpha)
    }

    /// Slides down over the eyes. `apart` is how far each lens is from the middle.
    static func drawShades(_ pose: Pose, at p: CGPoint, apart: CGFloat, lens: CGSize, corner: CGFloat, in ctx: CGContext) {
        guard pose.shades > 0.02 else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setAlpha(min(1, pose.shades * 1.6))
        ctx.translateBy(x: p.x, y: p.y + (1 - pose.shades) * 26)
        let dark = CGColor.hex(0x1E1B26)
        ctx.setStrokeColor(dark)
        ctx.setLineWidth(3)
        ctx.move(to: CGPoint(x: -apart, y: lens.height * 0.26))
        ctx.addLine(to: CGPoint(x: apart, y: lens.height * 0.26))
        ctx.strokePath()
        for side in [-1.0, 1.0] as [CGFloat] {
            let glass = CGRect(x: side * apart - lens.width / 2, y: -lens.height / 2, width: lens.width, height: lens.height)
            let shape = CGPath(roundedRect: glass, cornerWidth: corner, cornerHeight: corner, transform: nil)
            ctx.addPath(shape)
            ctx.setFillColor(dark)
            ctx.fillPath()
            // The coloured keys shine back in the glass.
            ctx.saveGState()
            ctx.addPath(shape)
            ctx.clip()
            ctx.setFillColor(rainbow(pose.hue + side * 0.12, 0.38))
            ctx.fill(CGRect(x: glass.minX, y: glass.minY, width: glass.width, height: glass.height * 0.3))
            ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.75))
            ctx.setLineWidth(2.2)
            ctx.move(to: CGPoint(x: glass.minX + 4.5, y: glass.midY + 0.5))
            ctx.addLine(to: CGPoint(x: glass.minX + 9, y: glass.maxY - 2.5))
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    /// The mouse lies in front of the pet with its buttons towards us; the paw rests on its back.
    private static func drawMouse(_ pose: Pose, _ species: Species, _ c: Palette, in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: 17, y: -3)
        ctx.scaleBy(x: pose.mouse, y: pose.mouse)
        let line = CGColor.hex(0x6D6478)
        let body = CGPath(roundedRect: CGRect(x: -9.5, y: 0, width: 19, height: 24), cornerWidth: 8.5, cornerHeight: 9.5, transform: nil)
        ctx.addPath(body)
        ctx.setFillColor(CGColor.hex(0xF4F1F6))
        ctx.fillPath()
        ctx.saveGState()
        ctx.addPath(body)
        ctx.clip()
        for (x, press) in [(-9.5, pose.leftClick), (0, pose.rightClick)] as [(CGFloat, CGFloat)] where press > 0.04 {
            ctx.setFillColor(CGColor.hex(0xFF8FAB, min(1, press * 1.5)))
            ctx.fill(CGRect(x: x, y: 0, width: 9.5, height: 11.5))
        }
        ctx.setStrokeColor(line.copy(alpha: 0.6)!)
        ctx.setLineWidth(1.2)
        ctx.move(to: CGPoint(x: -10, y: 11.5))
        ctx.addLine(to: CGPoint(x: 10, y: 11.5))
        ctx.move(to: CGPoint(x: 0, y: 0))
        ctx.addLine(to: CGPoint(x: 0, y: 11.5))
        ctx.strokePath()
        ctx.restoreGState()
        ctx.addPath(body)
        ctx.setStrokeColor(line)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()

        // The wheel, with a notch that runs along while scrolling
        let wheel = CGPath(roundedRect: CGRect(x: -2, y: 3.4, width: 4, height: 6.6), cornerWidth: 2, cornerHeight: 2, transform: nil)
        ctx.saveGState()
        ctx.addPath(wheel)
        ctx.clip()
        ctx.setFillColor(line)
        ctx.fill(CGRect(x: -3, y: 3, width: 6, height: 8))
        ctx.setFillColor(CGColor.hex(0xFFC3D2))
        for i in -1...2 {
            let y = 3.4 + (CGFloat(i) + 1 - pose.wheel.truncatingRemainder(dividingBy: 1)) * 3.3
            ctx.fill(CGRect(x: -2, y: y, width: 4, height: 1.3))
        }
        ctx.restoreGState()

        // Little lines jump off the button that was clicked
        for (side, press) in [(-1.0, pose.leftClick), (1.0, pose.rightClick)] as [(CGFloat, CGFloat)] where press > 0.06 {
            ctx.setLineWidth(2)
            ctx.setStrokeColor(CGColor.hex(0xFF7F9F, min(1, press * 1.6)))
            let out = (1 - press) * 5
            for angle in [-0.55, 0.05, 0.65] as [CGFloat] {
                let d = CGVector(dx: cos(angle) * side, dy: sin(angle))
                ctx.move(to: CGPoint(x: side * 8 + d.dx * (4 + out), y: 6 + d.dy * (4 + out)))
                ctx.addLine(to: CGPoint(x: side * 8 + d.dx * (8 + out), y: 6 + d.dy * (8 + out)))
            }
            ctx.strokePath()
        }

        let press = max(pose.leftClick, pose.rightClick)
        let paw = oval(0, 20 - 2.6 * press, 6.4, 5.8)
        let shape = species == .claude ? CGPath(roundedRect: paw, cornerWidth: 2.2, cornerHeight: 2.2, transform: nil) : CGPath(ellipseIn: paw, transform: nil)
        paint(shape, c.base, c.line, in: ctx)
    }

    static func drawNightcap(_ pose: Pose, top: CGFloat = height, in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: 5 + pose.turn * 2, y: top - 9)
        ctx.scaleBy(x: pose.nightcap, y: pose.nightcap)
        ctx.rotate(by: -0.12)
        let line = CGColor.hex(0x3E4A86)
        let cap = CGMutablePath()
        cap.move(to: CGPoint(x: -20, y: 2))
        cap.addCurve(to: CGPoint(x: 34, y: 10), control1: CGPoint(x: -10, y: 34), control2: CGPoint(x: 22, y: 36))
        cap.addCurve(to: CGPoint(x: 20, y: 2), control1: CGPoint(x: 27, y: 18), control2: CGPoint(x: 23, y: 14))
        cap.closeSubpath()
        ctx.saveGState()
        ctx.addPath(cap)
        ctx.clip()
        ctx.setFillColor(CGColor.hex(0x7B8DE0))
        ctx.fill(CGRect(x: -30, y: -5, width: 80, height: 50))
        ctx.setStrokeColor(CGColor.hex(0xA9B6F2))
        ctx.setLineWidth(5)
        for x in [-8.0, 6.0, 20.0] {
            ctx.move(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x + 5, y: 40))
        }
        ctx.strokePath()
        ctx.restoreGState()
        ctx.addPath(cap)
        ctx.setStrokeColor(line)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.addPath(CGPath(roundedRect: CGRect(x: -23, y: -3, width: 46, height: 8.5), cornerWidth: 4.2, cornerHeight: 4.2, transform: nil))
        ctx.drawPath(using: .fillStroke)
        ctx.addEllipse(in: CGRect(x: 29, y: 2, width: 11, height: 11))
        ctx.drawPath(using: .fillStroke)
        ctx.restoreGState()
    }

    static func roundedTriangle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, radius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: (c.x + a.x) / 2, y: (c.y + a.y) / 2))
        p.addArc(tangent1End: a, tangent2End: b, radius: radius)
        p.addArc(tangent1End: b, tangent2End: c, radius: radius)
        p.addArc(tangent1End: c, tangent2End: a, radius: radius)
        p.closeSubpath()
        return p
    }
}
