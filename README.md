# fx-87DE CW Emulator

A native SwiftUI macOS emulator of the Casio fx-87DE CW scientific calculator: the 48-key layout of the real device, a 192 × 63 dot-matrix LCD, and a pure-Swift engine that implements the calculator's apps and menus as described in the German user manual.

## Requirements

- macOS 13 (Ventura) or later
- Xcode 15 or a compatible Swift toolchain with the macOS SDK

## Build and run

Open `Fx87DECWEmulator.xcodeproj` in Xcode, select the `Fx87DECWEmulator` scheme, and run it. To run the same SwiftUI executable from a Mac terminal:

```sh
swift run
```

The Xcode target builds a normal macOS `.app`. The app is self-contained and does not make network requests. The keypad follows the real fx-87DE CW layout (48 key targets) and drives a 192 × 63 dot-matrix display.

## Features

All seven apps of the fx-87DE CW, reached through HOME:

- **Berechnung**: Mathe -> Mathe textbook input and output (fractions, √, powers, log bases, Σ, Π, |x|, recurring decimals), plus the Mathe -> Dezimal, Linear -> Linear and Linear -> Dezimal modes. Exact results as fractions, surds and π multiples. FORMAT (decimal, prime factors, recurring decimals, improper or mixed fractions, ENG, sexagesimal). History (30 entries), Ans, variables A–F, x, y, z, f(x) and g(x), ÷R, Pol/Rec, Verifizieren, scientific constants, unit conversions.
- **Statistik**: 1- and 2-variable data editor (optional Freq column, insert/delete/sort rows), result lists, and seven regression types (y=ax+b, ax²+bx+c, a+b·ln x, a·e^(bx), a·b^x, a·x^b, a+b/x). A Statistik-Rechn. screen uses x̄, σx, Q1, ŷ and the other statistics variables in calculations.
- **Verteilung**: binomial, normal and Poisson densities and cumulative distributions, plus the inverse normal. Data comes from a list of up to 45 values or a single value; parameters are kept between calculations.
- **Tabellenk.**: a 5 × 45 spreadsheet with constants and formulas, relative and `$` absolute references, Min/Max/Mean/Sum over ranges, Zellen-Auswahl, cut/copy and paste, Mit Formel/Wert füllen, Autom. Berechn., Zelle anzeigen, Neu berechnen and verfüg. Speicher.
- **Wertetab.**: tables of f(x) and/or g(x) with a range, a table type (30 or 45 rows), row editing, ± step fill and Verifizieren.
- **Basis-N**: 32-bit integer calculations in decimal, hexadecimal, binary and octal (FORMAT cycles the base). Includes the logic operators Neg, Not, and, or, xor, xnor and the d/h/b/o prefixes.
- **Mathebox**:
  - Würfelwurf and Münzwurf simulations, with list and relative-frequency screens and reproducible results via Gleiches Erg #1–#3.
  - Zahlengerade: up to three (in)equalities on a scrollable number line, with Einstellfenster.
  - Kreis: unit circle, semicircle and clock views with exact trig values.

Calculator-wide features:
- SETTINGS: the full menu tree, including input/output, angle unit, number format, fraction display, contrast, auto power-off and reset.
- CATALOG, TOOLS, VARIABLE and FUNCTION menus.
- A QR code (SHIFT + x on the calculator).
- German error dialogs.
- One-shot SHIFT; SHIFT AC turns the calculator off and ON turns it back on.

### Calculator models

Switch between models from the toolbar, the **Calculator** menu, or with ⌘1 / ⌘2. Each model keeps its own state while the other is shown.

- **fx-87DE CW**: everything described above.
- **fx-87DE X**: its own keypad (SHIFT, ALPHA, MENU/SETUP, diamond cursor pad, OPTN, CALC, …), measured from the front photo in Casio's quick guide. It runs on the CW engine, so calculations work, and so do the X keys that have a CW equivalent: MENU (HOME), SETUP, OPTN (TOOLS), ln, (−), x⁻¹, S⇔D (FORMAT), STO/RECALL (VARIABLE), x³, 10^■, e^■, π, e, ALPHA A–F, x and y, INS and OFF. X-only functions (CALC, Σ, °′″, ENG, M+, CONST, CONV, nPr/nCr, …) don't do anything yet, and the screens are still the CW's.

### Keyboard bindings

The Mac keyboard drives the calculator. The defaults are: digits, `+ - * / ( ) ^ ,`, Return = EXE / =, Backspace = DEL, Esc = AC, arrows, `s c t r l` = sin cos tan √ log, `p` = π, `e` = ×10ˣ, `a` = Ans, `x`, `;` (and `n` = ln on the X).

Open **Calculator > Key Bindings…** (⇧⌘,), the keyboard button in the toolbar, or Settings (⌘,). Any of these opens the Key Bindings window, which lists every key of the selected calculator, with its SHIFT function and the Mac keys bound to it. Click **+** next to a key and press a Mac key to add one; click the **×** on a Mac key to remove it. A calculator key can have several Mac keys, and you can use ⌃ or ⌥ with them. The **Key sequences** section binds one Mac key to several calculator keys, for example SHIFT then 7. Bindings are stored separately for each model, and recording a Mac key that's already in use moves it to the new key. **Restore Defaults** resets the selected model.

While SHIFT is active, pressed either on the calculator or by tapping the Mac ⇧ Shift key on its own, every key that has a SHIFT function shows that function on its face in blue, and the SHIFT key lights up. Holding Shift to type a character (for example `*`) doesn't count as a tap. You can turn the Shift tap off in the Key Bindings window.

Known gaps and approximations:
- Results use Double arithmetic (about 15 digits), not Casio's internal precision; exact forms cover fractions, two-term surds and π multiples.
- The spreadsheet's total capacity (1700 bytes) is an assumption; the manual only gives per-cell byte costs.
- Simulation results for Gleiches Erg #1–#3 are reproducible within the emulator but do not match a real calculator's sequence.

## Tests

```sh
swift test
```

## Scope and design notes

The SwiftUI interface draws the housing, screen, and keys with native shapes and text. The engine (`Sources/Fx87DECWEmulator/Engine/`) is independent of SwiftUI: key events go in, immutable LCD frames come out. See [`docs/visual-design-spec.md`](docs/visual-design-spec.md) for the original visual notes and [`HANDOFF.md`](HANDOFF.md) for project status and next steps.

This is an independent project, not an official Casio product.

The reference hardware and display acceptance target is recorded in [`docs/hardware-layout-target.md`](docs/hardware-layout-target.md). The UI-to-engine boundary is documented in [`docs/frontend-backend-contract.md`](docs/frontend-backend-contract.md).

## App icon

The macOS target uses original, logo-free calculator artwork in `Sources/Fx87DECWEmulator/Assets.xcassets`. Regenerate the icon sizes with:

```sh
python3 Scripts/generate_app_icon.py
```
