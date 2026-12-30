# KOReader ghost touch filter

KOReader user patches for e-readers whose touchscreen reports touches nobody
made ("ghost touches"), so pages keep turning on their own.

**This is a workaround, not a repair.** The patches filter what the touchscreen
reports. They only work inside KOReader, not in the stock Kindle interface.
Clean and dry the screen and its edges first: that alone may solve it. If your
device is under warranty, consider a replacement.

## Pick one version

| | `light/` | `strict/` |
|---|---|---|
| In a book | only long swipes and large L gestures | only long swipes and L gestures |
| Menus and file browser | normal touch, not protected | swipes and L gestures only, **no tapping** |
| Files to install | 1 | 2 (both are required) |

Do not install both versions together.

In both versions tapping and holding do nothing while you read, so looking up
words and highlighting by touch are not available there.

## Install

You need KOReader on a jailbroken Kindle (or another device KOReader runs on).

1. Copy the `.lua` file(s) of one version to `koreader/patches/`.
   Create the folder if it does not exist.
2. Restart KOReader.

**Uninstall:** delete the file(s) over USB or SSH and restart KOReader. Keep one
of these ways in at hand before you try the strict version.

## Gestures

| Gesture | In a book | In menus (strict only) |
|---|---|---|
| Swipe left / right | turn page | move left / right, or change list page |
| Swipe down | top menu (light: start near the top edge) | move selection down |
| Swipe up | bottom menu (strict) | move selection up |
| L: down, then right | - | confirm |
| L: down, then left | back (strict) | back |

In a book, sideways swipes must cover at least half of the screen width.

## How it works

Every contact is tracked separately, so a ghost touch elsewhere on the screen
does not spoil your own swipe. A contact only counts if it is long enough,
reasonably straight (or L-shaped), leaves a dense trail without jumps, and
takes a plausible amount of time. The limits are at the top of each file.

If a ghost touch lands right next to your finger, the controller may merge the
two and the swipe is dropped. Just swipe again.

## Is it really the touchscreen?

On a Kindle, over SSH, look for your touch controller (`goodix` here, the name
differs between models):

```sh
c(){ grep -iE 'goodix|touch|[-_]ts' /proc/interrupts; }; c; sleep 60; c
```

Keep the screen on and do not touch it. If the counter climbs by thousands, the
controller is reporting on its own.

## Block noisy spots (strict only)

1. Rename `2-ghost-touch-gatekeeper.lua` to end in `.disabled`.
2. In `2-dpad-l-gestures.lua` set `DEBUG_LOG = true` and `RAW_SAMPLE_LOGS = 300`.
3. Restart KOReader, open a book and leave the device alone for a few minutes.
4. Look for `Raw sample` lines in `koreader/crash.log`. Divide x by the screen
   width and y by the screen height.
5. Add a small box around each spot to `ZONES` in the gatekeeper file, undo
   steps 1 and 2, and restart.

## Tested

- KOReader v2025.10 and v2026.07 on Linux, with simulated touches and a
  recording of real ghost touches from a Kindle (Goodix controller, 1072 x 1448)
- Installed on that Kindle. Longer use on a device is not confirmed yet, so
  please open an issue and say how it works on yours.

## Credits

The strict version builds on
[koreader-ghost-touch-dpad](https://github.com/Alanrds10/koreader-ghost-touch-dpad)
by Alan Rodrigues. His `2-dpad-l-gestures.lua` is included unchanged and does
the menu navigation, the focus highlight and the L gestures. The gatekeeper in
this repository sits in front of it and adds per-finger tracking and stricter
limits.

The rest was written with the help of AI tools. No warranty: use at your own
risk.

## License

- `strict/2-dpad-l-gestures.lua`: MIT, Copyright (c) 2026 Alan Rodrigues, see
  `strict/LICENSE-2-dpad-l-gestures.txt`
- Everything else: AGPL-3.0, like KOReader, see `LICENSE`
