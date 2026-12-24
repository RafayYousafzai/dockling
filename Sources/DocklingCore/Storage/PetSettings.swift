import Combine
import Foundation
import ServiceManagement

/// One pet's name and looks.
@MainActor
final class PetProfile: ObservableObject, Identifiable {
    struct Saved: Codable, Equatable {
        var id = UUID()
        var name: String
        var species: String
        var coat: String
        var charm: String
    }

    let id: UUID
    @Published var name: String { didSet { onChange?() } }
    @Published var species: Species { didSet { onChange?() } }
    @Published var coat: Coat { didSet { onChange?() } }
    @Published var charm: Charm { didSet { onChange?() } }
    var onChange: (() -> Void)?

    init(name: String, species: Species, coat: Coat, charm: Charm) {
        id = UUID()
        self.name = name
        self.species = species
        self.coat = coat
        self.charm = charm
    }

    init(_ saved: Saved) {
        id = saved.id
        name = saved.name
        species = Species(rawValue: saved.species) ?? .cat
        coat = Coat(rawValue: saved.coat) ?? .peach
        charm = Charm(rawValue: saved.charm) ?? .none
    }

    var saved: Saved { Saved(id: id, name: name, species: species.rawValue, coat: coat.rawValue, charm: charm.rawValue) }

    /// The name to show, also while the field is empty.
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? species.title : trimmed
    }
}

/// Everything the person chose. Saved as soon as it changes.
@MainActor
public final class PetSettings: ObservableObject {
    static let mostPets = 3

    @Published private(set) var pets: [PetProfile]
    /// The pet shown in the settings card.
    @Published var selected: PetProfile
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

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: "pets")
            .flatMap { try? JSONDecoder().decode([PetProfile.Saved].self, from: Data($0.utf8)) } ?? []
        var pets = saved.prefix(Self.mostPets).map(PetProfile.init)
        if pets.isEmpty { pets = [PetProfile(name: "Mochi", species: .cat, coat: .peach, charm: .bow)] }
        self.pets = pets
        selected = pets[0]
        size = defaults.string(forKey: "size").flatMap(PetSize.init) ?? .medium
        roams = defaults.object(forKey: "roams") as? Bool ?? true
        climbs = defaults.object(forKey: "climbs") as? Bool ?? true
        launchAtLogin = SMAppService.mainApp.status == .enabled
        for pet in pets { pet.onChange = { [weak self] in self?.save() } }
    }

    /// macOS remembers where the app was when it was set to open at login. After it was moved to
    /// Applications it signs up again, or the Mac would keep looking for the old copy.
    func renewLoginItem(path: String = Bundle.main.bundlePath) {
        guard launchAtLogin, path.hasPrefix("/Applications/"), defaults.string(forKey: "loginPath") != path else { return }
        launchAtLogin = false
        launchAtLogin = true
        if launchAtLogin { defaults.set(path, forKey: "loginPath") }
    }

    /// Adds an animal and a coat that are not there yet, so the new pet is easy to tell apart.
    func addPet() {
        guard pets.count < Self.mostPets else { return }
        let species = Species.allCases.first { kind in !pets.contains { $0.species == kind } } ?? .cat
        let favourites: [Coat] = [.peach, .milk, .smoke, .berry, .honey, .cocoa]
        let coat = favourites.first { colour in !pets.contains { $0.coat == colour } } ?? .milk
        let name = ["Mochi", "Miso", "Coco", "Boba"].first { name in !pets.contains { $0.name == name } } ?? "Coco"
        let charm = [Charm.flower, .scarf, .bow].first { item in !pets.contains { $0.charm == item } } ?? .none
        let new = PetProfile(name: name, species: species, coat: coat, charm: charm)
        new.onChange = { [weak self] in self?.save() }
        pets.append(new)
        selected = new
        save()
    }

    func remove(_ pet: PetProfile) {
        guard pets.count > 1, let index = pets.firstIndex(where: { $0.id == pet.id }) else { return }
        pets.remove(at: index)
        if selected.id == pet.id { selected = pets[max(0, index - 1)] }
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(pets.map(\.saved)) else { return }
        defaults.set(String(decoding: data, as: UTF8.self), forKey: "pets")
    }
}
