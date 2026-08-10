import Foundation

// The cat's brain, taken from Neco (the desktop-pet app) and cut down for a screen
// saver. Behind the shield window there is no cursor to chase — moving the mouse
// dismisses the saver — so the cat always runs Neco's wander mode: it picks a
// random point in `field`, runs to it, and on arrival falls into the original oneko
// idle chain (sit -> groom at a wall -> paw -> scratch -> yawn -> sleep), waking
// with a startle when the next destination pulls the target away.
//
// The two places that read `NSScreen` in the app read `field` here instead: a saver
// gets one view per display and may only draw inside its own bounds.

/// Motion constants. Distances are quoted for `baseScale` and scaled from there, so
/// a bigger cat takes proportionally bigger steps and stops the same distance short
/// of its target.
struct Tuning {
    /// Neco's own sprite scale. The sprite is 32x32, so that is a 64pt cat.
    static let baseScale: CGFloat = 2

    /// Sprite scale, from the sheet's "Size".
    var scale: CGFloat = 2
    /// Multiplier on the walking speed, from the sheet's "Speed".
    var speedFactor: CGFloat = 1

    /// How much bigger than Neco's cat this one is. Also scales the litter marks.
    var unit: CGFloat {
        scale / Self.baseScale
    }

    /// Pixels per 60fps tick.
    var speed: CGFloat {
        6.0 * unit * speedFactor
    }

    /// How close counts as "reached the target".
    var stopDistance: CGFloat {
        24 * unit
    }

    /// The target must move this far to wake a sleeping cat.
    var wakeDistance: CGFloat {
        40 * unit
    }

    /// How close to an edge counts as "at the wall".
    var edgeMargin: CGFloat {
        24 * unit
    }

    /// When not at a wall, the chance of sharpening claws (togi) instead of
    /// pawing (jare) on stop.
    let togiChance = 0.5

    // Idle-chain durations, in seconds. Mirror oneko.h (there 1 tick ~= 0.125s):
    // STOP 4, JARE 10, KAKI 4, AKUBI 6, AWAKE 3, TOGI 10.
    let stopTime = 0.5
    let jareTime = 1.25
    let kakiTime = 0.5
    let akubiTime = 0.75
    let awakeTime = 0.375
    let togiTime = 1.25

    let animTicks = 7 // run/idle frame swap cadence (~8fps, like the original)
    let sleepAnimTicks = 30 // slower sleeping breath

    /// Once the cat reaches its destination, linger this long (seconds) before
    /// picking a new one and running off again.
    let dwellRange = 0.4 ... 2.0
}

@MainActor
final class Neko {
    enum Motion { case running, awake, stop, jare, kaki, akubi, sleep, togi }

    private static let dirs = ["right", "upright", "up", "upleft", "left", "dwleft", "down", "dwright"]

    /// The rectangle the cat lives in: the saver view's bounds.
    var field: CGRect
    /// Re-read every frame, so the sheet's Size and Speed apply without a restart.
    var tuning: Tuning

    var pos: NSPoint
    private(set) var motion: Motion = .running
    private var dir = "down" // 8-way facing while running
    private var togiDir = "d" // u/d/l/r wall being groomed
    private var headingDx: CGFloat = 0
    private var headingDy: CGFloat = 0
    private var tick = 0
    private var stateStart = 0

    private var target = NSPoint.zero
    private var dwell = 0.0 // seconds to linger at the current target before moving on
    private var idleSince = 0 // last tick the cat was moving; the dwell timer counts from here

    init(field: CGRect, tuning: Tuning) {
        self.field = field
        self.tuning = tuning
        pos = Neko.randomPoint(in: field, margin: tuning.edgeMargin)
        pickTarget()
    }

    /// Ticks are the unit of time throughout: `animateOneFrame` is driven at 60fps,
    /// the rate the idle chain was written against.
    private var stateAge: Double {
        Double(tick - stateStart) / 60.0
    }

    /// The cat is on the move; drops paw prints behind it (see LitterField).
    var isRunning: Bool {
        if case .running = motion {
            true
        } else {
            false
        }
    }

    /// The cat is sharpening its claws (togi): at an edge of the view, or — per
    /// Tuning.togiChance — at a random stop anywhere. Scratch marks drop in this state.
    var isClawing: Bool {
        switch motion {
        case .togi: true
        default: false
        }
    }

    private func setState(_ m: Motion) {
        motion = m
        stateStart = tick
    }

    /// The cat is heading somewhere: running toward a target, or waking to do so.
    private var isMoving: Bool {
        switch motion {
        case .running, .awake: true
        default: false
        }
    }

    func update() {
        tick += 1
        let aim = advanceTarget()

        let dx = aim.x - pos.x
        let dy = aim.y - pos.y
        let dist = hypot(dx, dy)

        switch motion {
        case .running:
            chase(dx: dx, dy: dy, dist: dist)

        case .awake:
            if stateAge >= tuning.awakeTime {
                dir = Neko.direction(dx: dx, dy: dy)
                setState(.running)
            }

        case .stop:
            if dist > tuning.stopDistance {
                setState(.awake)
            } else if stateAge >= tuning.stopTime {
                chooseAfterStop()
            }

        case .jare, .togi, .kaki, .akubi:
            advanceIdleChain(dist: dist)

        case .sleep:
            if dist > tuning.wakeDistance {
                setState(.awake)
            }
        }
    }

    /// Move toward the target, or sit down once close enough.
    private func chase(dx: CGFloat, dy: CGFloat, dist: CGFloat) {
        guard dist > tuning.stopDistance else {
            setState(.stop)
            return
        }
        dir = Neko.direction(dx: dx, dy: dy)
        headingDx = dx
        headingDy = dy
        let step = min(tuning.speed, dist)
        pos.x += dx / dist * step
        pos.y += dy / dist * step
    }

    /// One idle-chain step: wake if the target moved away, else advance the chain
    /// (jare -> kaki -> akubi -> sleep; togi rejoins at kaki) after its time.
    private func advanceIdleChain(dist: CGFloat) {
        if dist > tuning.stopDistance {
            setState(.awake)
            return
        }
        let until: Double
        let next: Motion
        switch motion {
        case .jare: (until, next) = (tuning.jareTime, .kaki)
        case .togi: (until, next) = (tuning.togiTime, .kaki)
        case .kaki: (until, next) = (tuning.kakiTime, .akubi)
        default: (until, next) = (tuning.akubiTime, .sleep) // .akubi
        }
        if stateAge >= until {
            setState(next)
        }
    }

    /// Leaving STOP: groom if the cat has run up against an edge of the view.
    /// Otherwise, at random, sharpen claws (togi) facing a random way, else paw (jare).
    private func chooseAfterStop() {
        let m = tuning.edgeMargin
        if headingDx < 0, pos.x - field.minX <= m {
            togiDir = "l"; return setState(.togi)
        }
        if headingDx > 0, field.maxX - pos.x <= m {
            togiDir = "r"; return setState(.togi)
        }
        if headingDy > 0, field.maxY - pos.y <= m {
            togiDir = "u"; return setState(.togi)
        }
        if headingDy < 0, pos.y - field.minY <= m {
            togiDir = "d"; return setState(.togi)
        }
        if Double.random(in: 0 ..< 1) < tuning.togiChance {
            togiDir = ["u", "d", "l", "r"].randomElement() ?? "d"
            setState(.togi)
        } else {
            setState(.jare)
        }
    }

    /// The stand-in for the app's mouse cursor. The cat keeps moving until it
    /// settles, lingers for `dwell`, then a fresh destination pulls the target away
    /// and wakes it — the same way real cursor movement does. Returns the current
    /// target point.
    private func advanceTarget() -> NSPoint {
        if isMoving {
            idleSince = tick
        } else if Double(tick - idleSince) / 60.0 >= dwell {
            pickTarget()
        }
        return target
    }

    /// Pick a fresh random destination, and reset the dwell clock so the cat runs
    /// off before it is eligible to settle again.
    private func pickTarget() {
        target = Neko.randomPoint(in: field, margin: tuning.edgeMargin)
        dwell = .random(in: tuning.dwellRange)
        idleSince = tick
    }

    /// A random point in `rect`, kept `margin` off the very edges — but never
    /// outside a rect too small to hold the margin.
    private static func randomPoint(in rect: CGRect, margin: CGFloat) -> NSPoint {
        NSPoint(
            x: .random(in: (rect.minX + margin) ... max(rect.minX + margin, rect.maxX - margin)),
            y: .random(in: (rect.minY + margin) ... max(rect.minY + margin, rect.maxY - margin))
        )
    }

    /// Which sprite to show right now.
    var frame: String {
        let phase = (tick / tuning.animTicks) % 2
        switch motion {
        case .running: return dir + (phase == 0 ? "1" : "2")
        case .awake: return "awake"
        case .stop: return "mati2"
        case .jare: return phase == 0 ? "jare2" : "mati2" // paw out, then settle
        case .kaki: return phase == 0 ? "kaki1" : "kaki2" // scratch behind the ear
        case .akubi: return "mati3" // yawn reuses mati3, as in oneko
        case .sleep: return (tick / tuning.sleepAnimTicks) % 2 == 0 ? "sleep1" : "sleep2"
        case .togi:
            let n = phase == 0 ? "1" : "2"
            switch togiDir {
            case "u": return "utogi" + n
            case "d": return "dtogi" + n
            case "l": return "ltogi" + n
            default: return "rtogi" + n
            }
        }
    }

    private static func direction(dx: CGFloat, dy: CGFloat) -> String {
        let sector = Int((atan2(dy, dx) / (.pi / 4)).rounded())
        return dirs[((sector % 8) + 8) % 8]
    }
}
