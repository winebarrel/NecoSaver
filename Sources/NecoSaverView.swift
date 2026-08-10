import ScreenSaver

/// The screen saver's principal class.
///
/// `@objc(NecoSaverView)` strips the Swift module prefix so the name matches
/// `NSPrincipalClass` in `Sources/Info.plist`; without it the host process looks up
/// `NecoSaver.NecoSaverView` and finds nothing.
@objc(NecoSaverView)
final class NecoSaverView: ScreenSaverView {
    private let engine: NecoSaverEngine
    /// Held strongly: the host releases its reference once the sheet is up, and a
    /// deallocated controller takes the sheet's targets with it.
    private var sheetController: ConfigureSheetController?

    override init?(frame: NSRect, isPreview: Bool) {
        // Seeding the picture wants a screen, and there is no window yet; the main
        // display stands in until startAnimation, which is where the real one shows
        // up. Preview thumbnails never get further than this.
        engine = NecoSaverEngine(settings: Self.settings(isPreview: isPreview, on: nil))
        super.init(frame: frame, isPreview: isPreview)
        // The oneko idle chain counts in 60fps ticks, so ask for that rate.
        animationTimeInterval = 1.0 / 60.0
        engine.reset(bounds: bounds)
        loadWallpaper()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isOpaque: Bool {
        true
    }

    override func startAnimation() {
        super.startAnimation()
        // Picks up any change made through the configuration sheet. By now the view
        // is in a window, so the display it actually covers is the one whose
        // wallpaper seeds an unset picture.
        engine.apply(settings())
        loadWallpaper()
    }

    override func animateOneFrame() {
        super.animateOneFrame()
        engine.step()
        setNeedsDisplay(bounds)
    }

    override func draw(_: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        engine.draw(in: bounds, context: context)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        engine.resize(to: bounds)
    }

    override var hasConfigureSheet: Bool {
        true
    }

    override var configureSheet: NSWindow? {
        let controller = ConfigureSheetController { [weak self] saved in
            guard let self else { return }
            if saved {
                engine.apply(settings())
                loadWallpaper()
            }
            sheetController = nil
        }
        sheetController = controller
        return controller.window
    }

    /// Reads a picture only when one is going to be drawn — decoding one costs
    /// several megabytes that a black backdrop has no use for.
    private func loadWallpaper() {
        engine.wallpaper = Wallpaper.matching(engine.settings, on: window?.screen)
    }

    private func settings() -> NecoSaverSettings {
        Self.settings(isPreview: isPreview, on: window?.screen)
    }

    private static func settings(isPreview: Bool, on screen: NSScreen?) -> NecoSaverSettings {
        var settings = NecoSaverSettings.load()
        settings.seedPicturePath(with: Wallpaper.desktopPicturePath(for: screen) ?? "")
        return isPreview ? settings.previewAdjusted : settings
    }
}
