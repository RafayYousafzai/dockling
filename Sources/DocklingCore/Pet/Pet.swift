import CoreGraphics
import Foundation

/// Another pet, as seen by this one.
struct Friend: Equatable {
    var position: CGPoint
    var surface: Surface.ID?
    /// Not busy, so it can be greeted.
    var isFree = true
    var isGreeting = false
    var rank = 0
}

/// What the pet can sense. It knows how many keys and mouse buttons were pressed, never which keys or where.
struct Senses {
    var cursor = CGPoint(x: -10_000, y: -10_000)
    var newKeys = 0
    var newClicks = 0
    var newRightClicks = 0
    var newScrolls = 0
    /// Seconds since the person last touched the keyboard or mouse.
    var idle: TimeInterval = 0
    var world = World()
    var roams = true
    var climbs = true
    var friends: [Friend] = []
}

/// The pet itself: where it is, what it is doing and how it feels. No windows, sounds or clocks here,
/// so every behaviour can be tested.
struct Pet {
    enum Trick: CaseIterable { case wave, stretch, twirl, wash, look, hop, hello }
    enum Activity: Equatable {
        case idle(until: CGFloat)
        case walk(to: CGFloat)
        case crouch(until: CGFloat, launch: CGVector)
        case air
        case held
        case typing
        case clicking
        case sleep(until: CGFloat)
        case wake(until: CGFloat)
        case eat
        case trick(Trick, start: CGFloat, until: CGFloat)
    }

    static let gravity: CGFloat = 2300
    static let sleepAfter: TimeInterval = 150

    var species = Species.cat
    var scale: CGFloat = 1
    /// When two pets are in each other's way, the one with the higher number steps aside.
    var rank = 0

    private(set) var position: CGPoint
    private(set) var velocity = CGVector.zero
    private(set) var activity = Activity.air
    private(set) var ground: Surface?
    private(set) var particles: [Particle] = []
    private(set) var treat: Treat?
    private(set) var pose = Pose()
    /// Being stroked right now.
    private(set) var isPetted = false
    private(set) var time: CGFloat = 0

    private var dice: Dice
    private var facing: CGFloat = 1
    private var gait: CGFloat = 0
    private var stroke: CGFloat = 0
    private var lastStroke: CGFloat = -10
    private var lastCursor: CGPoint?
    private var lastMove = CGVector.zero
    private var lastReversal: CGFloat = -10
    private var typingHeat: CGFloat = 0
    private var lastKey: CGFloat = -10
    private var lastClick: CGFloat = -10
    /// Typing so fast that it wears its sunglasses.
    private var isCool = false
    private var clicks: [CGFloat] = [0, 0]
    private var wheel: CGFloat = 0
    private var wheelSpeed: CGFloat = 0
    private var keysInRow = 0
    private var leftTurn = false
    private var pokes = 0
    private var lastPoke: CGFloat = -10
    private var joyUntil: CGFloat = -1
    private var dizzyUntil: CGFloat = -1
    private var nextBlink: CGFloat = 2
    private var nextHeart: CGFloat = 0
    private var nextZ: CGFloat = 0
    private var nextMunch: CGFloat = 0
    private var grip = CGPoint.zero
    private var dragVelocity = CGVector.zero
    private var bounces = 0
    private var nextHello: CGFloat = 3

    private var stretch = Spring(stiffness: 330, damping: 13)
    private var lean = Spring(stiffness: 190, damping: 13)
    private var turn = Spring(stiffness: 150, damping: 20)
    private var ears = Spring(stiffness: 170, damping: 8)
    private var earLift = Spring(stiffness: 190, damping: 10)
    private var tail = Spring(stiffness: 60, damping: 7)
    private var lookX = Spring(stiffness: 180, damping: 24)
    private var lookY = Spring(stiffness: 180, damping: 24)
    private var hang = Spring(stiffness: 260, damping: 28)
    private var keyboard = Spring(stiffness: 260, damping: 17)
    private var mouse = Spring(stiffness: 260, damping: 17)
    private var shades = Spring(stiffness: 210, damping: 16)
    private var tilt = Spring(stiffness: 120, damping: 11)
    private var nod = Spring(stiffness: 240, damping: 14)
    private var nightcap = Spring(stiffness: 200, damping: 15)
    private var paws = [Spring(stiffness: 220, damping: 18), Spring(stiffness: 220, damping: 18)]
    private var keys: [CGFloat] = [0, 0]

    init(at position: CGPoint, seed: UInt64 = .random(in: .min ... .max)) {
        self.position = position
        dice = Dice(seed: seed)
    }

    var isAsleep: Bool { if case .sleep = activity { true } else { false } }
    var isHeld: Bool { activity == .held }
    /// How the other pets see it.
    var asFriend: Friend {
        var me = Friend(position: position, surface: ground?.id, isFree: false, rank: rank)
        switch activity {
        case .idle: me.isFree = !isPetted && treat == nil
        case .trick(let trick, _, _): me.isGreeting = trick == .hello
        default: break
        }
        return me
    }

    /// Nothing is moving fast, so fewer frames are enough.
    var isCalm: Bool {
        guard particles.isEmpty || isAsleep, treat == nil, !isPetted else { return false }
        switch activity {
        case .idle, .sleep: return abs(stretch.velocity) < 0.25 && abs(turn.velocity) < 0.25
        default: return false
        }
    }

    /// Fast movement needs every frame; a slow walk or a wave looks the same at half the rate.
    var isFast: Bool {
        if isPetted || treat != nil || abs(stretch.velocity) > 1.6 { return true }
        switch activity {
        case .air, .held, .crouch, .eat: return true
        case .trick(let trick, _, _): return trick == .twirl || trick == .hop
        default: return false
        }
    }

    /// Whether a point is on the pet, for the mouse.
    func isTouched(by point: CGPoint) -> Bool {
        // Claude is lower and wider than the animals.
        let (middle, wide, high): (CGFloat, CGFloat, CGFloat) = species == .claude ? (31, 48, 37) : (42, 43, 46)
        let c = CGPoint(x: position.x, y: position.y + middle * scale)
        let dx = (point.x - c.x) / (wide * scale), dy = (point.y - c.y) / (high * scale)
        return dx * dx + dy * dy <= 1
    }

    // MARK: - What people do to it

    mutating func grab(at cursor: CGPoint) {
        // It is always carried by the scruff, wherever it was grabbed.
        grip = CGPoint(x: position.x - cursor.x, y: position.y - cursor.y)
        activity = .held
        ground = nil
        isPetted = false
        dragVelocity = .zero
        lastCursor = cursor
        stretch.velocity += 2.5
    }

    mutating func release() {
        guard isHeld else { return }
        velocity = CGVector(dx: clamp(dragVelocity.dx, 1900), dy: clamp(dragVelocity.dy, 1700))
        bounces = 0
        activity = .air
    }

    mutating func poke() {
        guard !isHeld else { return }
        if isAsleep { wakeUp(); return }
        pokes = time - lastPoke < 1.1 ? pokes + 1 : 1
        lastPoke = time
        stretch.velocity -= 5.5
        ears.velocity += dice.chance(0.5) ? 7 : -7
        if pokes >= 5, onGround {
            // Too many pokes: it spins and gets dizzy.
            pokes = 0
            dizzyUntil = time + 2.4
            begin(.twirl, for: 0.9)
        } else {
            joyUntil = time + 0.7
            if pokes == 1, onGround { begin(.hop, for: 0.45) }
        }
    }

    mutating func giveTreat(in world: World) {
        guard treat == nil else { return }
        let home = ground ?? world.surfaces.first
        let top = world.screen(at: position)?.visible.maxY ?? position.y + 500
        let side: CGFloat = dice.chance(0.5) ? 1 : -1
        var x = position.x + side * dice.between(110, 230)
        if let home {
            if !home.contains(x, slack: -20) { x = position.x - side * dice.between(110, 230) }
            x = min(max(x, home.minX + 14), home.maxX - 14)
        }
        treat = Treat(position: CGPoint(x: x, y: min(position.y + 460, top)))
        if isAsleep { wakeUp() }
        burst(.surprise, count: 1)
    }

    /// Lets it fall in from `point`, for the first hello and for "Come Here".
    mutating func drop(from point: CGPoint) {
        ground = nil
        treat = nil
        velocity = .zero
        bounces = 0
        isPetted = false
        position = point
        activity = .air
    }

    mutating func greet() {
        joyUntil = time + 2
        if onGround { begin(.wave, for: 1.9) }
    }

    // MARK: - One moment

    mutating func step(_ dt: CGFloat, _ senses: Senses) {
        // Small steps keep the springs steady when frames are late.
        let total = min(dt, 0.1)
        let count = max(1, Int((total / 0.0085).rounded(.up)))
        sense(senses, dt: max(total, 0.001))
        for _ in 0..<count {
            let h = total / CGFloat(count)
            time += h
            move(h, senses)
            moveTreat(h, senses.world)
            animate(h, senses)
        }
        for i in particles.indices { particles[i].step(total) }
        particles.removeAll { $0.age >= $0.life }
        lastCursor = senses.cursor
    }

    private var onGround: Bool { ground != nil }

    private mutating func sense(_ s: Senses, dt: CGFloat) {
        let last = lastCursor ?? s.cursor
        let moved = hypot(s.cursor.x - last.x, s.cursor.y - last.y)

        // Stroking: the pointer moves back and forth over the pet without a button.
        if !isHeld, activity != .air, isTouched(by: s.cursor), moved < 260 {
            stroke += moved / scale
            if moved > 0.5 {
                lastStroke = time
                let move = CGVector(dx: s.cursor.x - last.x, dy: s.cursor.y - last.y)
                if move.dx * lastMove.dx + move.dy * lastMove.dy < 0 { lastReversal = time }
                lastMove = move
            }
        }
        stroke *= exp(-dt / 0.55)
        let wasPetted = isPetted
        // Going back and forth is what tells stroking from a pointer that just passes by.
        if stroke > 30, time - lastReversal < 1.2 { isPetted = true }
        if time - lastStroke > 0.9 { isPetted = false }
        if isHeld || activity == .air { isPetted = false }
        if isPetted != wasPetted {
            if isPetted {
                if isAsleep || activity != .eat { activity = .idle(until: time + 1.5) }
            } else {
                joyUntil = time + 0.8
            }
        }

        typingHeat = typingHeat * exp(-dt / 1.4) + CGFloat(s.newKeys)
        isCool = typingHeat > (isCool ? 6 : 8.5)
        if s.newKeys > 0 { copyKeys(s.newKeys) }
        // Clicks on the pet itself are pokes, not something to copy.
        let clicked = s.newClicks + s.newRightClicks
        if clicked + s.newScrolls > 0, !isTouched(by: s.cursor) { copyMouse(s) }

        if case .sleep(let until) = activity {
            let personBack = s.idle < 1.5 && until == .infinity
            if personBack || time > until || typingHeat > 5 { wakeUp() }
        }
    }

    /// Free to join in: standing, awake, not eating and not being stroked.
    private var canCopy: Bool { onGround && canInterrupt && treat == nil && !isPetted }

    private mutating func copyKeys(_ count: Int) {
        lastKey = time
        guard canCopy else { return }
        if activity != .typing {
            keysInRow = 0
            activity = .typing
        }
        for _ in 0..<min(count, 2) {
            leftTurn.toggle()
            keys[leftTurn ? 0 : 1] = 1
            stretch.velocity -= 0.75
            lean.velocity += leftTurn ? 0.3 : -0.3
            nod.velocity -= 22
            keysInRow += 1
            if species == .claude {
                if keysInRow % 6 == 2 { burst(.code, count: 1) }
            } else if keysInRow % 40 == 0 {
                burst(.note, count: 1)
            }
            if typingHeat > 6.5, keysInRow % 2 == 0 { burst(.spark, count: 1) }
        }
    }

    private mutating func copyMouse(_ s: Senses) {
        // While someone types, a click in between does not swap the keyboard for the mouse.
        guard canCopy, activity != .typing || time - lastKey > 0.6 else { return }
        lastClick = time
        activity = .clicking
        if s.newClicks + s.newRightClicks > 0 {
            if s.newClicks > 0 { clicks[0] = 1 }
            if s.newRightClicks > 0 { clicks[1] = 1 }
            stretch.velocity -= 1.5
            nod.velocity -= 26
            ears.velocity += dice.chance(0.5) ? 1.6 : -1.6
        }
        if s.newScrolls > 0 { wheelSpeed = min(wheelSpeed + CGFloat(s.newScrolls) * 1.4, 14) }
    }

    private mutating func move(_ dt: CGFloat, _ s: Senses) {
        switch activity {
        case .held:
            let target = CGPoint(x: s.cursor.x, y: s.cursor.y - 68 * scale * (1 + pose.stretch))
            // The grab point slides to the scruff in a blink instead of jumping there.
            let ease = 1 - exp(-dt / 0.045)
            grip.x += (0 - grip.x) * ease
            grip.y += (target.y - s.cursor.y - grip.y) * ease
            let next = CGPoint(x: s.cursor.x + grip.x, y: s.cursor.y + grip.y)
            let instant = CGVector(dx: (next.x - position.x) / dt, dy: (next.y - position.y) / dt)
            let mix = 1 - exp(-dt / 0.05)
            dragVelocity.dx += (instant.dx - dragVelocity.dx) * mix
            dragVelocity.dy += (instant.dy - dragVelocity.dy) * mix
            velocity = dragVelocity
            position = next

        case .air:
            fly(dt, s.world)

        default:
            guard rideGround(s.world) else { return }
            act(dt, s)
        }
    }

    /// Keeps the pet on what it stands on, also while a window is dragged around. False when it is gone.
    private mutating func rideGround(_ world: World) -> Bool {
        guard let old = ground else { fall(); return false }
        let candidates = world.surfaces.filter { $0.id == old.id }
        guard !candidates.isEmpty else { fall(startled: true); return false }
        let shift = candidates[0].anchor - old.anchor
        let x = position.x + shift
        guard let now = candidates.first(where: { $0.contains(x, slack: 6) }) else { fall(startled: true); return false }
        if shift != 0 || now.y != old.y {
            // Being carried: lean and wobble with the ride.
            lean.velocity += clamp(shift * 0.05, 1.2)
            ears.velocity += clamp(shift * 0.12, 3)
            if case .walk(let to) = activity { activity = .walk(to: to + shift) }
        }
        position = CGPoint(x: min(max(x, now.minX), now.maxX), y: now.y)
        ground = now
        return true
    }

    private mutating func fall(startled: Bool = false) {
        ground = nil
        velocity = .zero
        bounces = 0
        isPetted = false
        if startled { burst(.surprise, count: 1) }
        activity = .air
    }

    private mutating func fly(_ dt: CGFloat, _ world: World) {
        let before = position
        velocity.dy = max(velocity.dy - Self.gravity * dt, -2600)
        position.x += velocity.dx * dt
        position.y += velocity.dy * dt

        // Bounce off the outer edges of the screens, the top one too: it must never fly out of sight.
        if let screen = world.screen(at: before) {
            let f = screen.frame, half = 38 * scale, middle = before.y + 30 * scale
            // An edge is open only where another screen really continues behind it.
            let openLeft = world.screens.contains { abs($0.frame.maxX - f.minX) < 2 && $0.frame.minY <= middle && $0.frame.maxY >= middle }
            let openRight = world.screens.contains { abs($0.frame.minX - f.maxX) < 2 && $0.frame.minY <= middle && $0.frame.maxY >= middle }
            let openTop = world.screens.contains { abs($0.frame.minY - f.maxY) < 2 && $0.frame.minX <= position.x && $0.frame.maxX >= position.x }
            let left = openLeft ? -CGFloat.infinity : f.minX + half
            let right = openRight ? CGFloat.infinity : f.maxX - half
            if (position.x < left && velocity.dx < 0) || (position.x > right && velocity.dx > 0) {
                position.x = min(max(position.x, left), right)
                if abs(velocity.dx) > 200 {
                    lean.velocity += velocity.dx > 0 ? 6 : -6
                }
                velocity.dx *= -0.55
            }
            // The top of a small jump may brush the ceiling; a throw bumps its head and comes back down.
            let ceiling = f.maxY - 78 * scale
            if !openTop, position.y > ceiling, velocity.dy > 300 {
                position.y = max(ceiling, before.y)
                stretch.velocity -= 2 + min(5, velocity.dy / 300)
                velocity.dy *= -0.3
            }
        }

        // Dropped below the top of the Dock: put it on top.
        if let above = world.surfaces.filter({ !$0.isWindow && $0.contains(position.x) && position.y < $0.y - 1 && before.y < $0.y - 1 }).max(by: { $0.y < $1.y }) {
            position.y = above.y
            velocity.dy = min(velocity.dy, 0)
            land(on: above)
            return
        }

        guard velocity.dy <= 0 else { return }
        let under = world.surfaces
            .filter { before.y >= $0.y - 0.5 && position.y <= $0.y && $0.contains(position.x, slack: 10) }
            .max { $0.y < $1.y }
        if let under {
            land(on: under)
        } else if let lowest = world.screens.map(\.frame.minY).min(), position.y < lowest - 40 {
            // Fell past every edge: set it down on the nearest ground.
            let floors = world.surfaces.filter { !$0.isWindow }
            guard let home = floors.min(by: { gap($0) < gap($1) }) else { return }
            position.x = min(max(position.x, home.minX + 20), home.maxX - 20)
            land(on: home)
        }
    }

    private func gap(_ s: Surface) -> CGFloat { max(s.minX - position.x, 0, position.x - s.maxX) }

    private mutating func land(on surface: Surface) {
        let speed = -velocity.dy
        position.x = min(max(position.x, surface.minX), surface.maxX)
        position.y = surface.y
        let force = min(1, speed / 1500)
        stretch.velocity -= 2.5 + 7.5 * force
        nod.velocity -= 45 * force
        earLift.velocity -= 6 * force
        if force > 0.25 { dust(Int(3 + 5 * force), force) }

        if speed > 1150, bounces < 2 {
            // A soft bounce, like a rubber ball.
            bounces += 1
            velocity = CGVector(dx: velocity.dx * 0.55, dy: speed * 0.30)
            return
        }
        velocity = .zero
        ground = surface
        if force > 0.9 { dizzyUntil = time + 1.5 }
        activity = .idle(until: time + dice.between(0.9, 2.2))
    }

    // MARK: - On the ground

    private mutating func act(_ dt: CGFloat, _ s: Senses) {
        if isPetted {
            if time > nextHeart {
                nextHeart = time + dice.between(0.28, 0.5)
                burst(.heart, count: 1)
            }
            return
        }

        // Food first.
        if let treat, treat.surface != nil, activity != .eat, canInterrupt {
            let distance = treat.position.x - position.x
            if treat.surface != ground?.id {
                // It landed somewhere else: jump over there.
                if let there = s.world.surfaces.first(where: { $0.id == treat.surface && $0.contains(treat.position.x, slack: 30) }) {
                    let launch = Self.launch(from: position, to: CGPoint(x: min(max(treat.position.x, there.minX + 10), there.maxX - 10), y: there.y))
                    facing = launch.dx >= 0 ? 1 : -1
                    activity = .crouch(until: time + 0.35, launch: launch)
                }
            } else if abs(distance) < 27 * scale {
                facing = distance >= 0 ? 1 : -1
                nextMunch = time
                activity = .eat
            } else {
                activity = .walk(to: treat.position.x - (distance > 0 ? 24 : -24) * scale)
            }
        } else if s.idle > Self.sleepAfter, canInterrupt, activity != .typing, activity != .clicking, treat == nil {
            if s.roams, s.idle < Self.sleepAfter + 45, let friend = neighbour(s), abs(friend.position.x - position.x) > 92 * scale {
                // Friends nap side by side.
                activity = .walk(to: spot(beside: friend))
            } else {
                activity = .sleep(until: .infinity)
            }
        } else if case .idle = activity, treat == nil, let friend = neighbour(s) {
            meet(friend)
        }

        switch activity {
        case .idle(let until):
            if treat != nil { facing = (treat!.position.x - position.x) >= 0 ? 1 : -1 } else if time > until { decide(s) }

        case .walk(let to):
            guard let ground else { return }
            let goal = min(max(to, ground.minX + 6), ground.maxX - 6)
            let distance = goal - position.x
            let speed = (treat == nil ? 46 : 150) * scale
            facing = distance >= 0 ? 1 : -1
            gait += dt * speed / (20 * scale)
            if abs(distance) <= speed * dt {
                position.x = goal
                activity = .idle(until: time + dice.between(2.5, 7))
            } else {
                position.x += facing * speed * dt
            }

        case .crouch(let until, let launch):
            if time > until {
                velocity = launch
                stretch.velocity += 8
                ground = nil
                bounces = 0
                dust(3, 0.4)
                activity = .air
            }

        case .typing:
            if time - lastKey > 2 {
                if keysInRow >= 120 {
                    // A long bit of work deserves a little party.
                    joyUntil = time + 1.6
                    burst(.sparkle, count: 8)
                    begin(.hop, for: 0.45)
                } else {
                    activity = .idle(until: time + dice.between(1.5, 4))
                }
            }

        case .clicking:
            // Back to its own life soon, or it would never go anywhere while someone works.
            if time - lastClick > 2 { activity = .idle(until: time + dice.between(0.5, 1.5)) }

        case .sleep:
            if time > nextZ {
                nextZ = time + 1.7
                burst(.zzz, count: 1)
            }

        case .wake(let until):
            if time > until { begin(.stretch, for: 1.3) }

        case .eat:
            guard treat != nil else { activity = .idle(until: time + 1); return }
            if time > nextMunch {
                nextMunch = time + 0.27
                treat!.left -= 0.17
                stretch.velocity -= 1.6
                burst(.crumb, count: 3)
                if treat!.left <= 0 {
                    treat = nil
                    joyUntil = time + 2.2
                    burst(.heart, count: 5)
                    begin(.hop, for: 0.45)
                }
            }

        case .trick(let trick, let start, let until):
            if trick == .hop, time - start < dt * 1.5 { stretch.velocity += 3 }
            if time > until { activity = .idle(until: time + dice.between(2, 6)) }

        case .air, .held:
            break
        }
    }

    private var canInterrupt: Bool {
        switch activity {
        case .idle, .walk, .typing, .clicking: true
        case .trick(let trick, _, _): trick != .hop
        default: false
        }
    }

    private mutating func wakeUp() {
        stretch.velocity += 3
        activity = .wake(until: time + 0.5)
    }

    private mutating func begin(_ trick: Trick, for duration: CGFloat) {
        activity = .trick(trick, start: time, until: time + duration)
    }

    // MARK: - Friends

    /// The closest pet on the same surface.
    private func neighbour(_ s: Senses) -> Friend? {
        guard let ground else { return nil }
        return s.friends.filter { $0.surface == ground.id && ground.contains($0.position.x, slack: 10) }
            .min { abs($0.position.x - position.x) < abs($1.position.x - position.x) }
    }

    private func spot(beside friend: Friend) -> CGFloat {
        friend.position.x + (friend.position.x > position.x ? -80 : 80) * scale
    }

    private mutating func meet(_ friend: Friend) {
        guard let ground else { return }
        let distance = friend.position.x - position.x
        let apart = abs(distance) / scale
        if apart < 58 {
            // Too close: one of them steps aside, or past the friend when there is no room.
            if friend.isFree, rank < friend.rank { return }
            let away: CGFloat = distance == 0 ? (dice.chance(0.5) ? 1 : -1) : (distance > 0 ? -1 : 1)
            let x = position.x + away * (80 * scale - abs(distance))
            activity = .walk(to: ground.contains(x, slack: -8) ? x : friend.position.x - away * 80 * scale)
        } else if apart < 120 {
            let answers = friend.isGreeting && time > nextHello - 25
            guard answers || (friend.isFree && time > nextHello) else { return }
            facing = distance > 0 ? 1 : -1
            nextHello = time + dice.between(45, 100)
            begin(.hello, for: 2)
            burst(.heart, count: 2)
        }
    }

    /// Picks something to do next. It rests a lot, so it stays pleasant and not distracting.
    private mutating func decide(_ s: Senses) {
        guard let ground else { return }
        // Now and then it visits a friend.
        if s.roams, dice.chance(0.3) {
            if let friend = neighbour(s) {
                if abs(friend.position.x - position.x) > 130 * scale {
                    activity = .walk(to: spot(beside: friend))
                    return
                }
            } else if let away = s.friends.first(where: { $0.surface != nil }),
                      let there = s.world.surfaces.first(where: { $0.id == away.surface && $0.contains(away.position.x, slack: 10) }),
                      s.climbs || !there.isWindow, there.width > 180 * scale,
                      s.world.screen(at: position) == s.world.screen(at: away.position) {
                let x = min(max(spot(beside: away), there.minX + 20), there.maxX - 20)
                let leap = Self.launch(from: position, to: CGPoint(x: x, y: there.y))
                facing = leap.dx >= 0 ? 1 : -1
                activity = .crouch(until: time + 0.42, launch: leap)
                return
            }
        }
        let roll = dice.between(0, 1)
        if s.roams, roll < 0.42 {
            var x = position.x + (dice.chance(0.5) ? 1 : -1) * dice.between(70, 340)
            // Sometimes it wanders over to the pointer to say hello.
            if dice.chance(0.3), ground.contains(s.cursor.x), abs(s.cursor.y - position.y) < 400 { x = s.cursor.x }
            if !ground.contains(x) { x = position.x - (x - position.x) }
            activity = .walk(to: min(max(x, ground.minX + 10), ground.maxX - 10))
        } else if s.roams, s.climbs || ground.isWindow, roll < 0.58, let leap = leap(in: s.world, climbs: s.climbs) {
            facing = leap.dx >= 0 ? 1 : -1
            activity = .crouch(until: time + 0.42, launch: leap)
        } else if roll < 0.90 {
            let trick: Trick = [.wave, .stretch, .twirl, .wash, .look, .look, .hop].randomElement(using: &dice)!
            let length: CGFloat = switch trick {
            case .wave: 1.7
            case .stretch: 1.4
            case .twirl: 0.9
            case .wash: 2.2
            case .look: 2.4
            case .hop: 0.45
            case .hello: 2
            }
            begin(trick, for: length)
        } else if roll < 0.93 {
            activity = .sleep(until: time + dice.between(15, 35))
        } else {
            activity = .idle(until: time + dice.between(3, 8))
        }
    }

    /// The jump that carries it to another surface on the same screen.
    private mutating func leap(in world: World, climbs: Bool) -> CGVector? {
        guard let ground, let screen = world.screen(at: position) else { return nil }
        let options = world.surfaces.filter {
            $0.id != ground.id && (climbs || !$0.isWindow) && $0.width > 70
                && screen.frame.contains(CGPoint(x: ($0.minX + $0.maxX) / 2, y: $0.y + 1))
        }
        guard let goal = options.randomElement(using: &dice) else { return nil }
        let near = min(max(position.x + dice.between(-160, 160), goal.minX + 25), goal.maxX - 25)
        return Self.launch(from: position, to: CGPoint(x: near, y: goal.y))
    }

    static func launch(from a: CGPoint, to b: CGPoint) -> CGVector {
        let top = max(a.y, b.y) + 46
        let up = sqrt(2 * gravity * (top - a.y))
        let duration = up / gravity + sqrt(2 * (top - b.y) / gravity)
        return CGVector(dx: (b.x - a.x) / duration, dy: up)
    }

    private mutating func moveTreat(_ dt: CGFloat, _ world: World) {
        guard var t = treat else { return }
        t.age += dt
        if t.age > 25, activity != .eat { treat = nil; return }
        if t.surface == nil {
            let before = t.position.y
            t.velocity -= 1500 * dt
            t.position.y += t.velocity * dt
            t.spin += dt * 5
            let under = world.surfaces.filter { before >= $0.y - 0.5 && t.position.y <= $0.y && $0.contains(t.position.x, slack: 4) }.max { $0.y < $1.y }
            if let under {
                t.position.y = under.y
                if t.velocity < -260 {
                    t.velocity *= -0.36
                } else {
                    t.velocity = 0
                    t.spin = 0
                    t.surface = under.id
                }
            } else if t.position.y < (world.screens.map(\.frame.minY).min() ?? 0) - 100 {
                treat = nil
                return
            }
        } else if let id = t.surface {
            guard let s = world.surfaces.first(where: { $0.id == id && $0.contains(t.position.x, slack: 30) }) else { treat = nil; return }
            t.position.y = s.y
        }
        treat = t
    }

    // MARK: - Looks

    private mutating func animate(_ dt: CGFloat, _ s: Senses) {
        var p = Pose()
        let head = CGPoint(x: position.x, y: position.y + 46 * scale)
        let breathing = sin(time * (isAsleep ? 1.7 : 2.6))
        let joyful = time < joyUntil
        let dizzy = time < dizzyUntil

        stretch.target = breathing * 0.018
        lean.target = 0
        turn.target = 0
        earLift.target = 0
        ears.target = 0
        hang.target = 0
        keyboard.target = 0
        mouse.target = 0
        shades.target = 0
        nightcap.target = 0
        tilt.target = sin(time * 0.55) * 0.05
        nod.target = breathing * 0.5
        paws[0].target = 0
        paws[1].target = 0
        tail.target = sin(time * 1.9) * 0.6

        // The eyes follow the pointer, or a falling treat.
        let interest = treat.map(\.position) ?? s.cursor
        let dx = interest.x - head.x, dy = interest.y - head.y
        let distance = max(1, hypot(dx, dy))
        let notice = distance < 900 ? min(1, distance / 110) : 0
        lookX.target = dx / distance * notice
        lookY.target = dy / distance * notice
        if notice > 0 {
            turn.target = lookX.target * 0.35
            // It tilts its head at things that come close.
            if distance < 260 { tilt.target = -lookX.target * 0.13 }
        }

        switch activity {
        case .idle:
            break

        case .walk:
            turn.target = facing * 0.95
            lookX.target = facing * 0.6
            lookY.target = 0
            let step = sin(gait * .pi)
            if species == .bunny || treat != nil {
                // Hops along.
                let hop = abs(step)
                p.lift = hop * (treat != nil ? 15 : 9)
                stretch.target = (hop - 0.5) * 0.16
                p.leftFoot = CGPoint(x: -facing * 3 * hop, y: -hop)
                p.rightFoot = p.leftFoot
                earLift.target = -(hop - 0.5) * 0.6
            } else {
                // Waddles: one foot, then the other.
                p.leftFoot = CGPoint(x: facing * 5 * cos(gait * .pi), y: max(0, step) * 6)
                p.rightFoot = CGPoint(x: -facing * 5 * cos(gait * .pi), y: max(0, -step) * 6)
                p.lift = abs(step) * 1.8
                lean.target = step * 0.085 - facing * 0.03
                ears.target = -step * 0.12
            }
            tail.target = sin(gait * .pi) * 0.9
            tilt.target = -lean.target * 0.6
            nod.target = -abs(step) * 1.4

        case .crouch(_, let launch):
            stretch.target = -0.30
            turn.target = clamp(launch.dx * 0.004, 0.8)
            lookX.target = turn.target
            lookY.target = 1
            tail.target = sin(time * 22) * 0.7

        case .air:
            stretch.target = min(0.20, abs(velocity.dy) * 0.00016)
            lean.target = clamp(-velocity.dx * 0.00035, 0.5)
            turn.target = clamp(velocity.dx * 0.004, 0.8)
            earLift.target = clamp(velocity.dy * -0.0011, 1)
            p.leftFoot = CGPoint(x: -2, y: -3)
            p.rightFoot = CGPoint(x: 2, y: -3)
            p.leftPaw = 0.7
            p.rightPaw = 0.7
            p.eyes = velocity.dy < -500 ? .wide : .open
            p.mouth = .open
            p.shadow = 0

        case .held:
            hang.target = 1
            stretch.target = 0.17 + clamp(velocity.dy * 0.00008, 0.12)
            lean.target = clamp(-velocity.dx * 0.0011, 0.8)
            earLift.target = clamp(velocity.dy * -0.0006, 0.6) - 0.2
            turn.target = 0
            let kick = sin(time * 11)
            p.leftFoot = CGPoint(x: kick * 2, y: -4 + kick * 2)
            p.rightFoot = CGPoint(x: kick * 2, y: -4 - kick * 2)
            let fast = hypot(velocity.dx, velocity.dy) > 900
            p.eyes = fast ? .wide : .open
            p.mouth = fast ? .open : .small
            p.shadow = 0

        case .typing:
            keyboard.target = 1
            nod.target = -2.5
            tilt.target = sin(time * 2.1) * 0.07
            lookX.target = sin(time * 1.3) * 0.5
            lookY.target = -0.9
            turn.target = 0
            earLift.target = 0.15
            p.glow = min(1, max(0, (typingHeat - 2.5) / 5))
            if isCool {
                // Cool as can be: head up, bopping along.
                shades.target = 1
                lookY.target = 0
                nod.target = -1.5 + sin(time * 13) * 1.6
                tilt.target = sin(time * 6.5) * 0.09
                tail.target = sin(time * 11)
                p.mouth = .open
            }

        case .clicking:
            mouse.target = 1
            nod.target = -2
            tilt.target = -0.07
            lookX.target = 0.55
            lookY.target = -0.85
            turn.target = 0.15

        case .sleep:
            // Sits down, and the heavy head sinks onto the body.
            stretch.target = -0.10 + breathing * 0.022
            nod.target = -8 + breathing * 0.8
            tilt.target = 0.13
            p.eyes = .asleep
            nightcap.target = 1
            earLift.target = -0.75
            tail.target = -0.6
            lookX.target = 0
            lookY.target = 0

        case .wake(let until):
            p.eyes = time < until - 0.25 ? .squeezed : .open
            stretch.target = 0.05

        case .eat:
            turn.target = facing * 0.8
            lookX.target = facing * 0.6
            lookY.target = -1
            p.mouth = .chew(sin(time * 23))
            p.eyes = .happy
            tail.target = sin(time * 12)

        case .trick(let trick, let start, let until):
            let t = (time - start) / (until - start)
            switch trick {
            case .wave:
                turn.target = 0
                paws[0].target = 0.75 + 0.25 * sin(time * 15)
                lean.target = -0.05
                tilt.target = -0.13
                p.mouth = .open
            case .stretch:
                // Down low, then up tall with a yawn.
                stretch.target = t < 0.35 ? -0.22 : (t < 0.85 ? 0.22 : 0)
                p.eyes = t > 0.3 && t < 0.9 ? .squeezed : .open
                p.mouth = t > 0.35 && t < 0.85 ? .open : .smile
                earLift.target = t < 0.85 ? -0.5 : 0
            case .twirl:
                let ease = t * t * (3 - 2 * t)
                p.spin = cos(ease * .pi * 4)
                p.lift = sin(min(1, t) * .pi) * 16
                p.mouth = .open
                turn.target = 0
            case .wash:
                paws[1].target = 0.55 + 0.35 * sin(time * 9)
                lean.target = 0.04
                turn.target = 0.4
                tilt.target = -0.14
                p.eyes = .happy
            case .look:
                let side: CGFloat = t < 0.4 ? -1 : (t < 0.8 ? 1 : 0)
                turn.target = side * 0.75
                lookX.target = side
                lookY.target = 0.2
                tilt.target = -side * 0.16
                earLift.target = 0.3
            case .hello:
                // Turns to the friend, waves and bounces.
                turn.target = facing * 0.7
                lookX.target = facing
                lookY.target = 0
                paws[facing > 0 ? 1 : 0].target = 0.75 + 0.25 * sin(time * 15)
                tilt.target = -facing * 0.12
                p.lift = abs(sin(t * .pi * 3)) * 5
                p.eyes = .happy
                p.mouth = .open
                tail.target = sin(time * 11)
            case .hop:
                p.lift = sin(min(1, t) * .pi) * 24
                earLift.target = t < 0.5 ? -0.6 : 0.8
                p.leftFoot = CGPoint(x: 0, y: -2)
                p.rightFoot = CGPoint(x: 0, y: -2)
            }
        }

        if joyful, !isAsleep {
            if p.eyes == .open { p.eyes = .happy }
            if p.mouth == .smile { p.mouth = .open }
            p.blush = 1
            tail.target = sin(time * 13)
        }
        if isPetted {
            p.eyes = .happy
            p.mouth = .smile
            p.blush = 1
            stretch.target = -0.04 + sin(time * 9) * 0.015
            lean.target = clamp(-dx / (70 * scale), 1) * 0.13
            turn.target = clamp(dx / (40 * scale), 1) * 0.35
            earLift.target = -0.55
            // Pushes its head into your hand.
            tilt.target = clamp(-dx / (50 * scale), 1) * 0.17
            nod.target = 1.5 + sin(time * 9) * 0.8
            tail.target = sin(time * 7)
        }
        if dizzy, activity != .air, !isHeld, p.spin == 1 {
            p.eyes = .squeezed
            p.mouth = .small
            lean.target = sin(time * 8) * 0.10
        }

        // A hard squash scrunches up the face.
        if case .crouch = activity {} else if stretch.value < -0.24, p.eyes == .open { p.eyes = .squeezed }

        // Blinking.
        if time > nextBlink { nextBlink = time + (dice.chance(0.2) ? 0.28 : dice.between(2, 5.5)) }
        let untilBlink = nextBlink - time
        if untilBlink < 0.15 { p.lid = abs(untilBlink - 0.075) / 0.075 }

        for i in 0...1 {
            keys[i] *= exp(-dt / 0.075)
            clicks[i] *= exp(-dt / 0.17)
        }
        wheelSpeed *= exp(-dt / 0.25)
        wheel += wheelSpeed * dt
        mouse.step(dt); shades.step(dt)
        stretch.step(dt); lean.step(dt); turn.step(dt); ears.step(dt); earLift.step(dt); tail.step(dt)
        lookX.step(dt); lookY.step(dt); hang.step(dt); keyboard.step(dt); nightcap.step(dt)
        paws[0].step(dt); paws[1].step(dt); tilt.step(dt); nod.step(dt)
        stretch.value = min(max(stretch.value, -0.5), 0.5)

        p.stretch = stretch.value
        p.lean = lean.value
        p.turn = turn.value
        p.earSwing = ears.value * 0.6 - lean.value * 0.5 + lean.velocity * 0.02
        p.earLift = earLift.value
        p.tail = tail.value
        p.tilt = tilt.value
        p.nod = nod.value
        p.look = CGVector(dx: lookX.value, dy: lookY.value)
        p.hang = hang.value
        p.keyboard = max(0, keyboard.value)
        p.nightcap = max(0, nightcap.value)
        p.leftPaw = max(p.leftPaw, paws[0].value)
        p.rightPaw = max(p.rightPaw, paws[1].value)
        p.leftKey = keys[0]
        p.rightKey = keys[1]
        p.mouse = max(0, mouse.value)
        p.leftClick = clicks[0]
        p.rightClick = clicks[1]
        p.wheel = wheel
        p.shades = max(0, shades.value)
        p.hue = (time * 0.45).truncatingRemainder(dividingBy: 1)
        pose = p
    }

    private mutating func burst(_ kind: Particle.Kind, count: Int) {
        let head = CGPoint(x: position.x, y: position.y + 80 * scale)
        for i in 0..<count {
            var new = Particle(kind: kind, position: head, velocity: .zero, life: 1.2, size: 7 * scale)
            new.wobble = dice.between(0, 6)
            switch kind {
            case .heart:
                // Several at once fan out instead of piling up.
                new.position.x += (count > 1 ? CGFloat(i) / CGFloat(count - 1) * 60 - 30 : dice.between(-28, 28)) * scale
                new.position.y += dice.between(-4, 16) * scale
                new.velocity = CGVector(dx: dice.between(-12, 12), dy: dice.between(38, 62) * scale)
                new.size = dice.between(6, 10) * scale
                new.life = dice.between(1.0, 1.5)
            case .zzz:
                new.position = CGPoint(x: head.x + 30 * scale, y: head.y - 14 * scale)
                new.velocity = CGVector(dx: 9 * scale, dy: 17 * scale)
                new.size = dice.between(6, 9) * scale
                new.life = 2.6
            case .sparkle:
                let angle = dice.between(0, .pi * 2)
                new.position.y -= 32 * scale
                new.velocity = CGVector(dx: cos(angle) * 85 * scale, dy: (sin(angle) * 70 + 40) * scale)
                new.gravity = 110
                new.life = dice.between(0.8, 1.2)
            case .crumb:
                new.position = treat?.position ?? position
                new.position.y += 9 * scale
                new.velocity = CGVector(dx: dice.between(-60, 60), dy: dice.between(50, 120))
                new.gravity = 520
                new.life = 0.45
                new.size = dice.between(1.6, 3) * scale
            case .note:
                new.position.x += dice.between(-30, 30) * scale
                new.velocity = CGVector(dx: dice.between(-8, 8), dy: 34 * scale)
                new.life = 1.4
            case .spark:
                // Flies up from the keys.
                new.position = CGPoint(x: position.x + dice.between(-26, 26) * scale, y: position.y + 12 * scale)
                new.velocity = CGVector(dx: dice.between(-75, 75) * scale, dy: dice.between(80, 150) * scale)
                new.gravity = 260
                new.life = dice.between(0.5, 0.8)
                new.size = dice.between(5, 7.5) * scale
            case .code:
                // Rises beside the laptop, one side and then the other.
                let side: CGFloat = keysInRow % 12 < 6 ? -1 : 1
                new.position = CGPoint(x: position.x + side * dice.between(36, 48) * scale, y: position.y + 40 * scale)
                new.velocity = CGVector(dx: side * 5 * scale, dy: 30 * scale)
                new.life = 1.7
                new.size = 13 * scale
            case .surprise:
                new.velocity = CGVector(dx: 0, dy: 22 * scale)
                new.position.y += 10 * scale
                new.life = 0.8
                new.size = 11 * scale
            case .dust:
                break
            }
            particles.append(new)
        }
    }

    private mutating func dust(_ count: Int, _ force: CGFloat) {
        for i in 0..<count {
            let side: CGFloat = i % 2 == 0 ? 1 : -1
            particles.append(Particle(
                kind: .dust,
                position: CGPoint(x: position.x + side * 18 * scale, y: position.y + 3),
                velocity: CGVector(dx: side * dice.between(25, 80) * (0.5 + force), dy: dice.between(8, 30)),
                life: dice.between(0.35, 0.6), size: dice.between(4, 8) * scale
            ))
        }
    }
}

func clamp(_ value: CGFloat, _ limit: CGFloat) -> CGFloat { min(max(value, -limit), limit) }
