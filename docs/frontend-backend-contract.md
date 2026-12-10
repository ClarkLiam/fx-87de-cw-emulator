# Frontend/backend contract

This document defines the boundary for connecting the SwiftUI calculator face to a future calculation engine. The current prototype has no engine: key presses are decorative and the display is not driven by calculation state.

## Ownership

- **SwiftUI frontend:** calculator housing, keys, accessibility, press feedback, and rendering an immutable display frame.
- **Calculator engine:** key semantics, expression entry, calculation, modes/settings, stored values, and production of the next display frame.
- **Application adapter:** owns the engine instance, forwards key events, and publishes the latest display frame to SwiftUI.

The engine should be a pure Swift component with no SwiftUI dependency and no network or persistence requirement. Views should not parse expressions or perform calculations.

## Input flow

1. Each visible key has a stable, model-specific identifier (for example `home`, `shift`, `digit7`, or `cursorLeft`).
2. A key press sends that identifier to the application adapter.
3. The adapter forwards it to the engine as a typed input event.
4. The engine updates its state and returns or publishes a new display frame.

Suggested interface when the calculation engine is introduced:

```swift
enum CalculatorKeyID {
    case on, home, settings, back, shift, variable
    case cursorUp, cursorDown, cursorLeft, cursorRight, confirm
    case digit(Int), decimal, add, subtract, multiply, divide
}

@MainActor
protocol CalculatorEngine: ObservableObject {
    var displayFrame: CalculatorDisplayFrame { get }
    func press(_ key: CalculatorKeyID)
}
```

The identifier list is illustrative, not exhaustive. It must be completed from the fx-87DE CW's physical key map before behavior is connected. Secondary legends such as shift functions should be represented as key-layer metadata, not as extra physical keys.

## Display flow

The LCD renderer accepts an immutable monochrome dot-matrix frame:

- Width: 192 pixels.
- Height: 63 pixels.
- Pixel order: row-major; index `row * 192 + column`.
- Buffer length: exactly `192 * 63` pixels.
- An all-false buffer represents a blank display.

The renderer owns the LCD colors, bezel, and inactive-pixel appearance. The engine owns which pixels are active. Keeping the full display as pixels supports text, fraction layouts, menus, status indicators, selection bands, and cursor shapes without hard-coding calculator screens into SwiftUI.

## Error and lifecycle rules

- Invalid key identifiers should be rejected or surfaced by the engine adapter; they must not silently map to another key.
- Calculation errors are display state, not SwiftUI exceptions. The engine should provide the pixel frame for the calculator's error screen.
- The engine remains local and deterministic. No network request is part of key handling or display updates.
- The adapter publishes a new immutable frame after each accepted input; SwiftUI redraws from that value.

## Current implementation status

The contract is live.

- `Sources/Fx87DECWEmulator/Engine/` holds the engine (pure Swift, Foundation only):
  - `Contract.swift`: `CalculatorKeyID`, `CalculatorDisplayFrame` (pixels + contrast).
  - `CalculatorCore.swift`: global keys, the screen stack, memories, status bar.
  - `Settings.swift`.
  - `Math/`: exact values (`Rational`, `Value`), the expression tree (`MathItem`), the `Evaluator` and the `ResultFormatter`.
  - `Editor/`: `MathEditor` and `ExpressionInput`.
  - `Display/`: pixel fonts, canvas, 2D math layout, QR code.
  - `Screens/`: menus, settings, the HOME screen, the Berechnung app, shared parameter, list and grid components.
  - `Apps/`: Statistik, Verteilung, Tabellenk., Wertetab., Basis-N, Mathebox.
- The adapter is `CalculatorController` (`@MainActor ObservableObject`) in the app file. It forwards each key press to `CalculatorCore.press(_:)` and publishes `displayFrame`. The engine itself is a plain class rather than an `ObservableObject`, so it stays free of SwiftUI and Combine.
- Keys the engine does not handle yet (HOME, SETTINGS, BACK, VARIABLE, FUNCTION, CATALOG, TOOLS, FORMAT, page and up/down cursor keys, and several SHIFT functions) are accepted and ignored.
