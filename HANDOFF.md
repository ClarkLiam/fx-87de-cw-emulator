# Handoff: fx-87DE CW Emulator

## Status (2026-12-10)

- Layout is 1:1 with the real calculator (48 keys, 192 × 63 LCD). Committed and pushed as f4cf806.
- The engine covers all seven apps and the calculator-wide menus. See the README for the feature list.
- `swift build`, `swift test` (53 tests) and `xcodebuild` all pass.

## Models and key bindings (2026-12-11)

- `CalculatorModel` (fx-87DE CW, fx-87DE X) is switched from the toolbar, the Calculator menu or ⌘1/⌘2. `AppState` owns one `CalculatorController` per model, plus the `KeyBindingStore`.
- Faces: `UI/FX87DECWFace.swift`, `UI/FX87DEXFace.swift`. Shared keycaps, LCD and palette are in `UI/CalculatorParts.swift`. `KeySpec.id` is a string identifier: `CalculatorKeyID.identifier` for the CW and `FX87DEXKeyID.rawValue` for the X.
- The fx-87DE X runs on the CW engine through `FX87DEXAdapter` (`Engine/Models/FX87DEXKeypad.swift`). The adapter keeps the X's own SHIFT/ALPHA layers and turns each X key into a sequence of CW keys. Keys without a CW equivalent are ignored. The X layout was measured from the front photo in the quick guide at haendelgym.de (`Kurzanleitung_FX87DE X.pdf`), because Casio's full fx-87DE X manual wasn't found.
- Key bindings live in `KeyBindings/`: a `KeyTrigger` (a printable key by character, a special key by key code, with optional ⌃/⌥) maps to a list of key identifiers. Bindings are stored per model in UserDefaults (`keyBindings.v1.<model>`). The editor is its own window (`Window` scene, id `keyBindings`). It lists every key of the selected model with its bindings, plus a section for multi-key sequences. ⌘, and ⇧⌘, open it.
- Next for the X: its own MENU screen and modes (Berechnungen, Basis-N, Statistik, Verteilungsfunkt., Tabellenkalkulation, Tabellen, Berechn. prüfen), plus CALC, ENG, M+, CONST and CONV.

## Layout of the engine

See `docs/frontend-backend-contract.md`. Each app is a `Screen` on the core's screen stack. Menus are `MenuScreen`s pushed on top.

Shared components in `Screens/Components.swift`:
- `ParameterScreen`: "label:value" rows with Ausführen.
- `ResultListScreen`.
- `GridLayout`.

## Testing

- `swift test` runs the unit and key-flow tests in `Tests/Fx87DECWEmulatorTests`. `core.type("…")` presses keys by letter code (see `TestSupport.swift`).
- For visual checks, render `core.displayFrame` to a PNG from a throwaway XCTest. Never drive the app with synthetic keystrokes (osascript), because they land in whichever window has focus.
- The Xcode project lists every source file explicitly. After adding or removing a Swift file, update `Fx87DECWEmulator.xcodeproj/project.pbxproj`; generated source IDs use the `5A`/`5B` prefixes.

## Known gaps

- Results are computed in Double precision, so they can differ in the last digits from the real calculator.
- The spreadsheet's total capacity (1700 bytes) is assumed.
- Simulations with Gleiches Erg #1–#3 do not reproduce the real calculator's random sequence.
