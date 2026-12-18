# Dark wine on garnet

Approved on 2026-12-18. The glass is 91% of its original size to leave
more space above the rim and below the foot. The bowl holds dark red wine
with a soft reflection across the surface. The thin stem and foot are clear.
The default and dark appearances share the same garnet background, blending
from `#CA2038` through `#990925` to `#58051C` with a diffuse highlight near
the upper left.

## iOS

The shipping artwork lives in
[`AppIcon.appiconset`](../../ios/Vinarium/Assets.xcassets/AppIcon.appiconset).
The three opaque 1024 × 1024 PNGs preserve the approved default, dark and
tinted appearances. iOS supplies the mask and applies the user's selected
color to the grayscale tinted image.

[`AppIcon.icon`](AppIcon.icon) is the editable Icon Composer alternative. It
keeps the [transparent glass](AppIcon.icon/Assets/Glass.png) on its own
layer. Its automatic gradients and system lighting can differ from the
approved PNGs. Use only one source named `AppIcon` in the app target.

## Android

[`Android/res`](Android/res) contains legacy launcher icons, adaptive
foreground and background layers, and a monochrome layer for themed icons.
Use `@mipmap/ic_launcher` for both icon attributes. The
[512 px store image](Android/Play-512.png) stays unmasked. This repository
does not contain an Android app target.

## Site and in-app branding

Use the icon resize commands in [`site-screens.sh`](../../scripts/site-screens.sh)
to derive `site/icon-256.png` and `site/favicon.png` from the default iOS PNG.
Render [`site/og.html`](../../site/og.html) at 1200 × 630 to refresh the share
image after resizing the icon.

The standalone login and onboarding mark uses [`BrandGlass.svg`](BrandGlass.svg)
and [`BrandGlass-Dark.svg`](BrandGlass-Dark.svg), rendered to the `BrandGlass`
image set at 70 × 100 pt. The previous launcher SVGs in [`legacy/`](legacy/)
are archived.
