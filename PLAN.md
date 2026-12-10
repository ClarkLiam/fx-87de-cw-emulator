# Visual Prototype Plan

Repository: [ClarkLiam/fx-87de-cw-emulator](https://github.com/ClarkLiam/fx-87de-cw-emulator) (private).

## Goal

Build a standalone SwiftUI macOS app for Ventura (13.0) or later that visually resembles the fx-87DE CW calculator. This increment is intentionally limited to the visual shell.

## Scope

- Render a dark calculator body, display panel, and key layout inspired by the provided reference.
- Use original SwiftUI shapes and text; no network assets or full manual content.
- Give keys accessible labels and visual pressed feedback.
- Use a static illustrative display.
- Do not implement input, calculations, settings, persistence, or a functional backend.

## Validation and limitations

- Build and run on macOS with Xcode/Swift toolchain.
- Check layout at minimum and default window sizes and verify keys remain decorative.
- The original implementation environment was Linux without Swift or Xcode, so native build validation must be completed on a Mac.
- Open GitHub issues for actionable visual defects discovered during review; do not create speculative issues. No actionable defect has been confirmed by the available static checks.
