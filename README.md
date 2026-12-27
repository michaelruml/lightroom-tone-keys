# Tone Keys for Lightroom Classic (Mac)

Hold a key and press ↑ or ↓ to move a Basic panel slider, like in
[DumbConvert](https://github.com/jiijii0/dumbconvert). Works in the Develop module.

| Hold | Slider | Step | With Shift |
|---|---|---|---|
| Q | Exposure | 0.10 | 0.40 |
| W | Contrast | 5 | 20 |
| E | Temp | 100 K (JPEG: 5) | 400 K (JPEG: 20) |
| R | Tint | 2 | 8 |
| A | Highlights | 5 | 20 |
| S | Shadows | 5 | 20 |
| D | Whites | 5 | 20 |
| F | Blacks | 5 | 20 |

A quick tap (under 0.4 s) still does what the key normally does in Lightroom.
Releasing the letter closes the history step, so one hold is one Undo.

## Install

1. Run `./build.sh`. It needs Apple's command line tools (`xcode-select --install`).
2. Copy `ToneKeys.lrplugin` to `~/Library/Application Support/Adobe/Lightroom/Modules/` and restart Lightroom.
3. Allow **Tone Keys** in System Settings → Privacy & Security → Accessibility.

To remove it, quit Lightroom and delete that copy, then `~/Library/Application Support/Tone Keys`.

## How it works

Lightroom plugins cannot see held keys. A small menu bar app inside the plugin watches them and sends slider
steps to the plugin over two local ports (54801, 54802). It starts and quits with Lightroom, acts only while
Lightroom is in front in Develop, ignores text fields and dialogs, and never stores or sends what you type.

## Change keys or steps

Menu bar icon → Edit Keys and Steps…, save, then Reload Keys and Steps. Keys are named by their position on a US
keyboard. A negative step reverses the arrows.

## Build and test

`./build.sh` rebuilds the app. A rebuilt app counts as a new one for macOS, so remove and re-add it under
Accessibility. Key logic tests:

    swiftc tests/main.swift app/KeyLogic.swift app/Settings.swift -o /tmp/tonekeys-tests && /tmp/tonekeys-tests

## Security

Accessibility permission lets an app see and change key presses, so read `app/main.swift` if you want to know exactly
what it does with them. The local connection has no password: another program on the same Mac could move the eight
sliders through it, but nothing else.

## Credits and licence

The hold-a-key workflow comes from [DumbConvert](https://github.com/jiijii0/dumbconvert). The way the plugin and app
connect follows the approach of [MIDI2LR](https://github.com/rsjaffe/MIDI2LR).

Licensed under the [GNU GPL v3](LICENSE).
