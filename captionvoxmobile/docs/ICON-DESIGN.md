# FielvioVox icon

Speech bubble with caption strokes and a voice waveform. The two Fielvio apps share a deep petrol background, warm white symbol and mint accent. Each has a distinct silhouette.

## Source and consumers

`../Resources/AppIcon.png` is the only editable icon master: 1024 x 1024, RGB, opaque PNG. Replace it when updating the icon; do not edit generated copies. iOS applies its own corner mask.

- `scripts/generate_project.py` packages the master into AppIcon and BrandIcon asset catalogs. BrandIcon appears on the login screen.
- Existing app screenshots remain authentic captures; they are not generated icons.

## Provenance

Created on 2026-11-17 using the built-in OpenAI image generator. The generated 1254 x 1254 RGB image was resized to 1024 x 1024 with macOS `sips`; no additional creative changes were made.

Generated source SHA-256: `02dfd307b449696df25d950573e538fd76a02ba1733a4fc38479513a64e8809c`.

Packaged master SHA-256: `2652d7c7b3b229dcc2907a33335ef9a2c74103091de47c8339e7bd6dc5dee58d`.

## Exact generation prompt

```text
Use case: logo-brand. Deliver one production-ready square 1024x1024 opaque iPhone app icon master, full bleed to all four square edges. The operating system applies the rounded corner mask; do not draw an outer rounded tile, margin outside a tile, or presentation mockup. Sophisticated restrained Scandinavian productivity app family, clean optical geometry, strong recognition at 24px, broad rounded strokes and generous spacing, subtle low-contrast smooth deep petrol teal background #092F34 to #164B50, warm off-white #F4F8F4 primary mark, small mint #69D6C5 accent. Flat crisp symbol with an extremely subtle inset material depth only, no neon, no glow, no reflections, no tiny detail, no characters, no letters, no words, no labels, no watermark. Center the whole main mark optically within a 68% safe area. The family brand is Fielvio. Specific app FielvioVox translates audio from the phone into live captions and a narrator. Design one confident rounded speech bubble containing two broad horizontal caption strokes on its left and a compact three-bar voice waveform on its right. Make the bubble silhouette and caption strokes off-white, the waveform mint. The shorter bottom caption bar leaves negative space; all parts clear and uncluttered. Emphasize captions and listening, do not use a telephone handset. Output only the square finished icon.
```
