# fx-87DE CW Visual Prototype

A native SwiftUI macOS visual prototype inspired by the layout of the fx-87DE CW scientific calculator. This first increment is **visual only**: key presses animate, but the keys do not perform calculations or change the display.

## Requirements

- macOS 13 (Ventura) or later
- Xcode 15 or a compatible Swift toolchain with the macOS SDK

## Build and run

Open `Fx87DECWEmulator.xcodeproj` in Xcode, select the `Fx87DECWEmulator` scheme, and run it. To run the same SwiftUI executable from a Mac terminal:

```sh
swift run
```

The Xcode target builds a normal macOS `.app`. The app is self-contained and does not make network requests. There is no calculation backend, settings engine, or persistence yet. The keypad follows the real fx-87DE CW layout (48 key targets) and the display is a blank 192 × 63 dot matrix.

## Scope and design notes

The SwiftUI interface draws the housing, screen, and keys with native shapes and text. It does not bundle the supplied reference image or reproduce the supplied manual. See [`docs/visual-design-spec.md`](docs/visual-design-spec.md) for the original visual notes and [`HANDOFF.md`](HANDOFF.md) for project status and next steps.

This is an independent visual prototype, not an official Casio product and not an exact functional emulator.

The reference hardware and display acceptance target is recorded in [`docs/hardware-layout-target.md`](docs/hardware-layout-target.md). The planned UI-to-engine boundary is documented in [`docs/frontend-backend-contract.md`](docs/frontend-backend-contract.md).

## App icon

The macOS target uses original, logo-free calculator artwork in `Sources/Fx87DECWEmulator/Assets.xcassets`. Regenerate the icon sizes with:

```sh
python3 Scripts/generate_app_icon.py
```
