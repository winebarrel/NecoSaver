import Foundation
import ScreenSaver

/// User-tunable parameters, persisted through `ScreenSaverDefaults`.
///
/// A screen saver bundle is loaded by several different host applications
/// (System Settings, `legacyScreenSaver`, ...), so `UserDefaults.standard`
/// would resolve to a different domain depending on who loaded us.
/// `ScreenSaverDefaults` pins the domain to our bundle identifier instead.
struct NecoSaverSettings: Equatable {
    /// Must match `CFBundleIdentifier` in `Sources/Info.plist`.
    static let moduleName = "jp.winebarrel.NecoSaver"

    var catCount: Int
    /// Sprite scale. The oneko bitmaps are 32x32, so 2.0 draws a 64pt cat — the
    /// size Neco itself uses.
    var size: Double
    var speed: Double
    /// Draw `picturePath` behind the cats rather than the plain black.
    var pictureEnabled: Bool
    /// The picture to draw. Seeded once with the desktop's wallpaper (see
    /// `seedPicturePath`), an ordinary saved value from then on; empty, or naming
    /// a file that cannot be read, leaves the black showing.
    var picturePath: String
    /// The permission the file panel handed over for `picturePath`, kept as a
    /// bookmark. Documents, Desktop and Downloads are closed to a screen saver
    /// otherwise: a path alone is refused there however the file was chosen, and
    /// this is what reopens it.
    var pictureBookmark: Data?
    var pawsEnabled: Bool
    var scratchEnabled: Bool

    static let standard = NecoSaverSettings(
        catCount: 1,
        size: 2.0,
        speed: 1.0,
        pictureEnabled: true,
        picturePath: "",
        pictureBookmark: nil,
        pawsEnabled: true,
        scratchEnabled: true
    )

    static let catCountRange = 1 ... 8
    static let sizeRange = 1.0 ... 6.0
    static let speedRange = 0.2 ... 3.0

    private enum Key {
        static let catCount = "catCount"
        static let size = "size"
        static let speed = "speed"
        static let pictureEnabled = "pictureEnabled"
        static let picturePath = "picturePath"
        static let pictureBookmark = "pictureBookmark"
        static let pawsEnabled = "pawsEnabled"
        static let scratchEnabled = "scratchEnabled"
    }

    private static var store: ScreenSaverDefaults? {
        let defaults = ScreenSaverDefaults(forModuleWithName: moduleName)
        defaults?.register(defaults: [
            Key.catCount: standard.catCount,
            Key.size: standard.size,
            Key.speed: standard.speed,
            Key.pictureEnabled: standard.pictureEnabled,
            Key.picturePath: standard.picturePath,
            Key.pawsEnabled: standard.pawsEnabled,
            Key.scratchEnabled: standard.scratchEnabled,
        ])
        return defaults
    }

    /// Reads the saved settings, clamping every value so that a hand-edited
    /// preference file can never produce an invisible or motionless cat.
    static func load() -> NecoSaverSettings {
        guard let store else { return standard }
        return NecoSaverSettings(
            catCount: catCountRange.clamping(store.integer(forKey: Key.catCount)),
            size: sizeRange.clamping(store.double(forKey: Key.size)),
            speed: speedRange.clamping(store.double(forKey: Key.speed)),
            pictureEnabled: store.bool(forKey: Key.pictureEnabled),
            picturePath: store.string(forKey: Key.picturePath) ?? standard.picturePath,
            pictureBookmark: store.data(forKey: Key.pictureBookmark),
            pawsEnabled: store.bool(forKey: Key.pawsEnabled),
            scratchEnabled: store.bool(forKey: Key.scratchEnabled)
        )
    }

    /// Trimmed for the System Settings thumbnail, which is only a couple of hundred
    /// points wide — a 64pt cat fills a third of it, and a crowd has nowhere to run.
    var previewAdjusted: NecoSaverSettings {
        var adjusted = self
        adjusted.size = min(size, 1.0)
        adjusted.catCount = min(catCount, 2)
        return adjusted
    }

    /// Fills in the picture on first run, when nothing has been chosen yet: the
    /// desktop's own wallpaper stands in, and is written down. From then on it is
    /// an ordinary saved value — changing the wallpaper later leaves the backdrop
    /// alone, and clearing the field leaves the black.
    mutating func seedPicturePath(with path: String) {
        guard picturePath.isEmpty, !path.isEmpty, let store = Self.store else { return }
        picturePath = path
        store.set(path, forKey: Key.picturePath)
        store.synchronize()
    }

    func save() {
        guard let store = Self.store else { return }
        store.set(catCount, forKey: Key.catCount)
        store.set(size, forKey: Key.size)
        store.set(speed, forKey: Key.speed)
        store.set(pictureEnabled, forKey: Key.pictureEnabled)
        store.set(picturePath, forKey: Key.picturePath)
        if let pictureBookmark {
            store.set(pictureBookmark, forKey: Key.pictureBookmark)
        } else {
            store.removeObject(forKey: Key.pictureBookmark)
        }
        store.set(pawsEnabled, forKey: Key.pawsEnabled)
        store.set(scratchEnabled, forKey: Key.scratchEnabled)
        store.synchronize()
    }
}

private extension ClosedRange where Bound: Comparable {
    func clamping(_ value: Bound) -> Bound {
        Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}
