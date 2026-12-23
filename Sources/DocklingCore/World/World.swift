import CoreGraphics

/// Something the pet can stand on: a flat line from `minX` to `maxX` at height `y`.
/// All coordinates are AppKit screen coordinates (y points up).
struct Surface: Equatable, Sendable {
    enum ID: Hashable, Sendable {
        case dock(screen: Int)
        case floor(screen: Int)
        case window(Int)
    }

    var id: ID
    var minX: CGFloat
    var maxX: CGFloat
    var y: CGFloat
    /// The left edge of the thing itself, so the pet can ride along when a window moves.
    var anchor: CGFloat

    init(_ id: ID, minX: CGFloat, maxX: CGFloat, y: CGFloat, anchor: CGFloat? = nil) {
        self.id = id
        self.minX = minX
        self.maxX = maxX
        self.y = y
        self.anchor = anchor ?? minX
    }

    var width: CGFloat { maxX - minX }
    var isWindow: Bool { if case .window = id { true } else { false } }

    func contains(_ x: CGFloat, slack: CGFloat = 0) -> Bool { x >= minX - slack && x <= maxX + slack }
}

struct ScreenInfo: Equatable, Sendable {
    var frame: CGRect
    /// The part not covered by the menu bar and the Dock.
    var visible: CGRect
}

struct WindowInfo: Equatable, Sendable {
    var number: Int
    var frame: CGRect
    /// False for windows that only hide what is behind them (tiny ones, Stage Manager's strip).
    var walkable: Bool
}

struct World: Equatable, Sendable {
    var screens: [ScreenInfo] = []
    var surfaces: [Surface] = []

    func screen(at point: CGPoint) -> ScreenInfo? {
        screens.first { $0.frame.contains(point) } ?? screens.min { distance($0.frame, point) < distance($1.frame, point) }
    }

    private func distance(_ r: CGRect, _ p: CGPoint) -> CGFloat {
        hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY))
    }

    /// Works out where the pet can stand. `windows` are ordered front to back.
    static func build(screens: [ScreenInfo], dock: CGRect?, windows: [WindowInfo], headroom: CGFloat) -> World {
        var surfaces: [Surface] = []
        for (index, screen) in screens.enumerated() {
            let f = screen.frame
            let raised = screen.visible.minY - f.minY
            guard raised > 8 else {
                surfaces.append(Surface(.floor(screen: index), minX: f.minX, maxX: f.maxX, y: f.minY))
                continue
            }
            // The Dock is at the bottom. Without its exact size, treat the whole width as its top.
            guard let dock, dock.midY < screen.visible.minY, dock.midX > f.minX, dock.midX < f.maxX, dock.width > 100 else {
                surfaces.append(Surface(.dock(screen: index), minX: f.minX, maxX: f.maxX, y: screen.visible.minY))
                continue
            }
            surfaces.append(Surface(.dock(screen: index), minX: max(f.minX, dock.minX + 14), maxX: min(f.maxX, dock.maxX - 14), y: screen.visible.minY))
            if dock.minX - f.minX > 140 || f.maxX - dock.maxX > 140 {
                // Beside a short Dock the pet can also use the bottom of the screen.
                for (a, b) in [(f.minX, dock.minX - 30), (dock.maxX + 30, f.maxX)] where b - a > 110 {
                    surfaces.append(Surface(.floor(screen: index), minX: a, maxX: b, y: f.minY))
                }
            }
        }

        for (index, window) in windows.enumerated() where window.walkable {
            let top = window.frame.maxY
            guard let screen = screens.first(where: { $0.frame.contains(CGPoint(x: window.frame.midX, y: top - 2)) }),
                  top <= screen.visible.maxY - headroom, top >= screen.visible.minY + 60 else { continue }
            var free = [(max(window.frame.minX, screen.frame.minX) + 14, min(window.frame.maxX, screen.frame.maxX) - 14)]
            // Only the part of the edge that no window in front covers.
            for front in windows[..<index] where front.frame.minY < top + 24 && front.frame.maxY > top - 4 {
                free = free.flatMap { a, b in
                    [(a, min(b, front.frame.minX - 14)), (max(a, front.frame.maxX + 14), b)]
                }.filter { $0.1 - $0.0 > 1 }
            }
            for (a, b) in free where b - a >= 90 {
                surfaces.append(Surface(.window(window.number), minX: a, maxX: b, y: top, anchor: window.frame.minX))
            }
        }
        return World(screens: screens, surfaces: surfaces)
    }
}
