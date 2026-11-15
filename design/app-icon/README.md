# App icon

The tilted wine glass, drawn by hand as SVG on Apple's 1024 px grid (direction "B, Incliné"
on the Vinarium Board, retained on 2026-11-15). The asset catalog holds PNG renders of these
three files, unmasked: iOS applies the rounded mask.

| File | Appearance | Rendered to |
|---|---|---|
| `AppIcon.svg` | Default (light) | `ios/Vinarium/Assets.xcassets/AppIcon.appiconset/AppIcon.png`, `LaunchIcon.imageset` (360 px), `site/icon-256.png`, `site/favicon.png` (64 px) |
| `AppIcon-Dark.svg` | Dark | `AppIcon.appiconset/AppIcon-Dark.png` |
| `AppIcon-Tinted.svg` | Tinted (grey, the system applies the tint) | `AppIcon.appiconset/AppIcon-Tinted.png` |

To change the icon: edit the SVG, render it at 1024 × 1024 with a headless browser, and save it
as an opaque PNG (no alpha channel, or App Store Connect refuses the upload). Redo the smaller
copies from the light render.
