# Gradient Studio 1.6 → Wallpr

## Legacy inventory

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

## Priority workflows

| Order | Workflow | Acceptance criteria |
| --- | --- | --- |
| 1 | Import and inspect history | Match saved settings, IDs, ordering, active selection and locks on sanitized v1 fixtures. A repeated import preserves the source bytes. Malformed files produce an error and preserve the previous view. |
| 2 | Generate, preview and export one Waves wallpaper | Port the seed-driven geometry, first palette ramp, and PNG export. Agree on an RGB comparison threshold using baseline fixtures at each aspect ratio. Compare dimensions, sRGB metadata, render cancellation, invalid save paths and full-resolution latency. |
| 3 | Expand rendering, editing and randomization | Add the remaining 14 styles, 47 palettes, transforms, randomizers, blur, grain and shortcuts. Compare fixed-seed output and per-style edit targets. Record tolerance and any approved differences. |
| 4 | Persist native variants and complete export | Compare history updates, retention, recovery after interruption, lock behavior, import on a clean install, and JPEG/WebP behavior. Confirm supported OS versions and architectures and sign off before cutover. |

## v0.1.0 parity gates

- [x] Inventory workflows, formats, dependencies, background work and asset attribution.
- [x] Capture sanitized expected output with the original Python loader. The baseline uses NumPy 2.5.5 and Pillow 13.0.0 with its WebP encoder available.
- [x] Use a read-only file picker. Swift compares every represented setting and the input file bytes on repeated imports.
- [x] Compare complete, empty and mixed histories, invalid rows, active IDs, locks, duplicate IDs, defaults, bounds, transform edits, and codec fallback.
- [x] Check native errors for bad JSON, invalid root shape, unsupported versions, missing files and the 8 MiB input limit. Python treats corrupt files and missing files as empty and ignores the version field. Wallpr surfaces errors and accepts absent version markers for older inputs.
- [ ] Verify on the minimum supported macOS and complete a clean-install migration smoke test with a representative copied legacy profile.
- [ ] Confirm remaining workflow parity and get owner approval before retiring Gradient Studio.

## Reproduce the baseline

Keep `Python.zip` at the repository root or pass its path explicitly. Use an environment with the archive’s NumPy and Pillow dependencies installed.

```sh
python3 scripts/capture_legacy_history.py Python.zip > /tmp/wallpr-expected.json
diff -u Tests/Fixtures/expected.json /tmp/wallpr-expected.json
bash scripts/test-history.sh
```

To run the legacy app, extract the archive to a separate local folder, then run `bash Launch.command` from the extracted `GradientStudio` directory. Keep the legacy archive and current history available until the migration gates pass.
