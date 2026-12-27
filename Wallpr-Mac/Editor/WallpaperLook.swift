import SwiftUI

struct WallpaperLook: View {
    @ObservedObject var editor: WallpaperEditor
    @Environment(\.undoManager) private var undo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var adjusting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if WallpaperGeneration.usesEditablePalette(editor.composition.generatorID) {
                Text("Tone").font(.subheadline.weight(.medium))
                Picker(
                    "Tone",
                    selection: Binding(
                        get: { editor.composition.adjustments.tone },
                        set: { tone in
                            editor.change("Change Tone", undo: undo) {
                                $0.adjustments.tone = tone
                            }
                        }
                    )
                ) {
                    Text("Default").tag(WallpaperTone.default)
                    Text("Dark").tag(WallpaperTone.dark)
                    Text("Light").tag(WallpaperTone.light)
                    Text("OLED").tag(WallpaperTone.oled)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .help("Choose which palettes New Wallpaper and New Colors can use")
                Text("Filters new wallpapers and colors")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !WallpaperGeneration.usesColorOnlyControls(editor.composition.generatorID) {
                ForEach([WallpaperAdjustment.complexity, .symmetry], id: \.self) { slider(for: $0) }
                rotationSlider
                slider(for: .saturation)
                ForEach([WallpaperAdjustment.blur, .grain], id: \.self) { slider(for: $0) }
            }
            if WallpaperGeneration.supportsGlassPanes(editor.composition.generatorID)
                || WallpaperGeneration.supportsPixelOverlay(editor.composition.generatorID)
            {
                overlayControls
            }
            Button("Reset Look", systemImage: "arrow.uturn.backward") {
                finishAdjustment()
                editor.change("Reset Look", undo: undo) {
                    if !WallpaperGeneration.usesColorOnlyControls($0.generatorID) {
                        $0.setSymmetry(0)
                        $0.adjustments.resetValues()
                        $0.framing.rotation = 0
                    }
                    $0.adjustments.tone = .default
                    $0.adjustments.glassPanes = 0
                    $0.adjustments.pixelIntensity = nil
                    $0.adjustments.overlaySelection = .off
                }
            }
            .disabled(
                (WallpaperGeneration.usesColorOnlyControls(editor.composition.generatorID)
                    || (WallpaperAdjustment.allCases.allSatisfy { editor.composition.adjustments[$0] == 0 }
                        && editor.composition.framing.rotation == 0))
                    && editor.composition.adjustments.tone == .default && editor.composition.adjustments.overlay == .off
            )
            .help("Reset all look values while keeping their locks")
        }
        .padding(14)
        .onDisappear(perform: finishAdjustment)
    }

    private var overlayControls: some View {
        let selection = WallpaperGeneration.visibleOverlay(for: editor.composition)
        return VStack(alignment: .leading, spacing: 10) {
            Divider()
            Label("Overlay", systemImage: "square.on.square").font(.headline)
            Picker(
                "Overlay",
                selection: Binding(
                    get: { WallpaperGeneration.visibleOverlay(for: editor.composition) },
                    set: { overlay in
                        finishAdjustment()
                        editor.change("Change Overlay", undo: undo) { $0.adjustments.selectOverlay(overlay) }
                    }
                )
            ) {
                ForEach(WallpaperOverlay.allCases, id: \.self) { overlay in
                    if WallpaperGeneration.supportsOverlay(overlay, generatorID: editor.composition.generatorID) {
                        Text(overlay.title).tag(overlay)
                    }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden().frame(maxWidth: .infinity, alignment: .leading)
            if selection != .off {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Label("Intensity", systemImage: "slider.horizontal.3")
                        Spacer()
                        Text(
                            "\(Int(selection == .glassPanes ? editor.composition.adjustments.glassPanes : (editor.composition.adjustments.pixelIntensity ?? 0)))"
                        )
                        .monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(
                        value: Binding(
                            get: {
                                selection == .glassPanes
                                    ? editor.composition.adjustments.glassPanes
                                    : (editor.composition.adjustments.pixelIntensity ?? 0)
                            },
                            set: { value in
                                editor.change("Adjust Overlay", undo: undo) {
                                    if selection == .glassPanes {
                                        $0.adjustments.glassPanes = value
                                    } else {
                                        $0.adjustments.pixelIntensity = value
                                    }
                                }
                            }), in: selection == .glassPanes ? 0...80 : 0...100, step: 1
                    ) {
                        Text("\(selection.title) Intensity")
                    } onEditingChanged: { editing in
                        if editing {
                            adjusting = true
                            editor.beginInteraction("Adjust Overlay")
                        } else {
                            finishAdjustment()
                        }
                    }.labelsHidden()
                }
            }
        }
    }

    private var rotationSlider: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label("Rotation", systemImage: "rotate.right")
                Spacer()
                Text("\(Int(editor.composition.framing.rotation))°").monospacedDigit().foregroundStyle(.secondary)
                Button {
                    finishAdjustment()
                    editor.change("Reset Rotation", undo: undo) { $0.framing.rotation = 0 }
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(.borderless)
                .disabled(editor.composition.framing.rotation == 0)
                .accessibilityLabel("Reset Rotation")
            }
            Slider(
                value: Binding(
                    get: { editor.composition.framing.rotation },
                    set: { rotation in
                        editor.change("Rotate Artwork", undo: undo) { $0.framing.rotation = rotation }
                    }), in: ArtworkTransform.rotationRange, step: 1
            ) {
                Text("Rotation")
            } onEditingChanged: { editing in
                if editing {
                    adjusting = true
                    editor.beginInteraction("Rotate Artwork")
                } else {
                    finishAdjustment()
                }
            }.labelsHidden()
        }
    }

    private func slider(for adjustment: WallpaperAdjustment) -> some View {
        let label = adjustment == .saturation ? "Color" : adjustment.rawValue.capitalized
        let locked = editor.composition.adjustments.locks.contains(adjustment)
        let value = Binding {
            editor.composition.adjustments[adjustment]
        } set: { value in
            editor.change("Adjust \(label)", undo: undo) {
                if adjustment == .symmetry {
                    $0.setSymmetry(value)
                } else {
                    $0.adjustments[adjustment] = value
                }
            }
        }

        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label(label, systemImage: adjustment.symbol)
                Spacer()
                Text(editor.composition.adjustments[adjustment], format: .number.precision(.fractionLength(0...2)))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(label) value")
                Button {
                    finishAdjustment()
                    editor.change("Reset \(label)", undo: undo) {
                        if adjustment == .symmetry { $0.setSymmetry(0) } else { $0.adjustments[adjustment] = 0 }
                    }
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(.borderless)
                .disabled(editor.composition.adjustments[adjustment] == 0)
                .accessibilityLabel("Reset \(label)")
                .help("Reset \(label) to zero")
                if adjustment != .saturation {
                    Button {
                        editor.change(locked ? "Unlock \(label)" : "Lock \(label)", undo: undo) {
                            if locked {
                                $0.adjustments.locks.remove(adjustment)
                            } else {
                                $0.adjustments.locks.insert(adjustment)
                            }
                        }
                    } label: {
                        Image(systemName: locked ? "lock.fill" : "lock.open")
                            .symbolEffect(.bounce, value: !reduceMotion && locked)
                            .foregroundStyle(locked ? Color.accentColor : Color.secondary)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(locked ? "Unlock \(label)" : "Lock \(label)")
                    .help(locked ? "Let new wallpapers change this setting" : "Keep this setting for new wallpapers")
                }
            }

            Slider(
                value: value,
                in: adjustment == .complexity && WallpaperGeneration.isSpace(editor.composition.generatorID)
                    ? 0...200 : adjustment.range, step: 1
            ) {
                Text(label)
            } onEditingChanged: { editing in
                if editing {
                    adjusting = true
                    editor.beginInteraction("Adjust \(label)")
                } else {
                    finishAdjustment()
                }
            }
            .labelsHidden()
        }
    }

    private func finishAdjustment() {
        guard adjusting else { return }
        adjusting = false
        editor.endInteraction(undo: undo)
    }
}

extension WallpaperAdjustment {
    fileprivate var symbol: String {
        switch self {
        case .complexity: "square.grid.3x3"
        case .symmetry: "arrow.left.and.right.righttriangle.left.righttriangle.right"
        case .saturation: "paintpalette"
        case .blur: "drop"
        case .grain: "circle.dotted"
        }
    }
}
