# Wallpr implementation plan

This plan tracks outstanding work. Current behavior and code locations are documented in the [code guide](ARCHITECTURE.md); release-specific verification belongs in the [release checklist](../checklists/RELEASE.md).

## Next up

- [ ] Review the three-device preview and fitting controls, individual and batch exports, iPad rotation, native-resolution refinement, and adaptive tones in the live app across appearances; profile simultaneous high-resolution previews and exports on representative Macs.

- [ ] Review the post-blur pane and arc refraction, dispersion, palette-based tone modes, seeded ink and prism variations, paper controls, rounded caustics, and Look rotation in the live app across seeds, appearances, crops, and export sizes. Profile glass memory and export performance.

- [ ] Profile and refine 2.0 GPU rendering across devices, previews, exports, cancellation, memory pressure, and large libraries; validate live interaction, both appearances, and macOS 14.
- [ ] Review the revised Liquid Ink, Hypernova spectrum, and Light Caustics styles across seeds, Look endpoints, crops, export sizes, and both appearances; measure preview and export performance.
- [ ] Review Liquid Metal, editable paper sheets, multi-pole Magnetic Fields and their styles, Glass Arcs, and palette previews across seeds, Look endpoints, crops, both appearances, and keyboard navigation. Measure preview and export performance.
- [ ] Review the revised square canvas, Gradient transitions, three Waves styles, and all Contours styles in the live app across seeds, sizes, and Look endpoints. Refine terrain shading, fine-line legibility, and sharp-to-blurred transitions based on that review.
- [ ] Review the history and library sidebar tabs and windows, including generation persistence, reopening, filters, library operations, keyboard navigation, and both appearances.

## Generator and editing work

- [ ] Extract individual elements and layers for the remaining continuous procedural generators. Aurora, Layered Paper, Glass Arcs, Magnetic Fields, Planets & Stars, and Earth from Orbit provide editable objects; the remaining generators still support whole-artwork transforms.
- [ ] Verify the object layers, Bend Brush, artwork handles, tone modes, and Aurora across input devices, output sizes, saved compositions, and light and dark appearances. Aurora is no longer marked Beta.

- [ ] Design versioned, undoable object data and canvas controls for the remaining generator elements. Preserve existing archives and test save, restore, editing, and export.
- [ ] After the GPU port, continue improving space styles, planet creation-complexity behavior, rings, occlusion, and surface fidelity.
- [ ] Assess prototype fidelity for the remaining styles and decide which differences merit implementation. The current generators share a gradient payload rather than the prototype's independent layers.

## Performance and navigation

- [ ] Benchmark GPU and CPU time, memory, and energy on representative Macs and generators; profile 6K and 8K exports and concurrent preview updates.
- [ ] Measure preview and export performance across representative generators and large libraries; review sidebar filtering, thumbnail reuse, and keyboard navigation in both appearances.

## Live acceptance checks

- [ ] Review the glass tabs, history and library navigation and backup, independent Aurora curtains, and Prism styles in the live app across appearances and export sizes.

- [ ] Verify keyboard focus and fine color-stop movement, VoiceOver actions and export announcements, and the native Save panel through save, cancellation, and overwrite confirmation.
- [ ] Exercise HEIF through the Save panel and check Look controls in light and dark appearances.
- [ ] Verify that canceling startup restoration does not autosave a default wallpaper, and that export refuses a destination changed after the Save panel closes. Destination-change handling has automated coverage; the native workflows still need review.

## Future decisions

- [ ] Decide whether to restore a legacy import workflow and support editable conversion, including style-specific data, unsupported controls, and source preservation. The decoder remains, but its browser was removed. If restored, run a clean-install smoke test with a representative copied profile.
- [ ] Evaluate lossless WebP when an encoder passes verification.
- [ ] Before public distribution, complete the signing, notarization, Gatekeeper, artifact, and clean-install checks in the [release checklist](../checklists/RELEASE.md).
