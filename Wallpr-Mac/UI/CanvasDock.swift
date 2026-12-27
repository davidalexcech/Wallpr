import SwiftUI

extension WallpaperGenerationAction {
    var symbol: String {
        switch self {
        case .newWallpaper: "sparkles"
        case .newColors: "paintpalette.fill"
        case .newVariation: "shuffle"
        case .flipColors: "arrow.left.arrow.right"
        case .differentGenerator: "square.grid.2x2"
        }
    }
}

struct CanvasDock: View {
    @ObservedObject var editor: WallpaperEditor
    @Binding var zoom: Double
    let device: WallpaperDevice?
    let isSaving: Bool
    let save: () -> Void
    @State private var colorPulse = 0
    @State private var variationPulse = 0
    @Environment(\.undoManager) private var undo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                if WallpaperGeneration.usesEditablePalette(editor.composition.generatorID) {
                    action(.newColors, tint: .pink, pulse: $colorPulse)
                }
                action(.newVariation, tint: .indigo, pulse: $variationPulse)
                Divider().frame(height: 17)
                Button(action: save) {
                    Label("Save to Library", systemImage: "bookmark")
                        .labelStyle(.iconOnly).frame(width: 32, height: 30)
                        .contentShape(Capsule())
                }
                .help("Save to Library (⇧⌘S)").keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(isSaving)
            }
            .padding(.horizontal, 7).frame(height: 42)
            .wallprGlass(in: Capsule())

            if device == nil {
                HStack(spacing: 8) {
                    Button("Zoom Out", systemImage: "minus.magnifyingglass") { setZoom(zoom - 0.25) }
                        .disabled(zoom <= 1).help("Zoom out")
                    Slider(value: $zoom, in: 1...4, step: 0.25)
                        .frame(width: 90).controlSize(.small).accessibilityLabel("Canvas zoom")
                    Button("Zoom In", systemImage: "plus.magnifyingglass") { setZoom(zoom + 0.25) }
                        .disabled(zoom >= 4).help("Zoom in")
                    Divider().frame(height: 17)
                    Button("\(Int(zoom * 100))%") { setZoom(1) }
                        .font(.callout.weight(.semibold).monospacedDigit()).frame(width: 40)
                        .keyboardShortcut("0").help("Fit canvas (⌘0)")
                }
                .labelStyle(.iconOnly)
                .padding(.horizontal, 15).frame(height: 42)
                .wallprGlass(in: Capsule())
            }
        }
        .buttonStyle(.plain)
        .fixedSize()
    }

    private func action(_ action: WallpaperGenerationAction, tint: Color, pulse: Binding<Int>) -> some View {
        Button {
            if !reduceMotion { pulse.wrappedValue += 1 }
            editor.generate(action, undo: undo)
        } label: {
            Image(systemName: action.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint.gradient)
                .symbolEffect(
                    .bounce, options: .nonRepeating, value: pulse.wrappedValue
                )
                .frame(width: 32, height: 30).contentShape(Capsule())
        }
        .help(action.title).accessibilityLabel(action.title)
        .disabled(editor.isEditing)
    }

    private func setZoom(_ value: Double) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            zoom = min(4, max(1, value))
        }
    }
}

struct CanvasBackdrop: View {
    let stops: [GradientStop]
    let editing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            if !reduceTransparency {
                LinearGradient(
                    colors: [
                        stops.first?.color.swiftUIColor ?? .clear, .clear,
                        stops.last?.color.swiftUIColor ?? .clear,
                    ],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .opacity(0.24)
                .animation(reduceMotion || editing ? nil : .easeInOut(duration: 0.35), value: stops)
            }
        }
    }
}
