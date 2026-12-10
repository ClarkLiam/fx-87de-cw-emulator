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

The Xcode target builds a normal macOS `.app`. The app is self-contained and does not make network requests. There is no calculation backend, settings engine, or persistence yet.

## Scope and design notes

The SwiftUI interface draws the housing, screen, and keys with native shapes and text. It does not bundle the supplied reference image or reproduce the supplied manual. See [`docs/visual-design-spec.md`](docs/visual-design-spec.md) for the original visual notes and [`HANDOFF.md`](HANDOFF.md) for project status and next steps.

This is an independent visual prototype, not an official Casio product and not an exact functional emulator.
