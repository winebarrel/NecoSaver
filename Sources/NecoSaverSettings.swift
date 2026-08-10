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

    /// What the cats walk on.
    enum Backdrop: Int, CaseIterable {
        case solidGrey = 0
        /// The display's own wallpaper, as reported by `NSWorkspace`. That API
        /// predates WallpaperKit and only knows about still pictures: with a
        /// dynamic or video wallpaper set it answers with a placeholder, which is
        /// why `customPicture` exists.
        case desktopPicture = 1
        case customPicture = 2

        var title: String {
            switch self {
            case .solidGrey: "Solid grey"
            case .desktopPicture: "Desktop picture"
            case .customPicture: "Custom picture…"
            }
        }
    }

    var catCount: Int
    /// Sprite scale. The oneko bitmaps are 32x32, so 2.0 draws a 64pt cat — the
    /// size Neco itself uses.
    var size: Double
    var speed: Double
    /// Background grey level, 0 = black ... 1 = white. The cat is black ink on a
    /// white body, so it reads at either end; the litter marks flip to suit. Used
    /// whenever no picture is drawn, either by choice or because none could be read.
    var background: Double
    var backdrop: Backdrop
    /// Bookmark to the picture chosen through the Options sheet. A bookmark rather
    /// than a path so that renaming or moving the file does not break the backdrop.
    var customPicture: Data?
    var pawsEnabled: Bool
    var scratchEnabled: Bool

    static let standard = NecoSaverSettings(
        catCount: 1,
        size: 2.0,
        speed: 1.0,
        background: 0.0,
        backdrop: .desktopPicture,
        customPicture: nil,
        pawsEnabled: true,
        scratchEnabled: true
    )

    static let catCountRange = 1 ... 8
    static let sizeRange = 1.0 ... 6.0
    static let speedRange = 0.2 ... 3.0
    static let backgroundRange = 0.0 ... 1.0

    private enum Key {
        static let catCount = "catCount"
        static let size = "size"
        static let speed = "speed"
        static let background = "background"
        static let backdrop = "backdrop"
        static let customPicture = "customPicture"
        static let pawsEnabled = "pawsEnabled"
        static let scratchEnabled = "scratchEnabled"
    }

    private static var store: ScreenSaverDefaults? {
        let defaults = ScreenSaverDefaults(forModuleWithName: moduleName)
        defaults?.register(defaults: [
            Key.catCount: standard.catCount,
            Key.size: standard.size,
            Key.speed: standard.speed,
            Key.background: standard.background,
            Key.backdrop: standard.backdrop.rawValue,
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
            background: backgroundRange.clamping(store.double(forKey: Key.background)),
            backdrop: Backdrop(rawValue: store.integer(forKey: Key.backdrop)) ?? standard.backdrop,
            customPicture: store.data(forKey: Key.customPicture),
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

    func save() {
        guard let store = Self.store else { return }
        store.set(catCount, forKey: Key.catCount)
        store.set(size, forKey: Key.size)
        store.set(speed, forKey: Key.speed)
        store.set(background, forKey: Key.background)
        store.set(backdrop.rawValue, forKey: Key.backdrop)
        if let customPicture {
            store.set(customPicture, forKey: Key.customPicture)
        } else {
            store.removeObject(forKey: Key.customPicture)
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
