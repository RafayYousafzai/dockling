import CoreGraphics
import Foundation

/// A little weight on a spring: this is what makes the pet jiggle.
struct Spring {
    var value: CGFloat = 0
    var velocity: CGFloat = 0
    var target: CGFloat = 0
    let stiffness: CGFloat
    let damping: CGFloat

    init(_ value: CGFloat = 0, stiffness: CGFloat, damping: CGFloat) {
        self.value = value
        target = value
        self.stiffness = stiffness
        self.damping = damping
    }

    mutating func step(_ dt: CGFloat) {
        velocity += ((target - value) * stiffness - velocity * damping) * dt
        value += velocity * dt
    }
}

/// Small, fast random numbers that can be repeated in tests.
struct Dice: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func between(_ a: CGFloat, _ b: CGFloat) -> CGFloat { CGFloat.random(in: min(a, b)...max(a, b), using: &self) }
    mutating func chance(_ p: CGFloat) -> Bool { between(0, 1) < p }
}
