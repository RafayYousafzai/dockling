import Combine
import Foundation
import ServiceManagement

/// Everything the person chose. Saved as soon as it changes.
@MainActor
public final class PetSettings: ObservableObject {
    @Published var name: String { didSet { defaults.set(name, forKey: "name") } }
    @Published var species: Species { didSet { defaults.set(species.rawValue, forKey: "species") } }
    @Published var coat: Coat { didSet { defaults.set(coat.rawValue, forKey: "coat") } }
    @Published var charm: Charm { didSet { defaults.set(charm.rawValue, forKey: "charm") } }
    @Published var size: PetSize { didSet { defaults.set(size.rawValue, forKey: "size") } }
    @Published var roams: Bool { didSet { defaults.set(roams, forKey: "roams") } }
    @Published var climbs: Bool { didSet { defaults.set(climbs, forKey: "climbs") } }
    @Published var isHidden = false
    @Published var launchAtLogin: Bool {
        didSet {
            guard launchAtLogin != (SMAppService.mainApp.status == .enabled) else { return }
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("Dockling: could not change open at login: \(error.localizedDescription)")
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled // what macOS actually accepted
        }
    }

    var saidHello: Bool {
        get { defaults.bool(forKey: "saidHello") }
        set { defaults.set(newValue, forKey: "saidHello") }
    }

    /// The name to show, also while the field is empty.
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Mochi" : trimmed
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        name = defaults.string(forKey: "name") ?? "Mochi"
        species = defaults.string(forKey: "species").flatMap(Species.init) ?? .cat
        coat = defaults.string(forKey: "coat").flatMap(Coat.init) ?? .peach
        size = defaults.string(forKey: "size").flatMap(PetSize.init) ?? .medium
        roams = defaults.object(forKey: "roams") as? Bool ?? true
        climbs = defaults.object(forKey: "climbs") as? Bool ?? true
        charm = defaults.string(forKey: "charm").flatMap(Charm.init) ?? .bow
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
