# Wallpr implementation plan

This plan tracks outstanding work. Current behavior and code locations are documented in the [code guide](ARCHITECTURE.md); release-specific verification belongs in the [release checklist](../checklists/RELEASE.md).

## Next up

- [ ] Review the Beta generators in the live app across seeds, Mac/phone/tablet crops, Look endpoints, export sizes, and both appearances. Measure preview and full-size export performance, and compare with the [prototype reference](../checklists/PYTHON-MIGRATION.md) where useful.
- [ ] Review the revised square canvas, Gradient transitions, three Waves styles, and all Contours styles in the live app across seeds, sizes, and Look endpoints. Refine terrain shading, fine-line legibility, and sharp-to-blurred transitions based on that review.
- [ ] Review the library generator filter alongside search, shape, sorting, selection, and library operations, including keyboard navigation and both appearances.

## Generator and editing work

- [ ] Design versioned, undoable object data and canvas controls for individual Glass Arcs, Layered Paper cutouts, Magnetic Fields poles, planets, and Earth. Preserve existing archives and test save, restore, editing, and export.
- [ ] Improve the space styles against the prototype: recognizable Earth geography with properly licensed assets or a suitable procedural alternative, planet creation-complexity rules, rings and occlusion, and starfield detail. The current styles are initial interpretations; Earth does not use a geographic texture.
- [ ] Assess prototype fidelity for the remaining styles and decide which differences merit implementation. The current generators share a gradient payload rather than the prototype's independent layers.

## Live acceptance checks

- [ ] Verify keyboard focus and fine color-stop movement, VoiceOver actions and export announcements, and the native Save panel through save, cancellation, and overwrite confirmation.
- [ ] Exercise HEIF through the Save panel and check Look controls in light and dark appearances.
- [ ] Verify that canceling startup restoration does not autosave a default wallpaper, and that export refuses a destination changed after the Save panel closes. Destination-change handling has automated coverage; the native workflows still need review.
- [ ] Run a clean-install legacy import smoke test with a representative copied profile. The macOS 14 portion was waived by the user; compatibility on macOS 14 remains unverified.

## Future decisions

- [ ] Evaluate editable conversion of legacy history, including style-specific data, unsupported controls, and source preservation. The current history browser is read-only.
- [ ] Evaluate lossless WebP when an encoder passes verification.
- [ ] Before public distribution, complete the signing, notarization, Gatekeeper, artifact, and clean-install checks in the [release checklist](../checklists/RELEASE.md).
