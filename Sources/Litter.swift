import AppKit

// The mess the cats leave behind. A cat drops paw prints while it runs and scratch
// marks while it works its claws (grooming or clawing a wall). Marks live in the
// saver view's coordinates, fade out over their lifetime, and are drawn underneath
// the cats.

/// Accumulates, ages and draws the marks. `update(nekos:)` is called once per 60fps
/// tick; it emits new marks from each cat's motion and culls faded ones.
@MainActor
final class LitterField {
    /// One mark on screen.
    private struct Mark {
        enum Kind { case paw, scratch }
        let kind: Kind
        let pos: NSPoint
        let angle: CGFloat // radians: paw points along travel, scratch is tilted
        let birth: Int // tick when created
    }

    /// Per-cat emission state. Paw spacing and the scratch cadence are measured per
    /// cat, so two cats never drop their prints in lockstep.
    private struct Emitter {
        var prevPos: NSPoint?
        var lastPawPos: NSPoint? // nil until the first running frame seeds it
        var pawSide: CGFloat = 1 // flip each print for a left/right foot
        var lastScratch = -9999 // safely in the past; never Int.min (subtraction would overflow)
    }

    var pawsEnabled = false
    var scratchEnabled = false
    /// How much bigger than Neco's own cat these marks belong to (Tuning.unit), so
    /// the mess grows with the sprite.
    var unit: CGFloat = 1
    /// Mark colour, picked against the background by the engine.
    var ink: NSColor = .black

    private var marks: [Mark] = []
    private var emitters: [Emitter] = []
    private var tick = 0

    // Tunables. Distances are for unit == 1; times are in ticks (60 per second).
    private let pawSpacing: CGFloat = 26 // travel distance between paw prints
    private let scratchInterval = 9 // ~7 scratch marks per second while clawing
    private let pawLife = 60 * 12 // 12s
    private let scratchLife = 60 * 20 // 20s
    private let maxMarks = 400 // hard cap: drop the oldest beyond this

    private func life(of kind: Mark.Kind) -> Int {
        kind == .paw ? pawLife : scratchLife
    }

    /// Advance one tick.
    func update(nekos: [Neko]) {
        tick += 1
        if emitters.count != nekos.count {
            emitters = Array(repeating: Emitter(), count: nekos.count)
        }
        marks.removeAll { tick - $0.birth > life(of: $0.kind) }
        for (index, neko) in nekos.enumerated() {
            emit(from: neko, index: index)
        }
    }

    private func emit(from neko: Neko, index: Int) {
        var emitter = emitters[index]
        defer { emitters[index] = emitter }

        let pos = neko.pos
        let previous = emitter.prevPos
        emitter.prevPos = pos

        if pawsEnabled, neko.isRunning {
            if let last = emitter.lastPawPos, hypot(pos.x - last.x, pos.y - last.y) >= pawSpacing * unit {
                let heading = previous.map { atan2(pos.y - $0.y, pos.x - $0.x) } ?? 0
                // Step sideways from the path so prints alternate like real feet.
                let off = 6 * unit * emitter.pawSide
                let p = NSPoint(x: pos.x + cos(heading + .pi / 2) * off,
                                y: pos.y + sin(heading + .pi / 2) * off)
                add(Mark(kind: .paw, pos: p, angle: heading, birth: tick))
                emitter.lastPawPos = pos
                emitter.pawSide *= -1
            } else if emitter.lastPawPos == nil {
                emitter.lastPawPos = pos // seed on the first running frame; the first step drops no print
            }
        } else {
            emitter.lastPawPos = pos // measure spacing fresh from where the next run starts
        }

        if scratchEnabled, neko.isClawing, tick - emitter.lastScratch >= scratchInterval {
            // Deterministic scatter (no RNG): derive jitter and tilt from the tick,
            // offset per cat so two cats clawing at once do not stamp the same marks.
            let seed = tick + index * 17
            let jitter = CGFloat((seed * 37) % 18 - 9) * unit
            let tilt = CGFloat((seed * 53) % 50 - 25) * .pi / 180
            let p = NSPoint(x: pos.x + jitter, y: pos.y + jitter * 0.5)
            add(Mark(kind: .scratch, pos: p, angle: tilt, birth: tick))
            emitter.lastScratch = tick
        }
    }

    private func add(_ mark: Mark) {
        marks.append(mark)
        if marks.count > maxMarks {
            marks.removeFirst(marks.count - maxMarks)
        }
    }

    /// Marks are held in view coordinates, so a resize would strand them; the cats
    /// start over on a clean floor instead.
    func clear() {
        marks.removeAll()
        emitters.removeAll()
    }

    func draw(in context: CGContext) {
        for mark in marks {
            let a = alpha(of: mark)
            switch mark.kind {
            case .paw: drawPaw(context, at: mark.pos, angle: mark.angle, alpha: a)
            case .scratch: drawScratch(context, at: mark.pos, angle: mark.angle, alpha: a)
            }
        }
    }

    /// Opacity for a mark: full for most of its life, then fading over the last quarter.
    private func alpha(of mark: Mark) -> CGFloat {
        let age = CGFloat(tick - mark.birth)
        let life = CGFloat(life(of: mark.kind))
        let fadeStart = life * 0.75
        guard age > fadeStart else { return 1 }
        return max(0, 1 - (age - fadeStart) / (life - fadeStart))
    }

    /// A paw print: one big pad plus four toe beans, drawn pointing +y then rotated
    /// so it points along the direction of travel.
    private func drawPaw(_ ctx: CGContext, at p: NSPoint, angle: CGFloat, alpha: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: angle - .pi / 2) // shape points +y; align +y with travel
        ctx.setFillColor(ink.withAlphaComponent(0.5 * alpha).cgColor)
        let s: CGFloat = 1.2 * unit
        ctx.fillEllipse(in: CGRect(x: -5 * s, y: -6 * s, width: 10 * s, height: 8 * s))
        let toes = [CGPoint(x: -5, y: 3), CGPoint(x: -2, y: 6.5), CGPoint(x: 2, y: 6.5), CGPoint(x: 5, y: 3)]
        for t in toes {
            ctx.fillEllipse(in: CGRect(x: (t.x - 1.6) * s, y: (t.y - 1.6) * s,
                                       width: 3.2 * s, height: 3.2 * s))
        }
    }

    /// A scratch mark: three parallel claw streaks with a slight slant.
    private func drawScratch(_ ctx: CGContext, at p: NSPoint, angle: CGFloat, alpha: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: angle)
        ctx.setStrokeColor(ink.withAlphaComponent(0.45 * alpha).cgColor)
        ctx.setLineWidth(1.6 * unit)
        ctx.setLineCap(.round)
        let len: CGFloat = 16 * unit
        for i in 0 ..< 3 {
            let x = CGFloat(i - 1) * 4 * unit
            ctx.move(to: CGPoint(x: x, y: -len / 2))
            ctx.addLine(to: CGPoint(x: x + 1.5 * unit, y: len / 2))
        }
        ctx.strokePath()
    }
}
