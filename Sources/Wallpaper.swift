import AppKit

/// The picture behind the cats, laid out to fill the view.
///
/// `.saver` bundles run inside the sandbox of `legacyScreenSaver.appex`, whose
/// read-only exception for `/` opens most of the disk to a bare path. It does not
/// open Documents, Desktop or Downloads: those sit behind a consent macOS will
/// never ask a screen saver for, and a read there is refused outright — silently,
/// as a nil image. Reaching them takes the permission the file panel grants when
/// the user picks the file, kept as a bookmark and reopened through it.
///
/// Everything here degrades to `nil` rather than throwing — a path can name a
/// file that has moved, or a video, or one of those folders — and the engine
/// falls back to plain black.
@MainActor
struct Wallpaper {
    private let image: NSImage
    private let scaling: NSImageScaling
    private let allowsClipping: Bool
    private let fillColor: NSColor

    /// The picture the settings ask for, or nil to leave the black showing.
    static func matching(_ settings: NecoSaverSettings, on screen: NSScreen?) -> Wallpaper? {
        guard settings.pictureEnabled else { return nil }
        return picture(atPath: settings.picturePath, bookmark: settings.pictureBookmark, on: screen)
    }

    /// Loads the picture at `path`.
    ///
    /// Laid out as Fill Screen, except when it happens to be the very picture the
    /// desktop is showing — then the desktop's own scaling, clipping and fill
    /// colour apply, and the backdrop matches what was on screen a moment earlier.
    /// That is the usual case, since the path is seeded with the wallpaper.
    static func picture(atPath path: String, bookmark: Data?, on screen: NSScreen?) -> Wallpaper? {
        guard !path.isEmpty else { return nil }

        // The bookmark first: it carries the permission the file panel granted,
        // and that is the only way into Documents, Desktop and Downloads. A bare
        // path reaches everywhere else — a picture seeded from the wallpaper, or
        // one typed into the field — so it stands in when there is no bookmark,
        // or when the bookmark no longer resolves.
        if let bookmark, let url = url(from: bookmark) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            if let wallpaper = read(url, on: screen) {
                return wallpaper
            }
        }
        return read(URL(fileURLWithPath: path), on: screen)
    }

    /// A bookmark for a picture the user just chose, for `NecoSaverSettings` to
    /// keep. Security-scoped where the host is sandboxed enough to make one — the
    /// preview app is not — and a plain bookmark otherwise.
    static func bookmark(for url: URL) -> Data? {
        if let scoped = try? url.bookmarkData(options: .withSecurityScope) {
            return scoped
        }
        return try? url.bookmarkData()
    }

    /// Resolves a bookmark of either flavour, ignoring staleness: a stale bookmark
    /// still names the file, and this side only ever reads.
    private static func url(from bookmark: Data) -> URL? {
        var stale = false
        let scoped = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope,
                              relativeTo: nil, bookmarkDataIsStale: &stale)
        return scoped ?? (try? URL(resolvingBookmarkData: bookmark, relativeTo: nil, bookmarkDataIsStale: &stale))
    }

    /// Reads the whole file rather than handing the URL to `NSImage`, which may
    /// defer the read — and by then the security scope is closed again.
    private static func read(_ url: URL, on screen: NSScreen?) -> Wallpaper? {
        guard let data = try? Data(contentsOf: url), let image = NSImage(data: data) else { return nil }

        let options = desktopOptions(for: url, on: screen)
        let raw = options[.imageScaling] as? UInt ?? UInt(NSImageScaling.scaleProportionallyUpOrDown.rawValue)
        return Wallpaper(
            image: image,
            scaling: NSImageScaling(rawValue: raw) ?? .scaleProportionallyUpOrDown,
            allowsClipping: options[.allowClipping] as? Bool ?? true,
            fillColor: options[.fillColor] as? NSColor ?? .black
        )
    }

    /// The path of the wallpaper on `screen`, or on the main display when the
    /// caller has no window to ask. Used to seed the setting and to fill the
    /// Options sheet's field.
    ///
    /// `NSWorkspace`'s wallpaper API predates WallpaperKit and only reports still
    /// pictures. With a dynamic or video wallpaper set it hands back a placeholder
    /// (`/System/Library/CoreServices/DefaultDesktop.heic`), which is a picture the
    /// user never chose — hence a field they can correct.
    static func desktopPicturePath(for screen: NSScreen?) -> String? {
        guard let screen = screen ?? NSScreen.main else { return nil }
        return NSWorkspace.shared.desktopImageURL(for: screen)?.path
    }

    /// How the desktop lays `url` out, when `url` is what the desktop is showing.
    private static func desktopOptions(
        for url: URL, on screen: NSScreen?
    ) -> [NSWorkspace.DesktopImageOptionKey: Any] {
        guard let screen = screen ?? NSScreen.main,
              let current = NSWorkspace.shared.desktopImageURL(for: screen),
              current.standardizedFileURL == url.standardizedFileURL else { return [:] }
        return NSWorkspace.shared.desktopImageOptions(for: screen) ?? [:]
    }

    func draw(in rect: CGRect, context: CGContext) {
        // Painted first either way: in Fit and Center the picture leaves a margin,
        // and this is the colour the desktop shows there.
        context.setFillColor(fillColor.cgColor)
        context.fill(rect)

        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: rect)
        context.interpolationQuality = .high
        context.draw(cgImage, in: destination(for: cgImage, in: rect))
    }

    /// Where the picture lands, following the display's own scaling mode.
    private func destination(for cgImage: CGImage, in rect: CGRect) -> CGRect {
        let natural = CGSize(width: cgImage.width, height: cgImage.height)
        guard natural.width > 0, natural.height > 0 else { return rect }

        let size: CGSize
        switch scaling {
        case .scaleAxesIndependently: // Stretch to Fill Screen
            size = rect.size
        case .scaleNone: // Center
            size = natural
        default: // Fill Screen (clipping) or Fit to Screen
            var factor = allowsClipping
                ? max(rect.width / natural.width, rect.height / natural.height)
                : min(rect.width / natural.width, rect.height / natural.height)
            if scaling == .scaleProportionallyDown {
                factor = min(factor, 1) // shrink an oversized picture, never enlarge
            }
            size = CGSize(width: natural.width * factor, height: natural.height * factor)
        }

        return CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                      width: size.width, height: size.height)
    }

    /// Mean brightness of the backdrop as it would appear in `rect`, 0 ... 1.
    ///
    /// Rendered rather than estimated from the picture alone, so a letterboxed
    /// picture's fill colour counts for as much of the answer as it does of the
    /// screen. The engine uses it to pick a litter ink that stays visible.
    func brightness(in rect: CGRect) -> CGFloat {
        guard rect.width > 0, rect.height > 0 else { return 0 }
        let width = 16
        let height = max(1, Int((CGFloat(width) * rect.height / rect.width).rounded()))
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ),
            let pixels = context.data else { return 0 }

        // Map rect onto the thumbnail: translate first, then scale.
        context.scaleBy(x: CGFloat(width) / rect.width, y: CGFloat(height) / rect.height)
        context.translateBy(x: -rect.minX, y: -rect.minY)
        draw(in: rect, context: context)

        let bytes = pixels.bindMemory(to: UInt8.self, capacity: width * height * 4)
        var total = 0.0
        for i in 0 ..< (width * height) {
            let o = i * 4
            // Rec. 601 luma, the same weighting NSColor.brightnessComponent uses.
            total += 0.299 * Double(bytes[o]) + 0.587 * Double(bytes[o + 1]) + 0.114 * Double(bytes[o + 2])
        }
        return CGFloat(total / Double(width * height) / 255.0)
    }
}
