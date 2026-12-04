# Wallpr implementation plan — Random Gradients and Editor

Build **one generator** first: Gradient. It opens with a randomly generated, fully editable wallpaper. Linear, radial, and angular gradients are shape options within the same generator. Finish the editor, generation actions, device previews, and export together before choosing the next generator.

## 1. Generate a random gradient from a clean launch

- Default to **Random** shape selection. Each new wallpaper draws a fresh seed and chooses the shape, compatible colors, stop count, stop spacing, and geometry. Offer explicit Linear, Radial, and Angular selections when users want to keep a shape while generating variations.
- Keep the result reproducible from its seed and resolved settings. Use sensible ranges for size and placement and keep random stops far enough apart to show their colors. Check for accidental banding and visible seams in random angular gradients. Store the generated values so the editor can change each one directly.
- Keep the initial palette, shape and arrangement varied across results. Test with fixed seeds that cover all three shapes, and compare batches of random wallpapers at Mac, phone, and tablet aspect ratios during the polish pass.

## 2. Make the wallpaper editor part of the foundation

Put generators in a left sidebar and editing on the artwork canvas. Open a freshly generated wallpaper or reopen a saved one and edit it immediately. Save the editable composition in Wallpr’s library so it can be restored with the same controls.

| Editor surface | Editing behavior |
| --- | --- |
| **Shared canvas** | Click the artwork or use Edit Shape to reveal the handles. Keep the wallpaper prominent and put secondary controls in compact popovers attached to the canvas. |
| **Shared adjustments** | Brightness, color, and grain have neutral defaults. Each slider updates the preview and exported pixels, works with the keyboard, and can be locked against regeneration while remaining editable by hand. |
| **Gradient colors** | Drag, add, recolor, or remove colors along a gradient strip, with at least two retained. Flip the color order while keeping each position fixed. Offer the native color picker and palettes that become editable colors. Keep the resolved user colors independently of preset IDs. |
| **Gradient geometry** | Linear exposes two draggable endpoints. Radial exposes a center and radius. Angular exposes a center and two direction handles. Switching shape preserves colors and stop positions. |

Use the same undo and redo history for generated changes and manual edits. Group a drag into one undo step. Keep shared adjustments separate from generator-specific controls. Later generators supply their own editable targets and parameters through the same editor so they inherit undo, persistence, previews, and export.

### Starter palette collection

The prototype's 48 palettes were compared by hue count and by nearest swatch matches. Keep the 11 below in the new chooser. Omit the other 37 from the starter collection. Retain the original IDs and colors for existing history imports.

| Group | Keep from the prototype |
| --- | --- |
| Tonal | Silver, Blue, Amber. Use dark and light stops of the same hue for an editable tonal gradient. |
| Contrasting pairs | Blue & Orange, Violet & Yellow, Turquoise & Coral, Green & Magenta |
| Split complements | Twilight, Green Tea |
| Four-color palettes | Fire & Ice, Galactic Dust |

- **Prune overlap.** Blue & Orange covers Indigo & Ochre and Saffron & Iris. Turquoise & Coral covers several close warm–cool pairs, including Copper & Aquamarine and Peach & Azure. Keep Fire & Ice over Neon Night, and Galactic Dust over Golden Hour. Leave close-hue pairs like Sapphire & Violet and Ice & Sapphire available through manual selection of colors.
- **Add two complementary presets with a strong light–dark difference.** Mulberry & Lime (`#5A2287` → `#B8E45C`) and Rosewood & Mint (`#8A3A65` → `#97E8CA`).
- Applying a preset creates editable color stops. Recoloring a stop leaves the saved preset available for future use. Review the rendered ramps in small thumbnails and full-size previews for distinct appearance, smooth transitions, and muddy or weak midpoints.

## 3. Establish the shared generation actions

Use one primary **New Wallpaper** button and a menu for targeted changes. Keep an undo step for each action. Honor the shape selection and the relevant locks.

| Action | Changes | Preserves |
| --- | --- | --- |
| **New Wallpaper** (⌘R) | Rolls a new compatible palette, arrangement, and unlocked adjustments within useful ranges. Picks a shape in Random mode. When enabled in the future, it can choose another generator. | Explicit shape selection for Gradient, supported locks, and export preferences |
| **New Colors** | Selects a new compatible swatch set and replaces stop colors. Sample the new palette to the current stop count. | Generator, shape, geometry, stop count, stop positions, and sliders |
| **New Variation** | Re-seeds the current generator and varies its geometry and stop spacing. In Random mode it can choose another Gradient shape. | Generator, exact current colors and their order, adjustment values, and any explicitly selected shape |
| **Same Colors, Different Generator** | Chooses another compatible generator and builds a new composition from the same colors. | Exact swatches and order, supported locked settings, and export preferences |

While Gradient is the only generator, the different-generator action is unavailable with a short explanation in the menu. Use New Variation in Random mode to explore different shapes with the same colors. Verify its routing and color preservation with a test fixture representing a second generator. The fixture stays out of the shipped UI.

## 4. Preview the same wallpaper on Mac, iPhone, and iPad

Keep the artwork dominant in the workspace. Use a standard toolbar and canvas controls with system Liquid Glass where available. Switch between a clean canvas and live device showcases. Use lightweight, original device frames with the correct screen proportions and a shared rendering path.

| Preview | Screen rectangle used for the showcase |
| --- | --- |
| **14-inch MacBook Pro** (M4), landscape | 3024 × 1964 [Apple specifications](https://support.apple.com/en-asia/121552) |
| **iPhone 16 Pro**, portrait | 1206 × 2622 [Apple specifications](https://support.apple.com/en-us/121031) |
| **11-inch iPad Air** (M4), portrait and landscape | 1640 × 2360 or 2360 × 1640 [Apple specifications](https://support.apple.com/en-us/126471) |

Map the current export framing onto each screen and make any fill crop visible. Switching the showcase leaves the gradient, including every stop position, intact. Offer **Use This Size** as a deliberate action to set the corresponding export dimensions. Preview frames, masks, and editing guides stay outside the exported wallpaper.

## 5. Finish the reusable foundation

- **Composition and rendering.** Store a versioned composition value with generator ID, seed, ordered color stops, resolved shape and geometry, and adjustments. Keep rendering independent of the controls. Use the same color interpolation and processing path for the live canvas, device previews, thumbnails, and export. Keep the app responsive and discard outdated frames when the user edits quickly.
- **Export.** Use a native Save panel (⌘S). Support device and existing size presets, plus exact width and height in pixels. Verify sRGB PNG and JPEG, and enable lossless WebP when its encoder is verified. Render at full resolution from an immutable snapshot. Handle cancellation, correct file extensions, confirmed overwrites, recoverable errors, and atomic replacement. An edit during export should affect the next export, while the current output uses the captured state.
- **Persistence.** Reopen the active or saved wallpaper for editing after relaunch. Restore the exact custom colors, stops, shape selection, resolved geometry, locks, seed, and export settings. Keep the existing read-only prototype history accessible. Set up the SwiftUI editor, rendering, storage, and export boundaries so a second generator can use the same controls and workflows.
- **Completion gate.** In a clean install, generate all three shapes with both presets and custom colors. Manually change a generated wallpaper using the shared and shape-specific controls, save it, reopen it after relaunch, and continue editing. Inspect all three device previews and compare their framing with saved files at matching sizes. Verify independent generation actions, precise stops, slider effects, undo and redo, keyboard and VoiceOver access, export cancellation and failure, and a 6K export while editing. Run local and CI checks on the supported Mac target.

Choose the next generator only after this gate passes and the first generator has had a visual polish pass. Introduce each later generator separately, with its own controls and visual acceptance checks, using the [prototype research](../checklists/PYTHON-MIGRATION.md#style-research-for-future-generators) where relevant.
