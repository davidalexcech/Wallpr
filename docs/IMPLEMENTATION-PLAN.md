# Wallpr implementation plan

## Next up

**Verify the updated studio in the live app.** Complete the remaining live-app item in the [acceptance checklist](#acceptance-checklist), and review Waves, HEIF, and the updated Look controls in both appearances. The macOS 14 check was waived by the user.

## Implemented

- [x] Generate reproducible Linear, Radial, and Angular gradients with Random or fixed shape selection.
- [x] Generate seeded Waves from the same editable colors and shapes, with preview, persistence, and export.
- [x] Generate seeded Contours and expose light/dark tone, complexity, blur, and symmetry. Randomize unlocked grain, complexity, blur, and symmetry on New Wallpaper.
- [x] Edit shape handles and color stops on the canvas. Add, remove, reorder, recolor, and flip stops. Apply editable palette presets.
- [x] Choose a tone and adjust color, grain, complexity, blur, and symmetry. Lock randomized detail values for regeneration. Undo and redo edits and generation, with each drag grouped as one edit.
- [x] Generate a new wallpaper, replace colors, or vary the same colors. Route cross-generator changes through a test fixture.
- [x] Preview MacBook Pro, iPhone, and both iPad orientations. Show center crops and select export dimensions with **Use This Size**.
- [x] Export sRGB PNG, JPEG, and HEIF at preset or custom sizes. Render from a snapshot, support cancellation, and replace confirmed destinations atomically.
- [x] Adjust saturation within sRGB and choose light or dark tonal direction without premature clipping.
- [x] Resume the active wallpaper, save editable library copies, and browse legacy history in read-only mode.
- [x] Search saved wallpapers by name, rename them, and delete them after confirmation.
- [x] Sort the library by date or name. Show Look values and reset them together without changing locks.
- [x] Filter the library by shape, duplicate saved wallpapers, reset individual Look values, and swap export dimensions.
- [x] Adjust a selected color's position with a stepper and distribute colors evenly, with undo.
- [x] Add keyboard nudging for color stops, finer steps with **Option**, VoiceOver actions for shape handles, and export announcements in 0.2.1.

## Acceptance checklist

- [x] Exercise fixed seeds, stop and palette editing, generation actions, locks, undo and redo, and persistence with automated tests.
- [x] Compare device crops with matching full-size renders and review seed batches at Mac, phone, and tablet proportions.
- [x] Verify PNG/JPEG profiles and dimensions, cancellation, unchanged files after a failed overwrite, and a 6K export during editing.
- [x] Build locally on Apple silicon and verify the [0.2.1 tagged CI package](https://github.com/davidalexcech/Wallpr/actions/runs/47517696061).
- [ ] In the live app, verify keyboard focus and fine stop movement, VoiceOver actions and export announcements, and the native Save panel through save, cancellation, and overwrite confirmation.
- [ ] Review Waves and the updated Look controls in both appearances, and exercise HEIF in the native Save panel.
- [ ] Review Contours, the light/dark tone picker, and sharp-to-blurred transitions in the live app.
- Waived at the user's request: the macOS 14 clean-install and editing smoke test. This is not a verified compatibility result.

## Deferred

Evaluate lossless WebP when an encoder passes verification. [Code guide](ARCHITECTURE.md)
