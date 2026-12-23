import AppKit
@testable import DocklingCore

/// Draws many poses into one picture, to look at the pet without running the app.
enum Sheet {
    static func image(columns: Int, cell: CGSize, count: Int, scale: CGFloat = 2, draw: (Int, CGContext) -> Void) -> CGImage {
        let rows = (count + columns - 1) / columns
        let size = CGSize(width: cell.width * CGFloat(columns), height: cell.height * CGFloat(rows))
        let ctx = CGContext(
            data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.scaleBy(x: scale, y: scale)
        ctx.setFillColor(CGColor.hex(0xDCE6EE))
        ctx.fill(CGRect(origin: .zero, size: size))
        for i in 0..<count {
            ctx.saveGState()
            ctx.translateBy(x: (CGFloat(i % columns) + 0.5) * cell.width, y: size.height - CGFloat(i / columns + 1) * cell.height + 16)
            draw(i, ctx)
            ctx.restoreGState()
        }
        return ctx.makeImage()!
    }

    /// Saves the picture when DOCKLING_SHEETS names a folder.
    static func save(_ image: CGImage, _ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["DOCKLING_SHEETS"] else { return }
        let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
        try png.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }
}
