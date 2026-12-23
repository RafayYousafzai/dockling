import AppKit
import SwiftUI

/// A small stage with a live pet, so every choice shows at once. It can be stroked and poked too.
struct PetPreview: NSViewRepresentable {
    @ObservedObject var profile: PetProfile

    func makeNSView(context: Context) -> StageView { StageView() }
    func updateNSView(_ view: StageView, context: Context) {
        view.show(profile.species, profile.coat, profile.charm)
    }
}

final class StageView: NSView {
    private var pet = Pet(at: .zero)
    private var coat = Coat.peach
    private var charm = Charm.none
    private var species: Species?
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var world = World()

    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func show(_ species: Species, _ coat: Coat, _ charm: Charm) {
        let changed = self.species != nil && (self.species != species || self.coat != coat || self.charm != charm)
        self.species = species
        self.coat = coat
        self.charm = charm
        pet.species = species
        if changed { pet.poke() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        layer?.contentsFormat = .RGBA8Uint
        let new = displayLink(target: self, selector: #selector(tick(_:)))
        new.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        new.add(to: .main, forMode: .common)
        link = new
    }

    override func layout() {
        super.layout()
        let room = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height + 300)
        world = World(
            screens: [ScreenInfo(frame: room, visible: room)],
            surfaces: [Surface(.floor(screen: 0), minX: 30, maxX: bounds.width - 30, y: 24)]
        )
        if pet.ground == nil { pet.drop(from: CGPoint(x: bounds.midX, y: 24)) }
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard let window, window.isVisible, window.occlusionState.contains(.visible) else { last = 0; return }
        let now = CACurrentMediaTime()
        let dt = last == 0 ? 1.0 / 60 : now - last
        last = now
        var senses = Senses(cursor: convert(window.mouseLocationOutsideOfEventStream, from: nil), world: world)
        senses.roams = false
        pet.step(dt, senses)
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        if pet.isTouched(by: convert(event.locationInWindow, from: nil)) { pet.poke() }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        pet.draw(coat: coat, charm: charm, origin: .zero, in: ctx)
    }
}

/// A still picture of one animal, for the picker.
struct PetFace: View {
    let species: Species
    let coat: Coat
    var charm = Charm.none

    var body: some View {
        Canvas { context, size in
            context.withCGContext { ctx in
                ctx.translateBy(x: size.width / 2, y: size.height * 0.92)
                let s = size.height / 143
                ctx.scaleBy(x: s, y: -s)
                PetArt.draw(Pose(), species: species, coat: coat, charm: charm, in: ctx)
            }
        }
        .accessibilityHidden(true)
    }
}
