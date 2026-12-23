import AppKit

/// Ties together the pet, its menu bar icon and the settings card.
@MainActor
public final class DocklingApplication: NSObject, NSMenuDelegate {
    private let settings = PetSettings()
    private let desktop: DesktopPet
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var glass: GlassWindow<SettingsView>?

    public override init() {
        desktop = DesktopPet(settings: settings)
        super.init()
        desktop.onMenu = { [unowned self] event, view in NSMenu.popUpContextMenu(makeMenu(), with: event, for: view) }
        NSApp.mainMenu = makeMainMenu()
    }

    public func start() {
        let button = statusItem.button
        button?.image = Self.menuBarIcon()
        button?.toolTip = "Dockling"
        button?.target = self
        button?.action = #selector(statusClicked)
        button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        desktop.start()
    }

    // MARK: - Menu

    @objc private func statusClicked() {
        statusItem.menu = makeMenu()
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        func add(_ title: String, _ symbol: String, _ action: Selector) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        }
        let name = settings.displayName
        add("Give \(name) a Treat", "heart", #selector(giveTreat))
        add("Come Here", "arrow.down.to.line", #selector(comeHere))
        add(settings.isHidden ? "Show \(name)" : "Hide \(name)", settings.isHidden ? "eye" : "eye.slash", #selector(toggleHidden))
        menu.addItem(.separator())
        add("Settings…", "gearshape", #selector(showSettings))
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: "Quit Dockling", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        quit.target = NSApp
        return menu
    }

    @objc private func giveTreat() { desktop.giveTreat() }
    @objc private func comeHere() { desktop.comeHere() }
    @objc private func toggleHidden() { settings.isHidden.toggle() }

    /// A cat's head, drawn as a template so it follows the menu bar's colour.
    static func menuBarIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let head = CGMutablePath()
            head.addEllipse(in: CGRect(x: 1.8, y: 2.2, width: 14.4, height: 11.6))
            let shape = head
                .union(PetArt.roundedTriangle(CGPoint(x: 2.4, y: 8), CGPoint(x: 3.2, y: 17), CGPoint(x: 9, y: 12), radius: 1.3))
                .union(PetArt.roundedTriangle(CGPoint(x: 9, y: 12), CGPoint(x: 14.8, y: 17), CGPoint(x: 15.6, y: 8), radius: 1.3))
            let eyes = CGMutablePath()
            eyes.addEllipse(in: CGRect(x: 4.9, y: 6.6, width: 2.3, height: 3))
            eyes.addEllipse(in: CGRect(x: 10.8, y: 6.6, width: 2.3, height: 3))
            ctx.addPath(shape.subtracting(eyes))
            ctx.setFillColor(CGColor(gray: 0, alpha: 1))
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Dockling"
        return image
    }

    // MARK: - Settings

    @objc public func showSettings() {
        let glass = self.glass ?? makeWindow()
        self.glass = glass
        if !glass.panel.isVisible {
            let size = glass.fittingCardSize()
            let screen = NSScreen.main?.visibleFrame ?? .zero
            glass.place(cardFrame: NSRect(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2 + 30, width: size.width, height: size.height))
            glass.show(makeKey: true)
        } else {
            glass.panel.makeKeyAndOrderFront(nil)
        }
        // Without this the name field would start selected.
        glass.panel.makeFirstResponder(nil)
        NSApp.activate()
    }

    @objc private func closeSettings() { glass?.hide() }

    private func makeWindow() -> GlassWindow<SettingsView> {
        let glass = GlassWindow(rootView: SettingsView(
            settings: settings,
            onTreat: { [weak self] in self?.desktop.giveTreat() },
            onCall: { [weak self] in self?.desktop.comeHere() },
            onClose: { [weak self] in self?.closeSettings() },
            onQuit: { NSApp.terminate(nil) }
        ))
        glass.panel.onEscapePressed = { [weak self] in self?.closeSettings() }
        return glass
    }

    /// Never shown (the app has no Dock icon), but it makes ⌘Q, ⌘W, copy and paste work.
    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()
        let appMenu = NSMenu()
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "Quit Dockling", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(withTitle: "Close", action: #selector(closeSettings), keyEquivalent: "w").target = self
        return main
    }
}
