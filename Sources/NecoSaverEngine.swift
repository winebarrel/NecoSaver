import AppKit

/// Simulation and drawing: a field of cats plus the mess they leave.
///
/// Deliberately free of any `NSView` dependency — it takes a rect and a
/// `CGContext` — so the same code drives the screen saver, the preview app's live
/// window and the offscreen PNG snapshots.
@MainActor
final class NecoSaverEngine {
    private(set) var settings: NecoSaverSettings

    /// The desktop picture to sit the cats on. Supplied by the host rather than
    /// read here: the wallpaper is per display, and only the view knows which
    /// display it landed on. Left nil, the backdrop is `settings.background`.
    var wallpaper: Wallpaper? {
        didSet { configureLitter() }
    }

    private var bounds: CGRect = .zero
    private var nekos: [Neko] = []
    private let litter = LitterField()

    init(settings: NecoSaverSettings = .load()) {
        self.settings = settings
    }

    /// Applies new settings, restarting only when the number of cats changed. Size
    /// and speed are picked up in place, so a tweak never teleports anyone.
    func apply(_ newSettings: NecoSaverSettings) {
        guard newSettings != settings else { return }
        let needsRestart = newSettings.catCount != settings.catCount
        settings = newSettings

        if needsRestart {
            reset(bounds: bounds)
            return
        }

        configureLitter()
        for neko in nekos {
            neko.tuning = tuning
        }
    }

    /// Rebuilds the cast, each cat dropped somewhere random with a clean floor.
    func reset(bounds newBounds: CGRect) {
        bounds = newBounds
        litter.clear()
        configureLitter()

        guard bounds.width > 0, bounds.height > 0 else {
            nekos = []
            return
        }
        nekos = (0 ..< settings.catCount).map { _ in Neko(field: bounds, tuning: tuning) }
    }

    /// Rescales in place so a resize never teleports the cats.
    func resize(to newBounds: CGRect) {
        guard bounds.width > 0, bounds.height > 0, !nekos.isEmpty else {
            reset(bounds: newBounds)
            return
        }
        guard newBounds.width > 0, newBounds.height > 0 else { return }

        let sx = newBounds.width / bounds.width
        let sy = newBounds.height / bounds.height
        bounds = newBounds

        for neko in nekos {
            neko.field = newBounds
            neko.pos = NSPoint(x: neko.pos.x * sx, y: neko.pos.y * sy)
        }
        litter.clear()
        // A new aspect ratio crops the wallpaper differently, so the ink is worth
        // deciding again.
        configureLitter()
    }

    /// Advances one 60fps tick — the rate the oneko idle chain was written against,
    /// and what `animationTimeInterval` asks the host for.
    func step() {
        for neko in nekos {
            neko.update()
        }
        litter.update(nekos: nekos)
    }

    /// Backdrop, then the mess, then the cats on top of their own mess.
    func draw(in rect: CGRect, context: CGContext) {
        if let backdrop {
            backdrop.draw(in: rect, context: context)
        } else {
            context.setFillColor(NSColor(calibratedWhite: settings.background, alpha: 1).cgColor)
            context.fill(rect)
        }

        litter.draw(in: context)

        // Nearest neighbour: these are 32x32 dot-art sprites and scaling them
        // smoothly turns the cat into a smudge.
        context.interpolationQuality = .none
        let side = CGFloat(Sprites.width) * settings.size
        for neko in nekos {
            guard let image = SpriteCache.image(neko.frame) else { continue }
            context.draw(image, in: CGRect(x: neko.pos.x - side / 2, y: neko.pos.y - side / 2,
                                           width: side, height: side))
        }
    }

    private var tuning: Tuning {
        Tuning(scale: settings.size, speedFactor: settings.speed)
    }

    /// The picture to sit the cats on, if one was supplied. Nil leaves the grey:
    /// either it was asked for, or nothing could be read.
    private var backdrop: Wallpaper? {
        settings.backdrop == .solidGrey ? nil : wallpaper
    }

    private func configureLitter() {
        litter.pawsEnabled = settings.pawsEnabled
        litter.scratchEnabled = settings.scratchEnabled
        litter.unit = tuning.unit
        // Dark marks vanish on a dark backdrop and vice versa, so the ink takes the
        // opposite end from whatever the floor turns out to be.
        let floor = backdrop.map { $0.brightness(in: bounds) } ?? CGFloat(settings.background)
        litter.ink = NSColor(calibratedWhite: floor < 0.5 ? 0.9 : 0.1, alpha: 1)
    }
}
