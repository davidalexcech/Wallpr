import SwiftUI

struct WallpaperLook: View {
    @ObservedObject var editor: WallpaperEditor
    @Environment(\.undoManager) private var undo
    @State private var adjusting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if WallpaperGeneration.usesEditablePalette(editor.composition.generatorID) {
            Picker("Tone", selection: Binding(
                get: { editor.composition.adjustments.tone ?? .default },
                set: { tone in editor.change("Change Tone", undo: undo) {
                    $0.adjustments.tone = tone
                    $0.adjustments.toneIsPaletteFilter = true
                } }
            )) {
                Text("Default").tag(WallpaperTone.default)
                Text("Dark").tag(WallpaperTone.dark)
                Text("Light").tag(WallpaperTone.light)
                Text("OLED").tag(WallpaperTone.oled)
            }
            .pickerStyle(.segmented)
            .help("Choose which palettes New Wallpaper and New Colors can use")
            Text("Filters new wallpapers and colors")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            ForEach([WallpaperAdjustment.complexity, .symmetry], id: \.self) { slider(for: $0) }
            rotationSlider
            slider(for: .saturation)
            ForEach([WallpaperAdjustment.blur, .grain], id: \.self) { slider(for: $0) }
            if WallpaperGeneration.supportsGlassPanes(editor.composition.generatorID) {
                VStack(alignment: .leading) {
                    HStack { Text("Glass Panes"); Spacer(); Text("\(Int(editor.composition.adjustments.glassPanes))").monospacedDigit() }
                    Slider(value: Binding(get: { editor.composition.adjustments.glassPanes }, set: { value in
                        editor.change("Adjust Glass Panes", undo: undo) { $0.adjustments.glassPanes = value }
                    }), in: 0...80, step: 1) { Text("Glass Panes") } onEditingChanged: { editing in
                        if editing { adjusting = true; editor.beginInteraction("Adjust Glass Panes") }
                        else { finishAdjustment() }
                    }.labelsHidden()
                }
            }
            Button("Reset Look") {
                finishAdjustment()
                editor.change("Reset Look", undo: undo) {
                    $0.setSymmetry(0)
                    $0.adjustments.resetValues()
                    $0.adjustments.tone = .default
                    $0.adjustments.glassPanes = 0
                    $0.framing.rotation = 0
                }
            }
            .disabled(WallpaperAdjustment.allCases.filter { $0 != .brightness }.allSatisfy { editor.composition.adjustments[$0] == 0 } &&
                      (editor.composition.adjustments.tone == nil || editor.composition.adjustments.tone == .default) &&
                      editor.composition.adjustments.glassPanes == 0 && editor.composition.framing.rotation == 0)
            .help("Reset all look values while keeping their locks")
        }
        .padding(16)
        .onDisappear(perform: finishAdjustment)
    }

    private var rotationSlider: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Rotation")
                Spacer()
                Text("\(Int(editor.composition.framing.rotation))°").monospacedDigit().foregroundStyle(.secondary)
                Button {
                    finishAdjustment()
                    editor.change("Reset Rotation", undo: undo) { $0.framing.rotation = 0 }
                } label: { Image(systemName: "arrow.counterclockwise") }
                .buttonStyle(.borderless)
                .disabled(editor.composition.framing.rotation == 0)
                .accessibilityLabel("Reset Rotation")
            }
            Slider(value: Binding(get: { editor.composition.framing.rotation }, set: { rotation in
                editor.change("Rotate Artwork", undo: undo) { $0.framing.rotation = rotation }
            }), in: ArtworkTransform.rotationRange, step: 1) { Text("Rotation") } onEditingChanged: { editing in
                if editing { adjusting = true; editor.beginInteraction("Rotate Artwork") }
                else { finishAdjustment() }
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
                if adjustment == .symmetry { $0.setSymmetry(value) }
                else {
                    $0.adjustments[adjustment] = value
                    if adjustment == .grain { $0.adjustments.grainUsesExpandedRange = true }
                }
            }
        }

        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label)
                Spacer()
                Text(editor.composition.adjustments[adjustment], format: .number.precision(.fractionLength(0...2)))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(label) value")
                Button {
                    finishAdjustment()
                    editor.change("Reset \(label)", undo: undo) {
                        if adjustment == .symmetry { $0.setSymmetry(0) }
                        else { $0.adjustments[adjustment] = 0 }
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
                            if locked { $0.adjustments.locks.remove(adjustment) }
                            else { $0.adjustments.locks.insert(adjustment) }
                        }
                    } label: {
                        Image(systemName: locked ? "lock.fill" : "lock.open")
                            .foregroundStyle(locked ? Color.accentColor : Color.secondary)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(locked ? "Unlock \(label)" : "Lock \(label)")
                    .help(locked ? "Let new wallpapers change this setting" : "Keep this setting for new wallpapers")
                }
            }

            Slider(value: value, in: adjustment == .complexity && WallpaperGeneration.isSpace(editor.composition.generatorID) ? 0...200 : adjustment.range, step: 1) {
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
