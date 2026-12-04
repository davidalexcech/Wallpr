import SwiftUI

struct WallpaperLook: View {
    @ObservedObject var editor: WallpaperEditor
    @Environment(\.undoManager) private var undo
    @State private var adjusting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            ForEach(WallpaperAdjustment.allCases, id: \.self) { adjustment in
                slider(for: adjustment)
            }
        }
        .padding(16)
        .frame(width: 235)
        .onDisappear(perform: finishAdjustment)
    }

    private func slider(for adjustment: WallpaperAdjustment) -> some View {
        let label = adjustment == .saturation ? "Color" : adjustment.rawValue.capitalized
        let locked = editor.composition.adjustments.locks.contains(adjustment)
        let value = Binding {
            editor.composition.adjustments[adjustment]
        } set: { value in
            editor.change("Adjust \(label)", undo: undo) { $0.adjustments[adjustment] = value }
        }

        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label)
                Spacer()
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
                .help(locked ? "Let new wallpapers reset this setting" : "Keep this setting for new wallpapers")
            }

            Slider(value: value, in: adjustment.range, step: 1) {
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
