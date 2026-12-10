import SwiftUI

struct WallpaperLook: View {
    @ObservedObject var editor: WallpaperEditor
    @Environment(\.undoManager) private var undo
    @State private var adjusting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Picker("Tone", selection: Binding(
                get: { editor.composition.adjustments.tone ?? .default },
                set: { tone in editor.change("Change Tone", undo: undo) { $0.adjustments.tone = tone } }
            )) {
                Text("Default").tag(WallpaperTone.default)
                Text("Dark").tag(WallpaperTone.dark)
                Text("Light").tag(WallpaperTone.light)
            }
            .pickerStyle(.segmented)
            .help("Choose a darker or lighter palette")
            ForEach(WallpaperAdjustment.allCases.filter { $0 != .brightness }, id: \.self) { adjustment in
                slider(for: adjustment)
            }
            Button("Reset Look") {
                finishAdjustment()
                editor.change("Reset Look", undo: undo) {
                    $0.setSymmetry(0)
                    $0.adjustments.resetValues()
                }
            }
            .disabled(WallpaperAdjustment.allCases.filter { $0 != .brightness }.allSatisfy { editor.composition.adjustments[$0] == 0 })
            .help("Reset all look values while keeping their locks")
        }
        .padding(16)
        .onDisappear(perform: finishAdjustment)
    }

    private func slider(for adjustment: WallpaperAdjustment) -> some View {
        let label = adjustment == .saturation ? "Color" : adjustment.rawValue.capitalized
        let locked = editor.composition.adjustments.locks.contains(adjustment)
        let value = Binding {
            editor.composition.adjustments[adjustment]
        } set: { value in
            editor.change("Adjust \(label)", undo: undo) {
                if adjustment == .symmetry { $0.setSymmetry(value) }
                else { $0.adjustments[adjustment] = value }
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
