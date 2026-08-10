import ScreenSaver

/// The screen saver's principal class.
///
/// `@objc(NecoSaverView)` strips the Swift module prefix so the name matches
/// `NSPrincipalClass` in `Sources/Info.plist`; without it the host process looks up
/// `NecoSaver.NecoSaverView` and finds nothing.
@objc(NecoSaverView)
final class NecoSaverView: ScreenSaverView {
    private let engine: NecoSaverEngine
    /// Built once and kept: the host releases its reference once the sheet is up,
    /// and a deallocated controller takes the sheet's window and targets with it.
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

    /// Hosts read this more than once, and can replace the view between reading it
    /// and presenting it. Building a controller per read would hand back a window
    /// whose only owner was dropped by the very next read — and the sheet then
    /// simply never appears. One controller, kept, re-reading the settings each
    /// time it is handed over.
    override var configureSheet: NSWindow? {
        let controller = sheetController ?? makeSheetController()
        sheetController = controller
        controller.reload()
        return controller.window
    }

    private func makeSheetController() -> ConfigureSheetController {
        ConfigureSheetController { [weak self] saved in
            guard let self, saved else { return }
            engine.apply(settings())
            loadWallpaper()
        }
    }

    /// Reads a picture only when one is going to be drawn — decoding one costs
    /// several megabytes that a grey backdrop has no use for.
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
