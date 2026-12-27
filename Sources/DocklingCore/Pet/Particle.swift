import CoreGraphics

/// Hearts, dust, z's and crumbs. Positions are screen coordinates.
struct Particle: Equatable {
    enum Kind: Equatable { case heart, dust, zzz, sparkle, crumb, note, surprise, spark, code }
    var kind: Kind
    var position: CGPoint
    var velocity: CGVector
    var gravity: CGFloat = 0
    var age: CGFloat = 0
    var life: CGFloat
    var size: CGFloat
    var wobble: CGFloat = 0

    mutating func step(_ dt: CGFloat) {
        age += dt
        velocity.dy -= gravity * dt
        position.x += velocity.dx * dt
        position.y += velocity.dy * dt
    }
}

/// A snack that drops from above.
struct Treat: Equatable {
    var position: CGPoint
    var velocity: CGFloat = 0
    var surface: Surface.ID?
    /// 1 is whole, 0 is eaten.
    var left: CGFloat = 1
    var spin: CGFloat = 0
    var age: CGFloat = 0
}
