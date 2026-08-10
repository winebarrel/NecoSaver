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
| Backdrop | Desktop picture | | What the cats walk on: a solid grey, the display's own wallpaper, or a picture you pick. |
| Grey level | 0% | 0–100% | Used by the `Solid grey` backdrop, and whenever a picture cannot be read. |
| Paw prints | on | | Dropped while running; fade out after 12 s. |
| Scratch marks | on | | Dropped while the cat works its claws; fade out after 20 s. |

`Desktop picture` follows the layout the desktop itself uses — Fill Screen, Fit to
Screen, Stretch or Centre, fill colour and all. `Custom picture…` opens a file
panel and remembers what you chose, laid out as Fill Screen.

Paw prints and scratch marks are inked light or dark against whatever the backdrop
turns out to be, so they stay visible over a black screen and a bright picture
alike.

### Dynamic and video wallpapers

`Desktop picture` reads `NSWorkspace.desktopImageURL(for:)`, which predates
WallpaperKit and only knows about still pictures. With a dynamic or video wallpaper
set — anything from the `com.apple.NeptuneOneExtension` provider — it answers with
a placeholder (`/System/Library/CoreServices/DefaultDesktop.heic`) and no layout
options, so the saver ends up drawing a picture nobody chose. There is no public
API that reports those wallpapers. Use `Custom picture…` instead.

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
NecoSaverPreview --snapshot out.png --backdrop grey # grey|desktop|custom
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
