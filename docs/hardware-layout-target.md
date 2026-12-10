# Hardware layout target

The reference for this project is the fx-87DE CW, not a generic five-column scientific calculator and not the fx-991DE CW's additional hardware. Omit the Casio wordmark; retain only the small model identifier where needed.

## Physical proportions

- Preserve the portrait body proportion of approximately 77 mm wide by 162 mm tall.
- Use a dark charcoal housing with rounded corners, a wide landscape LCD near the top, and compact physical keys below it.
- Render keys as rounded rectangular keycaps, not circles.
- Match the German CW legends, including the HOME, SETTINGS, BACK, SHIFT, VARIABLE, FUNCTION, CATALOG, TOOLS, and QR controls. Do not invent an ALPHA key.
- Represent the directional cluster as a cross with up/down/left/right and a center confirm key.
- The target key map has 44 physical key targets arranged in nine horizontal bands. Shift legends are secondary markings on keycaps, not additional keys.

## LCD

- Model the monochrome dot matrix at 192 columns by 63 rows.
- Keep the initial frame blank. Do not show demo numbers, sample tables, status indicators, or selection bands.
- Draw inactive LCD dots subtly so the matrix structure is visible while blank; active pixels will later be supplied by the calculation engine.
- Preserve the display's landscape ratio and allow the backing pixels to form text, menus, fractions, indicators, and selection marks without changing the view hierarchy.

## App icon

The icon is original, logo-free artwork: a generic calculator silhouette, blank pixel display, and keypad. Raster sizes are generated from `Scripts/generate_app_icon.py` and live in the `AppIcon.appiconset`.

## Implementation status

This is the visual acceptance target. Check the SwiftUI view against the supplied front-view reference before calling the layout 1:1. The source currently contains the earlier illustrative 40-key layout and sample LCD; replacing those is a required implementation step, not an already completed change.
