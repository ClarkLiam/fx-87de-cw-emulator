# Handoff: fx-87DE CW Emulator

## Status (2026-12-10)

- Layout is 1:1 with the real calculator (48 keys, 192 × 63 LCD). Committed and pushed as f4cf806.
- The engine covers all seven apps and the calculator-wide menus. See the README for the feature list.
- `swift build`, `swift test` (41 tests) and `xcodebuild` all pass.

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
