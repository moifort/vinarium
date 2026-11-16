# App icon

The tilted wine glass, drawn by hand as SVG on Apple's 1024 px grid (direction "B, Incliné"
on the Vinarium Board, retained on 2026-11-15), on the deep wine ground "S4, Bordeaux" (retained on
2026-11-16); the dark icon keeps its own, darker wine ground. The asset catalog holds PNG renders of these
three files, unmasked: iOS applies the rounded mask.

| File | Appearance | Rendered to |
|---|---|---|
| `AppIcon.svg` | Default (light), ground `#5E1A33` to `#2C0814` | `ios/Vinarium/Assets.xcassets/AppIcon.appiconset/AppIcon.png`, `site/icon-256.png`, `site/favicon.png` (64 px) |
| `AppIcon-Dark.svg` | Dark | `AppIcon.appiconset/AppIcon-Dark.png` |
| `AppIcon-Tinted.svg` | Tinted (grey, the system applies the tint) | `AppIcon.appiconset/AppIcon-Tinted.png` |

The glass alone, without the tile, is the mark of the login and onboarding screens (`BrandLogo`):
the same drawing cropped to `246 136 532 760`, shown at 70 × 100 pt.

| File | Appearance | Rendered to |
|---|---|---|
| `BrandGlass.svg` | Default (light) | `ios/Vinarium/Assets.xcassets/BrandGlass.imageset/BrandGlass{,@2x,@3x}.png` (transparent) |
| `BrandGlass-Dark.svg` | Dark | `BrandGlass.imageset/BrandGlass-Dark{,@2x,@3x}.png` (transparent) |

To change the icon: edit the SVG, render it at 1024 × 1024 with a headless browser, and save it
as an opaque PNG (no alpha channel, or App Store Connect refuses the upload). Redo the smaller
copies from the light render.
