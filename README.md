# NecoSaver

A macOS screen saver starring the cat from
[Neco](https://github.com/winebarrel/Neco): it trots to a random spot on the
screen, and once there runs the original oneko idle chain — sit, groom at a wall,
paw, scratch behind the ear, yawn, curl up to sleep — until the next destination
pulls it away again. It leaves paw prints and scratch marks behind as it goes.

The desktop pet chases your mouse cursor; a screen saver cannot, since moving the
mouse dismisses it. So the cat runs Neco's wander mode the whole time, chasing a
random point instead of the pointer.

## Options

| Option | Default | Range | |
| --- | --- | --- | --- |
| Cats | 1 | 1–8 | Cats on screen. Each one wanders on its own. |
| Size | 64 pt | 32–192 pt | Sprite scale. The oneko bitmaps are 32×32, so 64 pt is the 2× cat Neco itself draws. Walking speed and the size of the mess scale with it. |
| Speed | 1.00× | 0.2–3.0 | |
| Picture | on, your wallpaper | | The picture the cats walk on, by path. Type one, or press `Choose…`. Turn it off, or empty the field, for the grey. |
| Grey level | 0% | 0–100% | The colour behind the cats when no picture is drawn, either by choice or because the path could not be read. |
| Paw prints | on | | Dropped while running; fade out after 12 s. |
| Scratch marks | on | | Dropped while the cat works its claws; fade out after 20 s. |

The picture starts out as whatever the desktop's wallpaper is on first run, and is
an ordinary saved setting from then on: changing your wallpaper later leaves the
saver alone. When the two happen to be the same file the desktop's own layout
applies — Fill Screen, Fit to Screen, Stretch or Centre, fill colour and all — and
any other picture is laid out as Fill Screen.

Paw prints and scratch marks are inked light or dark against whatever the backdrop
turns out to be, so they stay visible over a black screen and a bright picture
alike.

### Dynamic and video wallpapers

The path is seeded from `NSWorkspace.desktopImageURL(for:)`, which predates
WallpaperKit and only knows about still pictures. With a dynamic or video wallpaper
set — anything from the `com.apple.NeptuneOneExtension` provider — it answers with
a placeholder, `/System/Library/CoreServices/DefaultDesktop.heic`, and no layout
options. No public API reports those wallpapers, so if the field starts out naming
that file, point it at a picture you actually want.

### Not the live desktop

This is the wallpaper *picture*. A screen saver is a window covering the screen at
`CGShieldingWindowLevel()`, so nothing below it can show through: windows, icons
and the menu bar are not part of it, and no amount of transparency changes that.

Settings are stored per user through `ScreenSaverDefaults` under
`jp.winebarrel.NecoSaver`.

## Install

```sh
make install
```

macOS caches the loaded bundle, so after replacing an installed copy:

```sh
killall legacyScreenSaver
```

then reopen System Settings.

### Known issue: the Options button does nothing

On macOS 26 the Options button stops responding, reliably if you switch the screen
saver away and back. Nothing appears, and nothing is logged.

This is a bug in the host, not in the saver. System Settings spawns duplicate
`legacyScreenSaver` instances and loses track of them, so the configure sheet is
handed over, attached and ordered in — against a remote view window that is no
longer on screen. Traced from inside the bundle, the sheet reports
`isVisible == true` with a live `sheetParent`, while `occlusionState` never gains
`.visible`: attached to a ghost, and never drawn.

Apple has it as FB19201567, along with FB19204084 for the `ScreenSaverView`
instances that pile up alongside; neither is fixed as of 26.1b3. See
[macOS 26 Tahoe Screen Saver issues](https://developer.apple.com/forums/thread/787444).

Until it is fixed, restart the host:

```sh
killall legacyScreenSaver
```

then quit System Settings and open it again.

## Development

`make preview` builds and runs `NecoSaverPreview`, a small host app that puts the
real `NecoSaverView` in an ordinary window — running it proves the view is
constructible outside System Settings, which is otherwise only visible as an empty
preview after installing. It also renders offscreen:

```sh
NecoSaverPreview                              # live window
NecoSaverPreview --options                    # live window + Options sheet
NecoSaverPreview --snapshot out.png           # render frames, write a PNG
NecoSaverPreview --snapshot out.png --frames 900 --size 1920x1080
NecoSaverPreview --snapshot out.png --preview # as the System Settings thumbnail
NecoSaverPreview --snapshot out.png --cats 5  # override the saved cat count
NecoSaverPreview --snapshot out.png --speed 4 # override the saved speed
NecoSaverPreview --snapshot out.png --picture pic.png # override the backdrop
NecoSaverPreview --snapshot out.png --grey    # ... or leave the grey showing
NecoSaverPreview --snapshot out.png --options # render the Options sheet instead
```

The saver itself cannot be run from Xcode: attach to the `legacyScreenSaver`
process instead (Debug > Attach to Process).

`make release` signs with Developer ID, notarizes and staples, then writes a zip
and its checksum to `dist/`.

## Sprites & license

NecoSaver's own code is released under **CC0** (see `LICENSE`).

The cat sprites are the **public-domain oneko `neko` bitmaps**, converted from XBM
to embedded data in `Sources/Sprites.swift`, and copied unchanged from Neco. The
cat has a history worth keeping:

- The cat was drawn by **Juan Gotoh (後藤寿庵)** for *neko DA*, a Macintosh desk
  accessory. The design is his original.
- **Masayuki Koba (古場正行)** turned it into the bitmaps for the X11 program
  *xneko* (1990).
- **Tatsuya Kato** derived *oneko* from xneko, reusing its cat bitmaps almost
  unchanged.

Gotoh, Koba, and Kato each confirmed the artwork and program are free to use,
modify, and redistribute; oneko / xneko are treated as public domain by Debian,
the FSF, and Fedora.

- Provenance: <https://www.3bit.co.jp/~sasaki/oneko/COPYRIGHTS>.
- Bitmap source: <http://www.daidouji.com/oneko/> (oneko-1.2.sakura.5, `bitmaps/neko/`).
