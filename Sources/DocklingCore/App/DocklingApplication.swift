import AppKit
import Combine

/// Ties together the pets, the menu bar icon and the settings card.
@MainActor
public final class DocklingApplication: NSObject, NSMenuDelegate {
    private let settings = PetSettings()
    private var desktop: [DesktopPet] = []
    private var petsChanged: AnyCancellable?
    private let menuBarIcon = MenuBarIcon(note: "A right-click on the pet works too.")
    private var statusItem: NSStatusItem { menuBarIcon.statusItem }
    private var glass: GlassWindow<SettingsView>?

    public override init() {
        super.init()
        NSApp.mainMenu = makeMainMenu()
    }

    public func start() {
        let button = statusItem.button
        button?.image = Self.menuBarIcon()
        button?.toolTip = "Dockling"
        button?.target = self
        button?.action = #selector(statusClicked)
        button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        settings.renewLoginItem()
        update(settings.pets)
        if menuBarIcon.shouldOpenAtLaunch { showSettings() }
        petsChanged = settings.$pets.dropFirst().sink { [unowned self] in update($0) }
    }

    /// Makes the pets on the desktop match the list in the settings.
    private func update(_ profiles: [PetProfile]) {
        let isLaunch = desktop.isEmpty
        for gone in desktop where !profiles.contains(where: { $0.id == gone.profile.id }) { gone.leave() }
        desktop = profiles.enumerated().map { index, profile in
            if let present = desktop.first(where: { $0.profile.id == profile.id }) { present.slot = index; return present }
            let new = DesktopPet(settings: settings, profile: profile)
            new.slot = index
            new.onMenu = { [unowned self, unowned new] event, view in
                NSMenu.popUpContextMenu(makeMenu(for: new), with: event, for: view)
            }
            new.friends = { [unowned self, unowned new] in desktop.filter { $0 !== new }.compactMap(\.asFriend) }
            return new
        }
        if isLaunch {
            for pet in desktop { pet.start() }
        } else if let new = desktop.last, new.asFriend == nil, !settings.isHidden {
            new.comeHere()
            new.introduce()
        }
    }

    // MARK: - Menu

    @objc private func statusClicked() {
        statusItem.menu = makeMenu()
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private var menuPet: DesktopPet?

    /// The menu of one pet, or of all of them in the menu bar.
    private func makeMenu(for pet: DesktopPet? = nil) -> NSMenu {
        menuPet = pet
        let menu = NSMenu()
        func add(_ title: String, _ symbol: String, _ action: Selector) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        }
        let one = pet ?? (desktop.count == 1 ? desktop[0] : nil)
        let everyone = desktop.count == 1 ? desktop[0].profile.displayName : "Pets"
        add(one.map { "Give \($0.profile.displayName) a Treat" } ?? "Give Everyone a Treat", "heart", #selector(giveTreat))
        add("Come Here", "arrow.down.to.line", #selector(comeHere))
        add(settings.isHidden ? "Show \(everyone)" : "Hide \(everyone)", settings.isHidden ? "eye" : "eye.slash", #selector(toggleHidden))
        menu.addItem(.separator())
        add("Settings…", "gearshape", #selector(showSettings))
        menu.addItem(.separator())
        if pet == nil { menu.addItem(menuBarIcon.makeHideItem()) }
        let quit = menu.addItem(withTitle: "Quit Dockling", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        quit.target = NSApp
        return menu
    }

    @objc private func giveTreat() { for pet in menuPet.map({ [$0] }) ?? desktop { pet.giveTreat() } }
    @objc private func comeHere() { for pet in menuPet.map({ [$0] }) ?? desktop { pet.comeHere() } }
    @objc private func toggleHidden() { settings.isHidden.toggle() }

    /// A cat's head, drawn as a template so it follows the menu bar's colour.
    static func menuBarIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let head = CGMutablePath()
            head.addEllipse(in: CGRect(x: 1.8, y: 2, width: 14.4, height: 11.8))
            let shape = head
                .union(PetArt.roundedTriangle(CGPoint(x: 2.4, y: 8), CGPoint(x: 3.2, y: 17.4), CGPoint(x: 9, y: 12), radius: 1.3))
                .union(PetArt.roundedTriangle(CGPoint(x: 9, y: 12), CGPoint(x: 14.8, y: 17.4), CGPoint(x: 15.6, y: 8), radius: 1.3))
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
        if let menuPet { settings.selected = menuPet.profile }
        menuPet = nil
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
            menuBarIcon: menuBarIcon,
            onTreat: { [weak self] in self?.desktop.forEach { $0.giveTreat() } },
            onCall: { [weak self] in self?.desktop.forEach { $0.comeHere() } },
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
