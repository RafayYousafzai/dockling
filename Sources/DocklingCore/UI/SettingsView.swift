import SwiftUI

/// The whole settings card: the pets, their looks and a few switches.
struct SettingsView: View {
    @ObservedObject var settings: PetSettings
    @ObservedObject var menuBarIcon: MenuBarIcon
    var onTreat: () -> Void
    var onCall: () -> Void
    var onClose: () -> Void
    var onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            ProfileEditor(profile: settings.selected, settings: settings)
                .id(settings.selected.id)
            buttons
            toggles
            footer
        }
        .padding(16)
        .frame(width: 300)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var header: some View {
        HStack {
            Text("Dockling").font(DK.title())
            Spacer()
            ForEach(settings.pets) { PetChip(profile: $0, settings: settings) }
            if settings.pets.count < PetSettings.mostPets {
                Button { settings.addPet() } label: { Image(systemName: "plus") }
                    .buttonStyle(GlassIconButtonStyle(size: 28))
                    .help("Add a friend")
                    .accessibilityLabel("Add a friend")
            }
            Spacer().frame(width: 10)
            Button(action: onClose) { Image(systemName: "xmark") }
                .buttonStyle(GlassIconButtonStyle())
                .help("Close")
                .accessibilityLabel("Close")
        }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button(settings.pets.count > 1 ? "Give Treats" : "Give a Treat", action: onTreat).buttonStyle(GlassPillButtonStyle(prominent: true))
            Button("Come Here", action: onCall).buttonStyle(GlassPillButtonStyle())
        }
    }

    private var toggles: some View {
        VStack(spacing: 0) {
            toggleRow("Walk around", isOn: $settings.roams)
            Divider().opacity(0.5)
            toggleRow("Climb on windows", isOn: $settings.climbs)
            Divider().opacity(0.5)
            toggleRow("Open at login", isOn: $settings.launchAtLogin)
            Divider().opacity(0.5)
            toggleRow("Show in menu bar", isOn: Binding(get: { menuBarIcon.isWanted }, set: { menuBarIcon.setWanted($0) }))
        }
        .padding(.horizontal, 12)
        .frostedGlassCard()
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title).font(DK.body())
            Spacer()
            MinimalPillSwitch(isOn: isOn).accessibilityLabel(title).accessibilityValue(isOn.wrappedValue ? "On" : "Off")
        }
        .padding(.vertical, 9)
    }

    private var footer: some View {
        HStack {
            if settings.pets.count > 1 {
                Button("Remove \(settings.selected.displayName)") { settings.remove(settings.selected) }
                    .buttonStyle(.plain)
                    .font(DK.caption())
                    .foregroundStyle(Color.primary.opacity(0.7))
            } else {
                Text("Pet it, throw it, or type along")
                    .font(DK.caption())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Quit", action: onQuit)
                .buttonStyle(.plain)
                .font(DK.caption())
                .foregroundStyle(Color.primary.opacity(0.7))
        }
        .frame(height: 14)
    }
}

/// One pet in the header; a click selects it.
private struct PetChip: View {
    @ObservedObject var profile: PetProfile
    @ObservedObject var settings: PetSettings

    var body: some View {
        let chosen = settings.selected.id == profile.id
        Button { settings.selected = profile } label: {
            PetFace(species: profile.species, coat: profile.coat, charm: profile.charm)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.primary.opacity(chosen ? 0.13 : 0.05)))
                .overlay(Circle().strokeBorder(Color.primary.opacity(chosen ? 0.55 : 0), lineWidth: 1.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(profile.displayName)
        .accessibilityLabel(profile.displayName)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// The looks and the name of one pet.
private struct ProfileEditor: View {
    @ObservedObject var profile: PetProfile
    @ObservedObject var settings: PetSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            preview
            animals
            coats
            charms
        }
    }

    private var preview: some View {
        VStack(spacing: 0) {
            PetPreview(profile: profile)
                .frame(height: 142)
                .accessibilityLabel(profile.species.hasCoats
                    ? "\(profile.displayName), a \(profile.coat.title.lowercased()) \(profile.species.title.lowercased())"
                    : "\(profile.displayName), \(profile.species.title)")
            TextField("Name", text: $profile.name)
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
                .accessibilityLabel("Name")
                .onChange(of: profile.name) { _, new in
                    if new.count > 20 { profile.name = String(new.prefix(20)) }
                }
                .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity)
        .frostedGlassCard()
    }

    private var animals: some View {
        HStack(spacing: 8) {
            ForEach(Species.allCases, id: \.self) { species in
                let chosen = profile.species == species
                Button { profile.species = species } label: {
                    PetFace(species: species, coat: profile.coat)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.primary.opacity(chosen ? 0.13 : 0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.primary.opacity(chosen ? 0.55 : 0), lineWidth: 1.5)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(species.title)
                .accessibilityLabel(species.title)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }

    private var coats: some View {
        HStack(spacing: 0) {
            // One without coats keeps the row, so the card does not jump.
            ForEach(profile.species.hasCoats ? Coat.allCases : [], id: \.self) { coat in
                let chosen = profile.coat == coat
                Button { profile.coat = coat } label: {
                    Circle()
                        .fill(Color(cgColor: Palette.of(coat).base))
                        .overlay(Circle().strokeBorder(Color(cgColor: Palette.of(coat).line).opacity(0.55), lineWidth: 1))
                        .frame(width: 20, height: 20)
                        .padding(3.5)
                        .overlay(Circle().strokeBorder(Color.primary.opacity(chosen ? 0.75 : 0), lineWidth: 1.5))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(coat.title)
                .accessibilityLabel(coat.title)
                .accessibilityAddTraits(chosen ? .isSelected : [])
                if coat != Coat.allCases.last { Spacer(minLength: 0) }
            }
            Spacer(minLength: 14)
            HStack(spacing: 2) {
                ForEach(PetSize.allCases, id: \.self) { size in
                    let chosen = settings.size == size
                    Button { settings.size = size } label: {
                        Text(size.title)
                            .font(DK.caption(11))
                            .foregroundStyle(chosen ? Color(nsColor: .windowBackgroundColor) : Color.primary.opacity(0.7))
                            .frame(width: 24, height: 20)
                            .background(Capsule().fill(Color.primary.opacity(chosen ? 0.88 : 0)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Size \(size.rawValue)")
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
            .padding(2)
            .background(Capsule().fill(Color.primary.opacity(0.08)))
        }
    }

    private var charms: some View {
        HStack(spacing: 2) {
            ForEach(Charm.allCases, id: \.self) { charm in
                let chosen = profile.charm == charm
                Button { profile.charm = charm } label: {
                    Text(charm.title)
                        .font(DK.caption(11))
                        .foregroundStyle(chosen ? Color(nsColor: .windowBackgroundColor) : Color.primary.opacity(0.7))
                        .frame(maxWidth: .infinity)
                        .frame(height: 22)
                        .background(Capsule().fill(Color.primary.opacity(chosen ? 0.88 : 0)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Capsule().fill(Color.primary.opacity(0.08)))
    }
}
