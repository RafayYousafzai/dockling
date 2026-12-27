import CoreGraphics

/// Which animal the pet is. Claude, the little one from Claude Code, is no animal but lives here too.
public enum Species: String, CaseIterable, Sendable {
    case cat, bunny, bear, duck, claude

    var title: String {
        switch self {
        case .cat: "Cat"
        case .bunny: "Bunny"
        case .bear: "Bear"
        case .duck: "Duckling"
        case .claude: "Claude"
        }
    }

    /// Claude is always orange.
    var hasCoats: Bool { self != .claude }
}

/// The pet's fur (or feather) colour.
public enum Coat: String, CaseIterable, Sendable {
    case milk, honey, peach, berry, smoke, cocoa

    var title: String {
        switch self {
        case .milk: "Milk"
        case .honey: "Honey"
        case .peach: "Peach"
        case .berry: "Berry"
        case .smoke: "Smoke"
        case .cocoa: "Cocoa"
        }
    }
}

/// Something small to wear.
public enum Charm: String, CaseIterable, Sendable {
    case none, bow, flower, scarf

    var title: String {
        switch self {
        case .none: "Nothing"
        case .bow: "Bow"
        case .flower: "Flower"
        case .scarf: "Scarf"
        }
    }
}

public enum PetSize: String, CaseIterable, Sendable {
    case small, medium, large

    var scale: CGFloat {
        switch self {
        case .small: 0.66
        case .medium: 0.88
        case .large: 1.2
        }
    }

    var title: String {
        switch self {
        case .small: "S"
        case .medium: "M"
        case .large: "L"
        }
    }
}

enum Eyes: Equatable { case open, happy, asleep, squeezed, wide }
enum Mouth: Equatable { case smile, open, small, chew(CGFloat) }

/// Everything the artist needs to draw one frame. Lengths are in design units: it is about
/// 76 wide and 78 tall without ears, and the pet stands on (0, 0).
struct Pose: Equatable {
    /// Above 0 is tall and thin, below 0 is flat and wide.
    var stretch: CGFloat = 0
    /// Radians, positive leans left.
    var lean: CGFloat = 0
    /// 0 pivots at the feet, 1 at the top of the head (when it is held).
    var hang: CGFloat = 0
    /// -1 faces left, 1 faces right.
    var turn: CGFloat = 0
    /// Width factor while spinning around (1 is front, -1 is the back).
    var spin: CGFloat = 1
    var look = CGVector.zero
    var eyes = Eyes.open
    /// 0 is closed, 1 is open.
    var lid: CGFloat = 1
    var mouth = Mouth.smile
    var blush: CGFloat = 0.75
    var earSwing: CGFloat = 0
    var earLift: CGFloat = 0
    var tail: CGFloat = 0
    /// The head's own tilt (radians) and bob.
    var tilt: CGFloat = 0
    var nod: CGFloat = 0
    var leftFoot = CGPoint.zero
    var rightFoot = CGPoint.zero
    /// How far each paw is raised, 0...1.
    var leftPaw: CGFloat = 0
    var rightPaw: CGFloat = 0
    /// How high the body is off the ground in a small hop.
    var lift: CGFloat = 0
    /// 0 while flying or held, when there is no ground to cast a shadow on.
    var shadow: CGFloat = 1
    /// 0...1, the little keyboard it types on.
    var keyboard: CGFloat = 0
    var leftKey: CGFloat = 0
    var rightKey: CGFloat = 0
    /// 0...1, the keys light up in colours when the typing gets fast. `hue` moves the colours along.
    var glow: CGFloat = 0
    var hue: CGFloat = 0
    /// 0...1, the sunglasses for really fast typing.
    var shades: CGFloat = 0
    /// 0...1, the little mouse it clicks with, its two buttons and how far the wheel has turned.
    var mouse: CGFloat = 0
    var leftClick: CGFloat = 0
    var rightClick: CGFloat = 0
    var wheel: CGFloat = 0
    /// 0...1, the nightcap.
    var nightcap: CGFloat = 0
}
