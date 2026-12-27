import AppKit
import CoreGraphics

/// Hearts, dust, z's, snacks and the speech bubble.
enum ExtrasArt {
    /// Draws a particle around (0, 0).
    static func draw(_ p: Particle, in ctx: CGContext) {
        let t = p.age / p.life
        let grow = min(1, p.age / 0.14)
        let fade = t < 0.6 ? 1 : max(0, (1 - t) / 0.4)
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setAlpha(fade)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let s = p.size
        switch p.kind {
        case .heart:
            ctx.translateBy(x: sin(p.age * 5 + p.wobble) * 3, y: 0)
            ctx.rotate(by: sin(p.age * 4 + p.wobble) * 0.18)
            // A quick overshoot makes them pop out.
            let pop = grow < 1 ? grow * 1.25 : 1 + 0.25 * max(0, 1 - (p.age - 0.14) / 0.12)
            ctx.scaleBy(x: pop, y: pop)
            ctx.addPath(heart(s))
            ctx.setFillColor(CGColor.hex(0xFF6B8B))
            ctx.setStrokeColor(CGColor.hex(0xFFFFFF, 0.95))
            ctx.setLineWidth(1.6)
            ctx.drawPath(using: .fillStroke)
        case .dust:
            let r = s * (0.5 + t * 0.7)
            ctx.setFillColor(CGColor.hex(0xF4EEE8, 0.75))
            ctx.fillEllipse(in: CGRect(x: -r, y: -r * 0.8, width: r * 2, height: r * 1.6))
        case .zzz:
            ctx.translateBy(x: sin(p.age * 2.4) * 4, y: 0)
            ctx.scaleBy(x: grow * (0.7 + t * 0.5), y: grow * (0.7 + t * 0.5))
            for (color, width) in [(CGColor.hex(0xFFFFFF, 0.95), 4.6), (CGColor.hex(0x7B8DE0), 2.2)] as [(CGColor, CGFloat)] {
                ctx.setStrokeColor(color)
                ctx.setLineWidth(width)
                ctx.move(to: CGPoint(x: -s / 2, y: s / 2))
                ctx.addLine(to: CGPoint(x: s / 2, y: s / 2))
                ctx.addLine(to: CGPoint(x: -s / 2, y: -s / 2))
                ctx.addLine(to: CGPoint(x: s / 2, y: -s / 2))
                ctx.strokePath()
            }
        case .sparkle, .spark:
            ctx.rotate(by: p.age * 3 + p.wobble)
            let r = s * (1 - t * 0.5) * grow
            let star = CGMutablePath()
            star.move(to: CGPoint(x: 0, y: r))
            for i in 1...4 {
                let a = CGFloat(i) * .pi / 2
                star.addQuadCurve(to: CGPoint(x: sin(a) * r, y: cos(a) * r), control: .zero)
            }
            ctx.addPath(star)
            ctx.setFillColor(CGColor.hex([0xFFD54D, 0xFF8FAE, 0x8FC9FF][Int(p.wobble) % 3]))
            ctx.setStrokeColor(CGColor.hex(0xFFFFFF, 0.9))
            ctx.setLineWidth(1)
            ctx.drawPath(using: .fillStroke)
        case .code:
            ctx.translateBy(x: sin(p.age * 3 + p.wobble) * 3, y: 0)
            ctx.scaleBy(x: grow, y: grow)
            let signs = [">_", "{ }", "</>", "( )", "=>", "#"]
            let font = CTFontCreateUIFontForLanguage(.userFixedPitch, s, nil) ?? CTFontCreateWithName("Menlo-Bold" as CFString, s, nil)
            // A pale edge first, so it can be read on any wallpaper.
            for (color, stroke) in [(CGColor.hex(0xFFFFFF, 0.95), 28.0), (CGColor.hex(0xC4552F), -5.0)] as [(CGColor, Double)] {
                let text = NSAttributedString(string: signs[Int(p.wobble * 10) % signs.count], attributes: [
                    kCTFontAttributeName as NSAttributedString.Key: font,
                    kCTForegroundColorAttributeName as NSAttributedString.Key: color,
                    kCTStrokeColorAttributeName as NSAttributedString.Key: color,
                    kCTStrokeWidthAttributeName as NSAttributedString.Key: stroke
                ])
                let line = CTLineCreateWithAttributedString(text)
                ctx.textPosition = CGPoint(x: -CTLineGetTypographicBounds(line, nil, nil, nil) / 2, y: -s * 0.35)
                CTLineDraw(line, ctx)
            }
        case .crumb:
            ctx.setFillColor(CGColor.hex(0xE0A25A))
            ctx.fillEllipse(in: CGRect(x: -s, y: -s, width: s * 2, height: s * 2))
        case .note:
            ctx.translateBy(x: sin(p.age * 6 + p.wobble) * 4, y: 0)
            ctx.scaleBy(x: grow, y: grow)
            for (color, extra) in [(CGColor.hex(0xFFFFFF, 0.95), 2.6), (CGColor.hex(0xFF7FA0), 0)] as [(CGColor, CGFloat)] {
                ctx.setStrokeColor(color)
                ctx.setFillColor(color)
                ctx.setLineWidth(2 + extra)
                ctx.addEllipse(in: CGRect(x: -s * 0.55, y: -s * 0.7, width: s * 0.75, height: s * 0.58).insetBy(dx: -extra / 2, dy: -extra / 2))
                ctx.fillPath()
                ctx.move(to: CGPoint(x: s * 0.2, y: -s * 0.4))
                ctx.addLine(to: CGPoint(x: s * 0.2, y: s * 0.7))
                ctx.addQuadCurve(to: CGPoint(x: s * 0.7, y: s * 0.25), control: CGPoint(x: s * 0.6, y: s * 0.62))
                ctx.strokePath()
            }
        case .surprise:
            let pop = grow < 1 ? grow * 1.2 : 1
            ctx.scaleBy(x: pop, y: pop)
            for (color, extra) in [(CGColor.hex(0xFFFFFF, 0.95), 3), (CGColor.hex(0xFF8A3D), 0)] as [(CGColor, CGFloat)] {
                ctx.setStrokeColor(color)
                ctx.setLineWidth(4 + extra)
                ctx.move(to: CGPoint(x: 0, y: s))
                ctx.addLine(to: CGPoint(x: 0, y: s * 0.25))
                ctx.move(to: CGPoint(x: 0, y: -s * 0.35))
                ctx.addLine(to: CGPoint(x: 0, y: -s * 0.36))
                ctx.strokePath()
            }
        }
    }

    static func heart(_ s: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: -s * 0.9))
        p.addCurve(to: CGPoint(x: 0, y: s * 0.45), control1: CGPoint(x: -s * 1.7, y: s * 0.15), control2: CGPoint(x: -s * 0.75, y: s * 1.25))
        p.addCurve(to: CGPoint(x: 0, y: -s * 0.9), control1: CGPoint(x: s * 0.75, y: s * 1.25), control2: CGPoint(x: s * 1.7, y: s * 0.15))
        p.closeSubpath()
        return p
    }

    // MARK: - Snacks

    /// Each animal has its own favourite. Drawn standing on (0, 0), about 28 wide.
    static func drawTreat(_ treat: Treat, for species: Species, in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: 0, y: 12)
        ctx.rotate(by: sin(treat.spin) * 0.5)
        // It gets smaller with every bite.
        let left = max(0.28, treat.left)
        ctx.scaleBy(x: left, y: left)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.setLineWidth(1.9)
        switch species {
        case .cat: drawFish(in: ctx)
        case .bunny: drawCarrot(in: ctx)
        case .bear: drawStrawberry(in: ctx)
        case .duck: drawCookie(in: ctx)
        case .claude: drawSpark(in: ctx)
        }
    }

    private static func drawFish(in ctx: CGContext) {
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: 8, y: 0))
        tail.addLine(to: CGPoint(x: 18, y: 7))
        tail.addQuadCurve(to: CGPoint(x: 18, y: -7), control: CGPoint(x: 14, y: 0))
        tail.closeSubpath()
        let body = CGPath(ellipseIn: CGRect(x: -15, y: -8, width: 26, height: 16), transform: nil)
        ctx.addPath(tail.union(body))
        ctx.setFillColor(CGColor.hex(0x7EC8E8))
        ctx.setStrokeColor(CGColor.hex(0x2F6E92))
        ctx.drawPath(using: .fillStroke)
        ctx.setFillColor(CGColor.hex(0xCDEDF8))
        ctx.fillEllipse(in: CGRect(x: -11, y: -6.5, width: 17, height: 6))
        ctx.setFillColor(CGColor.hex(0x24303A))
        ctx.fillEllipse(in: CGRect(x: -10.5, y: 0.5, width: 3.6, height: 3.6))
        ctx.move(to: CGPoint(x: -2, y: 4))
        ctx.addQuadCurve(to: CGPoint(x: -2, y: -4), control: CGPoint(x: -5, y: 0))
        ctx.setLineWidth(1.4)
        ctx.strokePath()
    }

    private static func drawCarrot(in ctx: CGContext) {
        ctx.rotate(by: 0.35)
        ctx.setStrokeColor(CGColor.hex(0x3F8A44))
        ctx.setLineWidth(4)
        for tip in [CGPoint(x: 19, y: 6), CGPoint(x: 21, y: 0), CGPoint(x: 18, y: -6)] {
            ctx.move(to: CGPoint(x: 10, y: 0))
            ctx.addLine(to: tip)
        }
        ctx.strokePath()
        ctx.addPath(PetArt.roundedTriangle(CGPoint(x: 13, y: 10), CGPoint(x: -19, y: 0), CGPoint(x: 13, y: -10), radius: 4.5))
        ctx.setFillColor(CGColor.hex(0xFF9A3D))
        ctx.setStrokeColor(CGColor.hex(0xB55A14))
        ctx.setLineWidth(1.9)
        ctx.drawPath(using: .fillStroke)
        ctx.setLineWidth(1.4)
        for x in [6.0, 0.0, -6.0] {
            ctx.move(to: CGPoint(x: x, y: 5 - (6 - x) * 0.18))
            ctx.addLine(to: CGPoint(x: x - 0.6, y: 1.5))
        }
        ctx.strokePath()
    }

    private static func drawStrawberry(in ctx: CGContext) {
        ctx.addPath(PetArt.roundedTriangle(CGPoint(x: -14, y: 9), CGPoint(x: 0, y: -15), CGPoint(x: 14, y: 9), radius: 6))
        ctx.setFillColor(CGColor.hex(0xFF5D6E))
        ctx.setStrokeColor(CGColor.hex(0xA32A3A))
        ctx.drawPath(using: .fillStroke)
        ctx.setFillColor(CGColor.hex(0xFFE08A))
        for p in [CGPoint(x: -5, y: 1), CGPoint(x: 4, y: 2), CGPoint(x: 0, y: -4), CGPoint(x: -1, y: 5)] {
            ctx.fillEllipse(in: CGRect(x: p.x - 1, y: p.y - 1.4, width: 2, height: 2.8))
        }
        ctx.setStrokeColor(CGColor.hex(0x3F8A44))
        ctx.setLineWidth(4)
        for tip in [CGPoint(x: -7, y: 8), CGPoint(x: 0, y: 6), CGPoint(x: 7, y: 8), CGPoint(x: 1, y: 14)] {
            ctx.move(to: CGPoint(x: 0, y: 10))
            ctx.addLine(to: tip)
        }
        ctx.strokePath()
    }

    private static func drawCookie(in ctx: CGContext) {
        ctx.addEllipse(in: CGRect(x: -12, y: -12, width: 24, height: 24))
        ctx.setFillColor(CGColor.hex(0xE8B06A))
        ctx.setStrokeColor(CGColor.hex(0x8F5A24))
        ctx.drawPath(using: .fillStroke)
        ctx.setFillColor(CGColor.hex(0x6B3F1D))
        for p in [CGPoint(x: -5, y: 4), CGPoint(x: 4, y: 5), CGPoint(x: 0, y: -2), CGPoint(x: 6, y: -4), CGPoint(x: -6, y: -5)] {
            ctx.fillEllipse(in: CGRect(x: p.x - 1.9, y: p.y - 1.9, width: 3.8, height: 3.8))
        }
    }

    /// Claude's star: soft rays of slightly different lengths.
    private static func drawSpark(in ctx: CGContext) {
        let lengths: [CGFloat] = [14, 11.5, 13.5, 12, 14, 11, 13, 12.5, 14, 11.5, 13]
        for (color, width) in [(CGColor.hex(0x91442A), 6.6), (CGColor.hex(0xE8835F), 3.4)] as [(CGColor, CGFloat)] {
            ctx.setStrokeColor(color)
            ctx.setLineWidth(width)
            for (i, length) in lengths.enumerated() {
                let a = CGFloat(i) * .pi * 2 / CGFloat(lengths.count) + 0.1
                ctx.move(to: .zero)
                ctx.addLine(to: CGPoint(x: sin(a) * length, y: cos(a) * length))
            }
            ctx.strokePath()
        }
    }

    // MARK: - Speech bubble

    private static func bubbleText(_ text: String) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineSpacing = 1
        let base = NSFont.systemFont(ofSize: 12, weight: .semibold)
        let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 12) } ?? base
        return NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: NSColor(srgbRed: 0.30, green: 0.22, blue: 0.24, alpha: 1), .paragraphStyle: style
        ])
    }

    /// The bubble's tail points at (0, 0). `pop` is 0...1.
    static func drawBubble(_ text: String, pop: CGFloat, in ctx: CGContext) {
        guard pop > 0.02 else { return }
        let string = bubbleText(text)
        let tight = string.boundingRect(with: CGSize(width: 190, height: 200), options: [.usesLineFragmentOrigin]).size
        // Rounded up with a little room, or the last word of a line wraps and the text gets cut off.
        let size = CGSize(width: tight.width.rounded(.up) + 4, height: tight.height.rounded(.up))
        let box = CGRect(x: -size.width / 2 - 12, y: 8, width: size.width + 24, height: size.height + 14)
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.scaleBy(x: pop, y: pop)
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: -7, y: 12))
        tail.addLine(to: CGPoint(x: 0, y: 0))
        tail.addLine(to: CGPoint(x: 7, y: 12))
        tail.closeSubpath()
        let shape = CGPath(roundedRect: box, cornerWidth: 13, cornerHeight: 13, transform: nil).union(tail)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 6, color: CGColor(gray: 0, alpha: 0.22))
        ctx.addPath(shape)
        ctx.setFillColor(CGColor.hex(0xFFFDFB))
        ctx.fillPath()
        ctx.restoreGState()
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        string.draw(with: CGRect(x: box.minX + 12, y: box.minY + 7, width: size.width, height: size.height), options: [.usesLineFragmentOrigin])
        NSGraphicsContext.current = previous
    }
}

extension Pet {
    /// Draws the pet and everything around it. `origin` is the screen point at the context's (0, 0).
    func draw(coat: Coat, charm: Charm = .none, origin: CGPoint, in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: position.x - origin.x, y: position.y - origin.y)
        ctx.scaleBy(x: scale, y: scale)
        PetArt.draw(pose, species: species, coat: coat, charm: charm, in: ctx)
        ctx.restoreGState()
        for p in particles {
            ctx.saveGState()
            ctx.translateBy(x: p.position.x - origin.x, y: p.position.y - origin.y)
            ExtrasArt.draw(p, in: ctx)
            ctx.restoreGState()
        }
    }

    func drawTreat(origin: CGPoint, in ctx: CGContext) {
        guard let treat else { return }
        ctx.saveGState()
        ctx.translateBy(x: treat.position.x - origin.x, y: treat.position.y - origin.y)
        ctx.scaleBy(x: scale, y: scale)
        ExtrasArt.drawTreat(treat, for: species, in: ctx)
        ctx.restoreGState()
    }
}
