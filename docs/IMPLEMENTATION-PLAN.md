# Wallpr implementation plan

This plan tracks outstanding work. Current behavior and code locations are documented in the [code guide](ARCHITECTURE.md); release-specific verification belongs in the [release checklist](../checklists/RELEASE.md).

## Next up

- [ ] Review the Beta generators in the live app across seeds, Mac/phone/tablet crops, Look endpoints, export sizes, and both appearances. Measure preview and full-size export performance, and compare with the [prototype reference](../checklists/PYTHON-MIGRATION.md) where useful.
- [ ] Review the revised Liquid Ink, Hypernova spectrum, and Light Caustics styles across seeds, Look endpoints, crops, export sizes, and both appearances; measure preview and export performance.
- [ ] Review Liquid Metal, editable paper sheets, multi-pole Magnetic Fields and their styles, Glass Arcs, and palette previews across seeds, Look endpoints, crops, both appearances, and keyboard navigation. Measure preview and export performance.
- [ ] Review the revised square canvas, Gradient transitions, three Waves styles, and all Contours styles in the live app across seeds, sizes, and Look endpoints. Refine terrain shading, fine-line legibility, and sharp-to-blurred transitions based on that review.
- [ ] Review the history and library sidebar tabs and windows, including generation persistence, reopening, filters, library operations, keyboard navigation, and both appearances.

## Generator and editing work

- [ ] Extract individual elements and layers for the remaining continuous procedural generators. Aurora, Layered Paper, Glass Arcs, Magnetic Fields, Planets & Stars, and Earth from Orbit provide editable objects; the remaining generators still support whole-artwork transforms.
- [ ] Verify the object layers, Bend Brush, artwork handles, tone modes, and Aurora across input devices, output sizes, saved compositions, and light and dark appearances. Aurora is no longer marked Beta.

- [x] Separate built-in pattern samplers and centralize generator metadata in the catalog; document the internal extension boundary.

- [ ] Design versioned, undoable object data and canvas controls for the remaining generator elements. Preserve existing archives and test save, restore, editing, and export.
- [ ] Improve the space styles against the prototype: recognizable Earth geography with properly licensed assets or a suitable procedural alternative, planet creation-complexity rules, rings and occlusion, and starfield detail. The current styles are initial interpretations; Earth does not use a geographic texture.
- [ ] Assess prototype fidelity for the remaining styles and decide which differences merit implementation. The current generators share a gradient payload rather than the prototype's independent layers.

## Performance and navigation

- [x] Reuse recent thumbnail renders, lower their scheduling priority, avoid unnecessary renderer setup, and make sidebar filtering and empty states clearer.
- [ ] Benchmark a Metal compute renderer against the CPU implementation, including image parity, cancellation, memory use, and fallback before adopting it. GPU-backed blur already uses Core Image.
- [ ] Measure preview and export performance across representative generators and large libraries; review sidebar filtering, thumbnail reuse, and keyboard navigation in both appearances.

## Live acceptance checks

- [ ] Review the glass tabs, history and library navigation and backup, independent Aurora curtains, and Prism styles in the live app across appearances and export sizes.

- [ ] Verify keyboard focus and fine color-stop movement, VoiceOver actions and export announcements, and the native Save panel through save, cancellation, and overwrite confirmation.
- [ ] Exercise HEIF through the Save panel and check Look controls in light and dark appearances.
- [ ] Verify that canceling startup restoration does not autosave a default wallpaper, and that export refuses a destination changed after the Save panel closes. Destination-change handling has automated coverage; the native workflows still need review.
- [ ] Run a clean-install legacy import smoke test with a representative copied profile. The macOS 14 portion was waived by the user; compatibility on macOS 14 remains unverified.

## Future decisions

- [ ] Evaluate editable conversion of legacy history, including style-specific data, unsupported controls, and source preservation. The legacy decoder is retained, but its old browser has been removed.
- [ ] Evaluate lossless WebP when an encoder passes verification.
- [ ] Before public distribution, complete the signing, notarization, Gatekeeper, artifact, and clean-install checks in the [release checklist](../checklists/RELEASE.md).
