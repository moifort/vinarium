# Glassware

The light a studio throws in and on each bottle, traced once by Blender Cycles and shipped as grey
sheets in [`Resources/Glassware`](../../ios/Vinarium/Resources/Glassware). `BottlePhotograph` tints
them on the phone: glass, drink, foil and label are its work, so nothing here changes when a colour or
a name does. A new silhouette, or another shape in `BottleContour.swift`, needs its sheet drawn again.

The 22 drinks of [`Resources/BeverageArtwork`](../../ios/Vinarium/Resources/BeverageArtwork)
are photographed whole, their paper printed but for the words.

## Tools

Python 3.13 with `bpy`, `numpy` and `pillow`, in an environment of their own, and the
headless Chromium of Playwright for the papers. The renderer uses the Mac's GPU.

```bash
uv venv --python 3.13 build/glassware/env
uv pip install --python build/glassware/env bpy==5.3.1 numpy pillow
```

The commands run from this folder, with a working folder git ignores:

```bash
cd design/glassware
P=$PWD/../../build/glassware/env/bin/python G=$PWD/../../build/glassware
```

## A silhouette

```bash
python3 contours.py && python3 outlines.py
$P layers.py spec.json $G/layers 900 160 bordeaux
$P closures.py foil $G/layers 900 128 bordeaux
$P closures.py sprite $G/layers 1000 128 crown screw wood cork plug cage swing stopper
$P ship.py $G/layers $G/sheets 82
```

- `contours.py` reads the measured outlines out of `BottleContour.swift` and adds the inside of each
  bottle (thickness, punt, level of the drink). `outlines.py` adds the silhouettes only a scan names.
  A new one takes a line in one of them.
- `layers.py` traces one bottle in a few minutes: what crosses it, what it mirrors, what
  comes back from inside, how a paper and a gilding are lit there. A file already there is kept.
- `closures.py foil` wraps the neck of a silhouette, `sprite` traces what stands on a neck, the same
  for all of them: `ship.py` needs the eight.
- `ship.py` packs every silhouette it finds in the folder, with `glassware.json`. Copy the sheet of the
  one that changed and the `glassware.json` of a folder holding all of them: the file lists only what
  was packed.

`BottlePhotographTests` fails when a silhouette or a closure the app can ask for has no picture.

## A drink

```bash
python3 contours.py && python3 outlines.py
PASSES=R,T,L,G,P $P bottle.py spec.json $G/drinks 920 110 beer-ipa
$P words.py $G/papers
$P drinks_ship.py render $G/drinks $G/papers $G/shipped beer-ipa
$P drinks_ship.py write $G/drinks $G/papers $G/shipped all
```

- `spec.json` holds each bottle: silhouette, glass, drink, closure, place of the paper.
- `drinks.js` draws the papers on the helpers of `shapes.js`, `engine.js` and `catalog.js`.
  `words.py` lays them flat without their words and writes where the app puts those.
- `drinks_ship.py write` needs the 21 renders and `beer-other`, the files of `beer-blonde` copied
  under that name: only its paper differs. It writes the pictures and `drinks.json`, the `bottles`
  of `beverage-artwork.json`. Merge what changed by hand: `width` in a `kind` is set there and
  nowhere else.
