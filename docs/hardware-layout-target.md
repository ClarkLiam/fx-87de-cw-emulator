# Hardware layout target

The reference for this project is the fx-87DE CW, not a generic five-column scientific calculator and not the fx-991DE CW's additional hardware. Omit the Casio wordmark; retain only the small model identifier where needed.

## Physical proportions

- Preserve the portrait body proportion of approximately 77 mm wide by 162 mm tall.
- Use a dark charcoal housing with rounded corners, a wide landscape LCD near the top, and compact physical keys below it.
- Render keys as round keycaps, as on the reference photo: small dark navigation keys, light-grey function and number keys, a blue SHIFT key, and a two-part page-scroll rocker.
- Match the German CW legends, including the HOME, SETTINGS, BACK, SHIFT, VARIABLE, FUNCTION, CATALOG, TOOLS, and QR controls. Do not invent an ALPHA key.
- Represent the directional cluster as a cross with up/down/left/right and a center confirm key.
- The key map has 48 key targets in nine horizontal bands (the page-scroll rocker counts as two targets: page up and page down). Shift legends are blue secondary markings above the left of a keycap, not additional keys.
- Bands: (1–2) ON, HOME, SETTINGS, BACK, cursor cross with OK, page rocker; (3) SHIFT, VARIABLE, FUNCTION, CATALOG, TOOLS; (4) 𝑥, fraction, √, power, x², log base; (5) Ans, sin, cos, tan, (, ); (6–9) 7 8 9 ⌫ AC · 4 5 6 × ÷ · 1 2 3 + − · 0 , ×10ˣ FORMAT EXE.
- Key positions are measured from `files/images.jpeg` in a 199 × 413 unit layout space (`Layout` in the source) and scaled uniformly to the window.

## LCD

- Model the monochrome dot matrix at 192 columns by 63 rows.
- Keep the initial frame blank. Do not show demo numbers, sample tables, status indicators, or selection bands.
- Draw inactive LCD dots subtly so the matrix structure is visible while blank; active pixels will later be supplied by the calculation engine.
- Preserve the display's landscape ratio and allow the backing pixels to form text, menus, fractions, indicators, and selection marks without changing the view hierarchy.

## App icon

The icon is original, logo-free artwork: a generic calculator silhouette, blank pixel display, and keypad. Raster sizes are generated from `Scripts/generate_app_icon.py` and live in the `AppIcon.appiconset`.

## Implementation status

The SwiftUI view implements this target: 48 key targets in nine bands, measured from the reference photo, and a blank 192 × 63 dot-matrix LCD. The Casio and CLASSWIZ wordmarks are omitted. Shift legends that could not be read from the low-resolution photo (for example above 9, ×, ÷, + and FORMAT) are left off rather than guessed.
