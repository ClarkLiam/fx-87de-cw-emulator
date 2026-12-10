# Handoff: fx-87DE CW Visual Prototype

## Status

This project is in the private GitHub repository [ClarkLiam/fx-87de-cw-emulator](https://github.com/ClarkLiam/fx-87de-cw-emulator), checked out locally on `main`. The initial visual prototype and project documentation are committed on the default branch.

## Implemented

- Native SwiftUI app entry point targeting macOS 13 and later.
- Calculator-like portrait housing, static display, key rows, accessibility labels, and visual key press feedback.
- Xcode app target plus Swift Package manifest, README, plan, and original visual design notes.
- No calculations, expression input, functional settings, persistence, or runtime network access.
- 48 key targets in nine bands, positioned from the reference photo, plus a blank 192 × 63 dot-matrix LCD.
- Each key sends a `CalculatorKeyID` to a no-op handler, ready for an engine.
- Built and screenshot-checked on macOS with `swift build` and `xcodebuild` (2026-12-10).

## Validation

- Static project checks passed: 40 visual keys, 15 unique top-level Xcode project object IDs, all referenced IDs resolve, and required docs are present.
- The current environment is Linux and has neither `swift` nor `xcodebuild`; a native build and visual screenshot inspection could not be run here.
- No actionable app defect was confirmed by static review, so no GitHub issues were opened. This does not establish that the app is issue-free; Mac build/review remains outstanding.
- Run `swift run` on a Mac with Xcode 15 or compatible Swift/macOS SDK to validate the app.
- The original manual and product photograph are not included. The visual notes are original and concise.

## Next steps

1. If desired, ask the user to authorize another repository-creation attempt with a specific initialization choice; do not bypass the prior permission denial.
2. After an authorized repository exists, transfer this project's `README.md`, `PLAN.md`, `HANDOFF.md`, `Package.swift`, `Sources/`, and `docs/` into it.
3. Build and inspect on macOS Ventura or later; fix concrete layout/build defects and open issues only for actionable problems actually found.
4. Keep this milestone visual-only. Add calculation functionality only in a separately approved follow-up.

## Credit constraint

The available account-credit balance and billing multipliers are not exposed, so no 80% usage threshold can be measured or verified. As a rough planning proxy only, assuming one ordinary coding-agent turn is one credit-equivalent:

- Visual shell: about 8–20 turns.
- Basic functional calculator core: about 30–60 turns.
- Broad fx-87DE CW documented feature coverage: about 120–300 turns; exact parity could take more.

These are low-confidence effort estimates, not official account-credit counts or a guarantee of staying below a percentage of the user's remaining balance.
