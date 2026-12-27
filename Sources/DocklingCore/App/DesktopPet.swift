import AppKit
import Combine
import QuartzCore

/// A clear window that floats above the Dock and never takes the keyboard.
private final class OverlayPanel: NSPanel {
    init(size: CGSize, view: NSView) {
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        // On every desktop, but not over full-screen apps.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = true
        animationBehavior = .none
        // Plain 8-bit colour: the default on newer Macs is deeper and costs far more to draw.
        depthLimit = .twentyfourBitRGB
        view.wantsLayer = true
        view.layer?.contentsFormat = .RGBA8Uint
        contentView = view
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    /// The pet may hang over any edge of the screen.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Paints whatever it is given and passes the mouse on.
final class SpriteView: NSView {
    var paint: ((CGContext) -> Void)?
    var onDown: (() -> Void)?
    var onDrag: (() -> Void)?
    var onUp: (() -> Void)?
    var onMenu: ((NSEvent) -> Void)?

    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        paint?(ctx)
    }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { onMenu?(event) } else { onDown?() }
    }
    override func mouseDragged(with event: NSEvent) { onDrag?() }
    override func mouseUp(with event: NSEvent) { onUp?() }
    override func rightMouseDown(with event: NSEvent) { onMenu?(event) }
}

/// How often keys and mouse buttons were pressed since the Mac started. Counts only: which keys, and
/// what was clicked, is never known to the app. macOS asks for no permission for this.
private struct InputCounts {
    var keys: UInt32 = 0, clicks: UInt32 = 0, rightClicks: UInt32 = 0, scrolls: UInt32 = 0

    static func now() -> InputCounts {
        func count(_ type: CGEventType) -> UInt32 { CGEventSource.counterForEventType(.combinedSessionState, eventType: type) }
        return InputCounts(keys: count(.keyDown), clicks: count(.leftMouseDown), rightClicks: count(.rightMouseDown), scrolls: count(.scrollWheel))
    }
}

/// Puts the pet on the desktop: moves its little window, feeds it what is happening on the Mac and
/// slows down or stops when nothing needs to move.
@MainActor
public final class DesktopPet: NSObject {
    let settings: PetSettings
    let profile: PetProfile
    private(set) var pet: Pet
    var onMenu: ((NSEvent, NSView) -> Void)?
    /// The other pets on the desktop right now.
    var friends: () -> [Friend] = { [] }
    /// Its place in the row when they all drop in together.
    var slot = 0 { didSet { pet.rank = slot } }

    private let view = SpriteView()
    private let treatView = SpriteView()
    private var panel: OverlayPanel!
    private var treatPanel: OverlayPanel!
    private var link: CADisplayLink?
    private var world = World()
    private var lastWorldLook: CFTimeInterval = 0
    private var lastTick: CFTimeInterval = 0
    private var counted = InputCounts()
    private var fps: Float = 0
    private var bubble: (text: String, until: CFTimeInterval)?
    private var bubblePop: CGFloat = 0
    private var mouseDownAt: CGPoint?
    private var asleepOrLocked = Set<String>()
    private var subscriptions = Set<AnyCancellable>()

    init(settings: PetSettings, profile: PetProfile) {
        self.settings = settings
        self.profile = profile
        pet = Pet(at: .zero)
        super.init()
        panel = OverlayPanel(size: CGSize(width: 100, height: 100), view: view)
        treatPanel = OverlayPanel(size: CGSize(width: 100, height: 100), view: treatView)
        view.paint = { [unowned self] in paintPet($0) }
        treatView.paint = { [unowned self] in pet.drawTreat(origin: treatPanel.frame.origin, in: $0) }
        view.onDown = { [unowned self] in mouseDownAt = NSEvent.mouseLocation }
        view.onDrag = { [unowned self] in mouseDragged() }
        view.onUp = { [unowned self] in mouseUp() }
        view.onMenu = { [unowned self] in onMenu?($0, view) }

        profile.$species.combineLatest(settings.$size).sink { [unowned self] in resize(species: $0, size: $1) }.store(in: &subscriptions)
        settings.$isHidden.dropFirst().removeDuplicates().sink { [unowned self] hidden in
            if hidden { hide() } else { comeHere() }
        }.store(in: &subscriptions)
        watchSystem()
    }

    // MARK: - Actions

    /// For a pet that was removed.
    func leave() {
        subscriptions.removeAll()
        link?.invalidate()
        link = nil
        panel.orderOut(nil)
        treatPanel.orderOut(nil)
    }

    /// Seen by the others only while it is on the desktop.
    var asFriend: Friend? { link == nil ? nil : pet.asFriend }

    func introduce() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            guard let self else { return }
            pet.greet()
            say("Hi, I'm \(profile.displayName)!", for: 4)
        }
    }

    public func start() {
        counted = .now()
        refreshWorld()
        comeHere(at: NSScreen.main?.visibleFrame)
        if !settings.saidHello {
            settings.saidHello = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
                guard let self else { return }
                pet.greet()
                say("Hi, I'm \(profile.displayName)!\nPet me, pick me up,\nor right-click me.", for: 9)
            }
        }
    }

    /// Drops in from above, on the screen where the pointer is.
    public func comeHere() {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
        comeHere(at: screen?.visibleFrame, near: pointer.x)
    }

    private func comeHere(at area: CGRect?, near x: CGFloat? = nil) {
        guard let area else { return }
        refreshWorld()
        let margin = 80 * pet.scale
        let beside = CGFloat(slot) * 100 * pet.scale
        let x = min(max((x ?? area.midX + area.width * 0.18) - beside, area.minX + margin), area.maxX - margin)
        pet.drop(from: CGPoint(x: x, y: min(area.maxY, area.minY + 620)))
        if settings.isHidden { settings.isHidden = false }
        // Move the window right away: while it is off the screens nothing runs that would move it.
        place()
        panel.orderFrontRegardless()
        updateRunning()
    }

    /// Whether any part of the body is on a screen.
    private var isOnAScreen: Bool {
        let s = pet.scale, p = pet.position
        let body = CGRect(x: p.x - 30 * s, y: p.y, width: 60 * s, height: 78 * s)
        return NSScreen.screens.contains { $0.frame.intersects(body) }
    }

    /// macOS calls a window off the screens "not visible", which pauses the pet, and a paused pet cannot
    /// come back by itself (its monitor was unplugged, for example). So it is dropped in again.
    private func rescueIfLost() {
        guard panel.isVisible, !settings.isHidden, !isOnAScreen else { return }
        comeHere(at: NSScreen.main?.visibleFrame)
    }

    public func giveTreat() {
        if settings.isHidden { settings.isHidden = false }
        refreshWorld()
        pet.giveTreat(in: world)
        setRate(60)
    }

    func say(_ text: String, for seconds: CFTimeInterval) {
        bubble = (text, CACurrentMediaTime() + seconds)
        setRate(60)
    }

    private func hide() {
        panel.orderOut(nil)
        treatPanel.orderOut(nil)
        updateRunning()
    }

    // MARK: - Mouse

    private func mouseDragged() {
        let now = NSEvent.mouseLocation
        if !pet.isHeld, let start = mouseDownAt, hypot(now.x - start.x, now.y - start.y) > 3 {
            bubble = nil
            pet.grab(at: now)
            setRate(60)
        }
    }

    private func mouseUp() {
        if pet.isHeld { pet.release() } else if mouseDownAt != nil { pet.poke() }
        mouseDownAt = nil
        setRate(60)
    }

    // MARK: - Every frame

    private static let foot: CGFloat = 26

    private func resize(species: Species, size: PetSize) {
        pet.species = species
        pet.scale = size.scale
        let width = max(250, 200 * size.scale)
        panel.setContentSize(CGSize(width: width, height: (78 + 85) * size.scale + 95 + Self.foot))
        treatPanel.setContentSize(CGSize(width: 70 * size.scale, height: 70 * size.scale + 30))
        view.needsDisplay = true
    }

    private func watchSystem() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        let pairs: [(NotificationCenter, String, String, Bool)] = [
            (workspace, NSWorkspace.screensDidSleepNotification.rawValue, "display", true),
            (workspace, NSWorkspace.screensDidWakeNotification.rawValue, "display", false),
            (workspace, NSWorkspace.sessionDidResignActiveNotification.rawValue, "session", true),
            (workspace, NSWorkspace.sessionDidBecomeActiveNotification.rawValue, "session", false),
            (distributed, "com.apple.screenIsLocked", "lock", true),
            (distributed, "com.apple.screenIsUnlocked", "lock", false)
        ]
        for (center, name, key, off) in pairs {
            center.publisher(for: Notification.Name(name)).receive(on: DispatchQueue.main).sink { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if off { self.asleepOrLocked.insert(key) } else { self.asleepOrLocked.remove(key) }
                    self.updateRunning()
                }
            }.store(in: &subscriptions)
        }
        NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification).sink { [weak self] note in
            MainActor.assumeIsolated {
                guard let self, note.object as? NSWindow === self.panel else { return }
                self.updateRunning()
                self.rescueIfLost()
            }
        }.store(in: &subscriptions)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification).sink { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshWorld()
                self?.rescueIfLost()
            }
        }.store(in: &subscriptions)
    }

    /// Runs only while the pet can be seen: not when hidden, locked, asleep or behind a full-screen app.
    private func updateRunning() {
        let shouldRun = !settings.isHidden && asleepOrLocked.isEmpty && panel.isVisible && panel.occlusionState.contains(.visible)
        if shouldRun, link == nil {
            let new = view.displayLink(target: self, selector: #selector(tick(_:)))
            new.add(to: .main, forMode: .common)
            link = new
            fps = 0
            lastTick = 0
            counted = .now()
            setRate(60)
        } else if !shouldRun, let link {
            link.invalidate()
            self.link = nil
        }
    }

    private func setRate(_ rate: Float) {
        guard rate != fps, let link else { return }
        fps = rate
        link.preferredFrameRateRange = CAFrameRateRange(minimum: min(rate, 10), maximum: rate, preferred: rate)
    }

    private func refreshWorld() {
        world = WorldWatcher.look(headroom: 125 * pet.scale)
        lastWorldLook = CACurrentMediaTime()
    }

    private static func idleTime() -> TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        let dt = lastTick == 0 ? 1.0 / 60 : now - lastTick
        lastTick = now

        // While someone drags a window around under the pet, look at every frame.
        let riding = pet.ground?.isWindow == true && NSEvent.pressedMouseButtons != 0
        if riding || now - lastWorldLook > (pet.ground?.isWindow == true ? 0.25 : 1) { refreshWorld() }

        let cursor = NSEvent.mouseLocation
        let counts = InputCounts.now()
        var senses = Senses(cursor: cursor, idle: Self.idleTime(), world: world)
        senses.newKeys = Int(min(counts.keys &- counted.keys, 20))
        senses.newClicks = Int(min(counts.clicks &- counted.clicks, 20))
        senses.newRightClicks = Int(min(counts.rightClicks &- counted.rightClicks, 20))
        senses.newScrolls = Int(min(counts.scrolls &- counted.scrolls, 20))
        counted = counts
        senses.roams = settings.roams && bubble == nil && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        senses.climbs = settings.climbs
        senses.friends = friends()
        pet.step(dt, senses)

        if let current = bubble, now > current.until { bubble = nil }
        let pop: CGFloat = bubble == nil ? 0 : 1
        bubblePop += (pop - bubblePop) * min(1, dt * 14)

        // Clicks go through the clear parts of the window to whatever is behind.
        let touched = pet.isHeld || mouseDownAt != nil || pet.isTouched(by: cursor)
        if panel.ignoresMouseEvents == touched { panel.ignoresMouseEvents = !touched }

        place()
        // Only the part that has something in it is drawn again.
        let dirty = paintedArea()
        view.setNeedsDisplay(dirty.union(lastDirty))
        lastDirty = dirty

        let near = hypot(cursor.x - pet.position.x, cursor.y - pet.position.y) < 90 * pet.scale
        if pet.isFast || (bubblePop > 0.01 && bubblePop < 0.99) {
            setRate(60)
        } else if near || !pet.isCalm {
            setRate(30)
        } else {
            setRate(pet.isAsleep ? 12 : 20)
        }
    }

    private func place() {
        let p = pet.position
        panel.setFrameOrigin(CGPoint(x: (p.x - panel.frame.width / 2).rounded(), y: (p.y - Self.foot).rounded()))
        if let treat = pet.treat {
            treatPanel.setFrameOrigin(CGPoint(x: (treat.position.x - treatPanel.frame.width / 2).rounded(), y: (treat.position.y - 20).rounded()))
            if !treatPanel.isVisible { treatPanel.orderFrontRegardless() }
            treatView.needsDisplay = true
        } else if treatPanel.isVisible {
            treatPanel.orderOut(nil)
        }
    }

    private var lastText = ""
    private var lastDirty = CGRect.zero

    private func paintedArea() -> CGRect {
        let s = pet.scale, foot = CGPoint(x: view.bounds.midX, y: Self.foot)
        var area = CGRect(x: foot.x - 66 * s, y: foot.y - 14 * s, width: 132 * s, height: 140 * s)
        if pet.isHeld || pet.activity == .air || bubblePop > 0.01 { return view.bounds }
        for p in pet.particles {
            let r = p.size * 2 + 6
            area = area.union(CGRect(x: foot.x + p.position.x - pet.position.x - r, y: foot.y + p.position.y - pet.position.y - r, width: r * 2, height: r * 2))
        }
        return area.intersection(view.bounds).integral
    }

    private func paintPet(_ ctx: CGContext) {
        let origin = panel.frame.origin
        pet.draw(coat: profile.coat, charm: profile.charm, origin: origin, in: ctx)
        if let bubble { lastText = bubble.text }
        guard bubblePop > 0.01 else { return }
        ctx.saveGState()
        ctx.translateBy(x: pet.position.x - origin.x, y: pet.position.y - origin.y + (pet.species == .bunny ? 112 : (pet.species == .claude ? 72 : 97)) * pet.scale)
        ExtrasArt.drawBubble(lastText, pop: bubblePop, in: ctx)
        ctx.restoreGState()
    }
}
