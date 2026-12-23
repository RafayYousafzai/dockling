import SwiftUI

/// The whole settings card: the pet, its look and a few switches.
struct SettingsView: View {
    @ObservedObject var settings: PetSettings
    var onTreat: () -> Void
    var onCall: () -> Void
    var onClose: () -> Void
    var onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            preview
            animals
            coats
            charms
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
            Button(action: onClose) { Image(systemName: "xmark") }
                .buttonStyle(GlassIconButtonStyle())
                .help("Close")
                .accessibilityLabel("Close")
        }
    }

    private var preview: some View {
        VStack(spacing: 0) {
            PetPreview(settings: settings)
                .frame(height: 142)
                .accessibilityLabel("\(settings.displayName), a \(settings.coat.title.lowercased()) \(settings.species.title.lowercased())")
            TextField("Mochi", text: $settings.name)
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
                .accessibilityLabel("Name")
                .onChange(of: settings.name) { _, new in
                    if new.count > 20 { settings.name = String(new.prefix(20)) }
                }
                .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity)
        .frostedGlassCard()
    }

    private var animals: some View {
        HStack(spacing: 8) {
            ForEach(Species.allCases, id: \.self) { species in
                let chosen = settings.species == species
                Button { settings.species = species } label: {
                    PetFace(species: species, coat: settings.coat)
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
            ForEach(Coat.allCases, id: \.self) { coat in
                let chosen = settings.coat == coat
                Button { settings.coat = coat } label: {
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
                let chosen = settings.charm == charm
                Button { settings.charm = charm } label: {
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

    private var buttons: some View {
        HStack(spacing: 8) {
            Button("Give a Treat", action: onTreat).buttonStyle(GlassPillButtonStyle(prominent: true))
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
            Text("Pet it, throw it, or type along")
                .font(DK.caption())
                .foregroundStyle(.secondary)
            Spacer()
            Button("Quit", action: onQuit)
                .buttonStyle(.plain)
                .font(DK.caption())
                .foregroundStyle(Color.primary.opacity(0.7))
        }
        .frame(height: 14)
    }
}
