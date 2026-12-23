import AppKit

/// Looks at the screens, the Dock and the windows. Needs no permission: macOS tells every app where
/// windows are, but not what is in them.
@MainActor
enum WorldWatcher {
    private static var last: (world: World, headroom: CGFloat, at: CFTimeInterval)?

    static func look(headroom: CGFloat) -> World {
        // Several pets look at the same moment: one look is enough.
        let now = CACurrentMediaTime()
        if let last, last.headroom == headroom, now - last.at < 0.012 { return last.world }
        let world = lookNow(headroom: headroom)
        last = (world, headroom, now)
        return world
    }

    private static func lookNow(headroom: CGFloat) -> World {
        let screens = NSScreen.screens.map { ScreenInfo(frame: $0.frame, visible: $0.visibleFrame) }
        guard let main = NSScreen.screens.first else { return World() }
        // The window list measures from the top of the main screen, AppKit from its bottom.
        let flip = main.frame.maxY
        return World.build(screens: screens, dock: dockFrame().map { flipped($0, flip) }, windows: windows(flip), headroom: headroom)
    }

    private static func flipped(_ r: CGRect, _ top: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height)
    }

    private static func windows(_ flip: CGFloat) -> [WindowInfo] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let own = ProcessInfo.processInfo.processIdentifier
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0.1,
                  (info[kCGWindowOwnerPID as String] as? pid_t) != own,
                  let number = info[kCGWindowNumber as String] as? Int,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { return nil }
            // Stage Manager's side strip shows small copies of windows: nothing to climb on.
            let strip = (info[kCGWindowOwnerName as String] as? String) == "WindowManager"
            return WindowInfo(number: number, frame: flipped(rect, flip), walkable: !strip && rect.width >= 260 && rect.height >= 160)
        }
    }

    private typealias DockRect = @convention(c) (UnsafeMutablePointer<CGRect>, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Void
    private static let dockRect: DockRect? = {
        // Not in the public headers. If a future macOS drops it, the whole screen width is used instead.
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CoreDockGetRect") else { return nil }
        return unsafeBitCast(symbol, to: DockRect.self)
    }()

    private static func dockFrame() -> CGRect? {
        guard let dockRect else { return nil }
        var rect = CGRect.zero
        var a: Int32 = 0, b: Int32 = 0
        dockRect(&rect, &a, &b)
        return rect.width > 0 && rect.height > 0 ? rect : nil
    }
}
