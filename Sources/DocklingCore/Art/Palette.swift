import CoreGraphics

/// The colours of one coat, with its gradient made once.
struct Palette {
    let light, base, shade, line, inner, belly: CGColor
    let body: CGGradient

    private init(_ light: UInt32, _ base: UInt32, _ shade: UInt32, line: UInt32, inner: UInt32, belly: UInt32) {
        self.light = .hex(light)
        self.base = .hex(base)
        self.shade = .hex(shade)
        self.line = .hex(line)
        self.inner = .hex(inner)
        self.belly = .hex(belly)
        body = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
            colors: [CGColor.hex(light), .hex(base), .hex(shade)] as CFArray,
            locations: [0, 0.55, 1]
        )!
    }

    static func of(_ coat: Coat) -> Palette { all[coat]! }
    static func of(_ species: Species, _ coat: Coat) -> Palette { species.hasCoats ? of(coat) : claude }

    nonisolated(unsafe) private static let claude = Palette(0xEF9A7B, 0xDE7D5C, 0xD16C49, line: 0x91442A, inner: 0xF0A88C, belly: 0xF3C3AF)

    nonisolated(unsafe) private static let all: [Coat: Palette] = [
        .milk: Palette(0xFFFFFF, 0xFFF8EE, 0xF2DFCB, line: 0xB69984, inner: 0xFFC2C6, belly: 0xFFFFFF),
        .honey: Palette(0xFFEDA6, 0xFFD968, 0xF6B843, line: 0xB67D2A, inner: 0xFFB9A0, belly: 0xFFF6D6),
        .peach: Palette(0xFFD9B5, 0xFFBE8A, 0xF09A60, line: 0xB1683B, inner: 0xFFC9BE, belly: 0xFFF1E2),
        .berry: Palette(0xFFE3EB, 0xFFC4D4, 0xF59DB7, line: 0xB7647F, inner: 0xFF97B2, belly: 0xFFF3F6),
        .smoke: Palette(0xC9D3E2, 0xA5B2C8, 0x8390AB, line: 0x56617B, inner: 0xF5B5C0, belly: 0xEDF1F7),
        .cocoa: Palette(0xC99C78, 0xA97752, 0x855839, line: 0x5C3923, inner: 0xF0AE9C, belly: 0xF3DFC9)
    ]
}

extension CGColor {
    static func hex(_ value: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(
            srgbRed: CGFloat((value >> 16) & 255) / 255,
            green: CGFloat((value >> 8) & 255) / 255,
            blue: CGFloat(value & 255) / 255,
            alpha: alpha
        )
    }
}
