# Changelog

## [3.0](docs/releases/v3.0.md) — Released

- Explore ten new generators, including Cosmic Veil, Silken Current, Chromatic Whirl, Luminous Mist, Radiant Core, Optical Orbits and Fluid Chrome.
- Refine compositions with updated canvas controls, layer editing, color and palette tools, and a Pixel overlay. Set framing and look adjustments independently for device previews, including iPad landscape.
- Export PNG, JPEG or HEIF in device and custom sizes, with improved rendering and updated generator and editor guides.

## [2.3](docs/releases/v2.3.md) — Released

- Generate Natural Scenery with seven procedural landscapes, including Yosemite River, Big Sur Sea Arches and Golden Foothills. Choose Oil Painting, Photorealistic or Simple, a time of day, and scene features. These are fictional illustrations; Photorealistic is a style name, not a guarantee of photographic realism.
- Explore Starfield and Nebula styles, a selectable Moon, revised star rendering and planetary lighting, and more plausible initial relative sizes for generated planets. Earth from Orbit can include the Moon.
- Zoom and scroll the editing canvas, restore a validated library backup after confirmation, and use larger clickable generator-category headings.
- Linear gradients now extend across the reference canvas, which can change the appearance of existing linear designs. Orb and Glass Arcs have been removed.

## [2.2](docs/releases/v2.2.md) — Released

- Add Orb, a searchable generator gallery, expanded palette collections and grain range, and icon-only sidebar tabs.
- Use creation Complexity to determine the initial number of planets while retaining saved layouts and later edits.
- Preserve older tones when reopening wallpapers, and batch queued generation-history writes.

## [2.1](docs/releases/v2.1.md) — Released

- Add editable Glass Panes, post-blur glass refraction, refreshed palette-aware tones, and new variations across the wallpaper generators.
- Preview and adjust Mac, iPad, and iPhone wallpapers together, then export individually or as a set. Metal previews refine to native resolution when available.
- Restore Prism Wavy Lines, add paper styles and canvas rotation, and move history and library actions into the sidebar.
- Save independent device framing with archive version 19; existing saved wallpapers remain readable.

## [2.0](docs/releases/v2.0.md) — Released

- Render built-in generators, editable objects, and Bend Brush strokes with Metal compute when available, with a CPU fallback. Metal also applies grain after blur.
- Keep previews and exports on the shared renderer and compare GPU output against the CPU reference.

## [1.5](docs/releases/v1.5.md) — Released

- Use non-additive overlapping Glass Arcs with more and varied editable shapes.
- Give Dichroic Film and the space generators intrinsic colors. Add a Milky Way background, eight selectable planet models, editable surface rotation, expanded space complexity, and attributed Earth and planet texture maps.
- Remove the Beta labels from Dichroic Film and the space generators following visual review. Protect new planet settings with archive version 17; earlier saved objects remain readable.

## [1.4](docs/releases/v1.4.md) — Released

- Refine Liquid Ink, Light Caustics, Liquid Metal, Layered Paper, Magnetic Fields, Glass Arcs, and Hypernova; expand editable layers and generator styles.
- Expand the palette browser and improve history and library filtering, thumbnail reuse, and synchronization.
- Reduce unnecessary preview and renderer setup work. Blur continues to use Metal when available.

## [1.3.0](docs/releases/v1.3.0.md) — Released

- Add persistent generation history and sidebar History and Library tabs with search and filtering.
- Add editable Bend Brush strokes, object layers for supported generators, and separate Appearance and Shape & Edit inspectors.
- Refine Aurora and Prism rendering; Prism offers Waves and Hypernova. Remove Orbits and the experimental Crystals and Blobs styles.
- Take Liquid Ink and Light Caustics out of Beta. Give Liquid Ink sharper, palette-colored ribbons and a wider complexity range; expand Caustics complexity and symmetry and add Flowing, Soft, and Layered styles. Vary Hypernova's broad spectrum by seed.
- Refine Liquid Metal, Layered Paper, Magnetic Fields, and Glass Arcs and remove their Beta labels. Paper sheets are editable, magnetic poles participate in a continuous field with four styles, and Glass Arcs has more detail and variation.
- Expand the palette browser with larger swatches, color-count filters, canvas previews on hover, and new palettes including a seven-color rainbow.
- Preserve the selected palette with Default tone, soften Light and Dark, and use Metal-backed blur when available.
- Add library file reveal and backup, and refresh the generator catalog and documentation.

## [1.2.0](docs/releases/v1.2.0.md) — Released

- Use a 6144 × 6144 square reference canvas and show Gradient shape controls only for Gradient. Existing designs can render and crop differently.
- Smooth Gradient transitions, add Flowing, Soft, and Layered Waves, and render Contours as terrain isolines.
- Remove hidden Gradient geometry from other generators and add Flowing, Layered, and Layered (Legacy) terrain styles to Contours, with symmetry based on the terrain field.
- Mark the other generators Beta pending review.
- Update the app icon with light and dark Dock appearances.

## [1.1.0](docs/releases/v1.1.0.md) — Released

- Add thirteen native generator interpretations: Aurora, Orbits, Prisms, Liquid Ink, Light Caustics, Liquid Metal, Dichroic Film, Layered Paper, Magnetic Fields, Glass Arcs, Planets & Stars, Starfield, and Earth from Orbit.
- Filter the library by generator and use shared palette and Look controls with the new styles.
- Save new generator designs in versioned archives and retain support for older library and draft versions.
- Add rendering, persistence, export, magnetic seam, and seeded star-density checks. Live visual and performance review remains open.

## [1.0.0](docs/releases/v1.0.0.md) — Released

- Add a macOS app icon and multiple editable Bend points. Rework Waves into flowing ribbons and extend patterns beyond their original bounds.
- Move editing controls into a right inspector, add an experimental canvas Bend tool, and apply grain over blur.
- Make symmetry respond to each generator, remap palettes for Light and Dark, and add ten curated palettes.
- Add Contours, Light/Dark tone, Complexity, Blur, and Symmetry, with seeded random detail and locks. Angular gradients start sharp and soften with Blur.
- Add eight editable color palettes and expand the random palette selection.
- Add the Waves generator, sharing editable gradient colors, shapes, previews, and export.
- Add lossy HEIF export and an option to swap export dimensions.
- Refine brightness and saturation to avoid premature clipping. Existing wallpapers with non-neutral Look values can render differently.
- Search, filter, sort, duplicate, rename, and delete library entries. Newer library and draft formats are protected from older builds that cannot read them.
- Show and reset individual Look values, adjust color-stop positions, and distribute stops evenly.

## [0.2.1](docs/releases/v0.2.1.md) — Gradient Editor Update

- Move color stops with the arrow keys, with finer steps when holding Option.
- Drag color stops from their current positions and move shape handles with VoiceOver actions.
- Hear announcements when an export starts, finishes, or is canceled.
- Find the next task, completed features, and relevant code from the streamlined implementation plan and agent guide.

## [0.2.0](docs/releases/v0.2.0.md) — Gradient Studio Preview

- Generate and edit Linear, Radial, and Angular wallpapers directly on the canvas.
- Swap, flip, or reuse colors across new variations and undo each change.
- Preview the same wallpaper on MacBook Pro, iPhone, and iPad.
- Export sRGB PNG or JPEG with a device preset or custom dimensions up to 8192 pixels per side.
- Save editable copies to the library and resume the last wallpaper after relaunch.

## [0.1.0](docs/releases/v0.1.0.md) — First Preview

- Browse saved compositions and inspect palettes, seeds, adjustments, and export settings.
- Open the included sample or a history file from the Gradient Studio prototype.
- Build and verify the Apple silicon preview in GitHub Actions.
