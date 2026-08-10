# NecoSaver [![CI](https://github.com/winebarrel/NecoSaver/actions/workflows/ci.yml/badge.svg)](https://github.com/winebarrel/NecoSaver/actions/workflows/ci.yml) [![AI Generated](https://img.shields.io/badge/AI%20Generated-Claude-orange?logo=anthropic)](https://claude.ai/claude-code)

A macOS screen saver starring the cat from
[Neco](https://github.com/winebarrel/Neco): it trots to a random spot on the
screen, and once there runs the original oneko idle chain — sit, groom at a wall,
paw, scratch behind the ear, yawn, curl up to sleep — until the next destination
pulls it away again. It leaves paw prints and scratch marks behind as it goes.

The desktop pet chases your mouse cursor; a screen saver cannot, since moving the
mouse dismisses it. So the cat runs Neco's wander mode the whole time, chasing a
random point instead of the pointer.

![](https://github.com/user-attachments/assets/ab27e87a-fc2c-4747-b431-f88cebb3174f)

## Options

| Option | Default | Range | |
| --- | --- | --- | --- |
| Cats | 1 | 1–8 | Cats on screen. Each one wanders on its own. |
| Size | 64 pt | 32–192 pt | How big the cat is drawn. Walking speed and the size of the mess scale with it. |
| Speed | 1.00× | 0.2–3.0 | |
| Picture | off | | A picture for the cats to walk on. Tick it, then press `Choose…` or type a path. Left off, the screen is plain black. |
| Paw prints | on | | Dropped while running; fade out after 12 s. |
| Scratch marks | on | | Dropped while the cat works its claws; fade out after 20 s. |

Pictures in Documents, Desktop and Downloads are closed to a screen saver unless
you pick them with `Choose…`: choosing a file is what grants access to it, and
that is remembered. A path typed by hand reaches anywhere else.

A picture that happens to be your current wallpaper is laid out the way the
desktop lays it out — Fill Screen, Fit to Screen, Stretch or Centre, fill colour
and all. Anything else is laid out as Fill Screen.

Paw prints and scratch marks are inked light or dark against whatever the backdrop
turns out to be, so they stay visible over a black screen and a bright picture
alike.

Settings are saved per user.

## Known issue: the Options button does nothing

On macOS 26 the Options button stops responding, reliably if you switch the screen
saver away and back. Nothing appears at all.

This is a bug in macOS rather than in the saver: System Settings loses track of
the window the Options sheet belongs to, and the sheet is handed over but never
drawn. Apple has it as FB19201567, along with FB19204084 for the related pile-up
of screen saver instances; neither is fixed as of 26.1b3. See
[macOS 26 Tahoe Screen Saver issues](https://developer.apple.com/forums/thread/787444).

Until it is fixed:

```sh
killall legacyScreenSaver
```

then quit System Settings and open it again.

## Sprites & license

NecoSaver's own code is released under **CC0** (see `LICENSE`).

The cat sprites are the **public-domain oneko `neko` bitmaps**, converted from XBM
and copied unchanged from Neco. The cat has a history worth keeping:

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
