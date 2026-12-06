# Gradient Studio prototype reference

Use the [Wallpr implementation plan](../docs/IMPLEMENTATION-PLAN.md) for upcoming work. This reference records prototype behavior and the import baseline.

## Prototype inventory

| Surface | Existing behavior and data |
| --- | --- |
| Startup | `Launch.command` chooses Python 3.10+ with Tkinter, maintains a local `.venv`, installs NumPy ≥1.26,<3 and Pillow ≥10.2,<14, then runs `gradient_studio.py`. No online service is required after setup. |
| History | macOS stores `~/Library/Application Support/Gradient Studio/history.json` and a sibling `history.lock`. Other platforms use `$XDG_DATA_HOME/gradient-studio/` or `~/.local/share/gradient-studio/`. |
| History v1 | JSON stores up to 100 variants, timestamps, IDs, an active ID, and slider locks. Snapshots store a 32-bit seed, indexed style and palette, six adjustments, initial planet complexity, whole-frame transform, object edits, size, codec, and automatic selection flags. Python merges concurrent changes under a POSIX lock and replaces the file atomically. |
| Rendering | NumPy implements 15 styles, 48 palettes, seed-driven geometry and grain. Pillow bridges previews to Tk, decodes assets, encodes images, and provides CPU blur. A preview executor renders cancellable draft and final frames. Full-resolution export queues work separately and snapshots settings before rendering. |
| Editing | Whole-composition transforms work for all styles. Glass Arcs, Planets & Stars, Earth from Orbit, Layered Paper and Magnetic Fields support object edits. New Pattern, Shuffle Sliders, Shuffle Palette, New Variation, and Surprise Me honor their own lock and automatic selection rules. |
| Output | PNG (lossless, sRGB), JPEG (quality 95, 4:4:4, progressive, sRGB profile when available), WebP (optional Pillow encoder, lossless). Dimensions are 6144×6144, 2732×2732, and 1206×2622. Exports use a temporary file and atomic replacement. |
| Native integration | Tkinter uses native file pickers and macOS shortcuts. The optional blur backend invokes Swift compilation in the background, loads a Metal library via ctypes and falls back to Pillow on failure. |
| Assets and distribution | The JPEG Earth texture uses NASA Blue Marble through basemap-data and carries a required MIT notice for the distributed asset. The ZIP also contains a style preview PNG. The archive has no application license file. Confirm publishing rights before reusing those assets or distributing legacy source. The native preview uses neither raster asset. |

Original archive SHA-256 — `244fae2c5d8047303352d48269bb2f497ffa74abb0c066e6ae3b10f6d49a23ed`.

## v0.1.0 import verification

- [x] Inventory workflows, formats, dependencies, background work and asset attribution.
- [x] Capture sanitized expected output with the original Python loader. The baseline uses NumPy 2.5.5 and Pillow 13.0.0 with its WebP encoder available.
- [x] Use a read-only file picker. Swift compares every represented setting and the input file bytes on repeated imports.
- [x] Compare complete, empty and mixed histories, invalid rows, active IDs, locks, duplicate IDs, defaults, bounds, transform edits, and codec fallback.
- [x] Check native errors for bad JSON, invalid root shape, unsupported versions, missing files and the 8 MiB input limit. Python treats corrupt files and missing files as empty and ignores the version field. Wallpr surfaces errors and accepts absent version markers for older inputs.
- [ ] Complete a clean-install migration smoke test with a representative copied legacy profile. The macOS 14 portion was waived at the user's request.

## Reproduce the baseline

Keep `Python.zip` at the repository root or pass its path explicitly. Use an environment with the archive’s NumPy and Pillow dependencies installed.

```sh
python3 scripts/capture_legacy_history.py Python.zip > /tmp/wallpr-expected.json
diff -u Tests/Fixtures/expected.json /tmp/wallpr-expected.json
bash scripts/test-history.sh
```

To run the legacy app, extract the archive to a separate local folder, then run `bash Launch.command` from the extracted `GradientStudio` directory. Keep the local prototype archive and source history available for future fixture comparisons.

## Style research for future generators

This catalog records the prototype's rendering behavior and guides future native work. All prototype styles support whole-composition editing.

## Native transfer plan

- [x] Inventory the prototype and capture sanitized history fixtures. The native history browser is read-only; it does not convert prototype wallpapers to editable native designs.
- [ ] Verify native Waves and Contours against the catalog and document differences in appearance and editing behavior.
- [ ] Verify the newly implemented Aurora, Orbits, Prisms, Liquid Ink, and Light Caustics generators across seeds, sizes, shared controls, persistence, export, performance, and both appearances. These are native interpretations, not confirmed pixel matches or complete transfers of prototype layers.
- [ ] Verify the new Liquid Metal and Dichroic Film interpretations against the same criteria, including appearance and performance. They are not confirmed matches for the prototype layers.
- [ ] Assess Contour Landscapes as a separate transfer, including terrain shading and fine-line legibility, after reviewing the current generators.
- [ ] Design a separate object data model and migration/versioning approach before transferring Glass Arcs, Layered Paper, Magnetic Fields, or the space styles. Their individual object editing cannot be represented faithfully by the current shared gradient payload.
- [ ] Evaluate editable history conversion separately: map style-specific data and unsupported controls explicitly, preserve source data, and verify representative real profiles. Confirm asset licensing before transferring Earth imagery.
- [ ] Evaluate lossless WebP only with a verified encoder; retain the clean-install legacy import smoke test as an outstanding acceptance item.

| Style | Visual behavior and Complexity response | Individual editing |
| --- | --- | --- |
| Waves | Illuminated curved folds, a soft backing layer, a secondary ridge, and fine highlight lines. Complexity progressively brings in secondary layers and lines. | — |
| Orbits | Elliptical illuminated rims, inner and outer echoes, and fine rim accents. Complexity reveals echoes and ring detail. | — |
| Aurora | A broad luminous sweep with secondary glows and narrow filaments. Complexity adds layered echoes and filaments. | — |
| Prisms | A rounded angular ridge, contrasting faces, and narrow reflections. Complexity adds reflected layers and edge lines. | — |
| Glass Arcs | Overlapping translucent lenses and ribbons with bright rims. Complexity changes their curvature, rotation, and cutouts and fades in more arcs. Test all four seeded layout families and the range from 3 to 8 active arcs. | Each visible arc |
| Liquid Metal | Warped metallic reflections, bright glare, dark grooves, and fine specular lines. Complexity brings in secondary reflections and sharper detail. | — |
| Liquid Ink | Pigmented ribbons bent by seeded vortices. Complexity adds and strengthens vortices, increases ribbon frequency, and introduces finer warps toward the high end. | — |
| Planets & Stars | Procedurally shaded planets over a galactic sky with stars, rock and gas textures, and optional rings with front/back occlusion. Current Complexity controls star density. Complexity at creation or style change controls whether there are one, two, or three bodies. | Each planet or moon |
| Starfield | A Milky Way band, dark dust lanes, clustered stars, and glows on bright stars. Complexity increases catalogue density without moving existing untransformed stars. | — |
| Earth from Orbit | A single recognizable, textured Earth with seeded viewpoint, clouds, day/night shading, and atmospheric rim over stars. Complexity controls the star density. Confirm the Blue Marble texture's redistribution terms and carry its attribution. | Earth |
| Light Caustics | Glowing pools and sharp refracted-light folds. Complexity adds wave interference, changes frequency, and tightens the folds. | — |
| Dichroic Film | Curved iridescent ribbons, grazing reflections, and thin glints. Complexity increases band frequency and strengthens secondary reflections. | — |
| Contour Landscapes | Topographic ridges, valleys, relief shading, fine contours, and stronger index lines. Complexity increases line density and terrain detail. Keep thin lines readable across preview and export. | — |
| Layered Paper | Rounded overlapping cutouts with soft shadows and highlighted edges. Complexity changes curvature and fades in layers, from 3 to 8. | Each visible cutout |
| Magnetic Fields | Curved field lines and glows around poles of opposite polarity. Complexity increases line frequency and adds a third pole at 41 and fourth at 70. | Each active pole |

The five shared-layer styles use a base field, a secondary layer weighted by Complexity, and fine lines weighted more strongly toward the high end. For the three space styles, preserve the seeded catalogue and its density curve (72 stars at 0, 1,142 at 50, 3,600 at 100 before cropping or transforming). In Planets & Stars, a second body appears at **creation Complexity 43**, and a third is possible from **79** for eligible seeds. Later slider changes leave the bodies and their edits in place. At extreme frame scales and offsets, stars remain visible beyond the original framing.

**Recorded prototype checks.** At seed 72416 and 128 × 128, all six slider endpoints produced different RGB output in each of the 15 styles. All 15 also passed exact mirroring with blur and grain at 127 × 128 and 72 × 156. Separate checks confirmed a visual response to object editing in all five editable styles, the pole boundaries (40/41 and 69/70), the 42/43 and 78/79 planet boundaries at seed 0, and a sample round trip for PNG, JPEG, and WebP. These observations establish a starting baseline. Full-size, performance, and Swift comparisons are implementation gates.
