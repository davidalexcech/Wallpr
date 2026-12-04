import AppKit
import SwiftUI

struct GradientColors: View {
    @ObservedObject var editor: WallpaperEditor
    @Environment(\.undoManager) private var undo

    @State private var selectedID: GradientStop.ID?
    @State private var showsPalettes = false
    @State private var draggingStop: GradientStop.ID?
    @GestureState private var dragging = false

    private var stops: [GradientStop] { editor.composition.gradient.stops }
    private var selected: GradientStop? { stops.first { $0.id == selectedID } ?? stops.first }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            stopRamp
            HStack(spacing: 10) {
                if let selected {
                    ColorPicker("Selected Color", selection: color(for: selected), supportsOpacity: false)
                        .labelsHidden()
                        .help("Change the selected color")
                }
                Button("Add Color", systemImage: "plus", action: addColor)
                    .labelStyle(.iconOnly)
                    .help("Add a color")
                Button("Remove Color", systemImage: "minus", action: removeColor)
                    .labelStyle(.iconOnly)
                    .disabled(stops.count <= 2)
                    .help("Remove the selected color")
                Button("Flip Colors", systemImage: "arrow.left.arrow.right") {
                    editor.generate(.flipColors, undo: undo)
                }
                .labelStyle(.iconOnly)
                .help("Flip Colors")
                Spacer()
                Button("Palettes", systemImage: "swatchpalette") { showsPalettes.toggle() }
                    .accessibilityValue(showsPalettes ? "Expanded" : "Collapsed")
            }
            .buttonStyle(.borderless)
            if showsPalettes { palettes }
        }
        .padding(14)
        .frame(width: 285)
    }

    private var stopRamp: some View {
        GeometryReader { proxy in
            let inset = 11.0
            let track = max(1, proxy.size.width - 2 * inset)
            ZStack(alignment: .topLeading) {
                GradientSwatch(stops: stops)
                    .frame(width: track, height: 24)
                    .position(x: proxy.size.width / 2, y: 12)

                ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                    Circle()
                        .fill(stop.color.swiftUIColor)
                        .overlay {
                            Circle().strokeBorder(.white, lineWidth: 2)
                            if selected?.id == stop.id {
                                Circle().strokeBorder(Color.accentColor, lineWidth: 2).padding(-2)
                            }
                        }
                        .shadow(color: .black.opacity(0.45), radius: 2)
                        .frame(width: 19, height: 19)
                        .onTapGesture { selectedID = stop.id }
                        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("gradient-ramp"))
                            .updating($dragging) { _, active, _ in active = true }
                            .onChanged { gesture in
                                if draggingStop == nil {
                                    selectedID = stop.id
                                    draggingStop = stop.id
                                    editor.beginInteraction("Move Color")
                                }
                                move(stop, to: (gesture.location.x - inset) / track)
                            }
                            .onEnded { _ in finishStopDrag() }
                        )
                        .accessibilityLabel("Color \(index + 1)")
                        .accessibilityValue(Text(stop.position, format: .percent.precision(.fractionLength(0))))
                        .accessibilityAddTraits(selected?.id == stop.id ? .isSelected : [])
                        .accessibilityAction { selectedID = stop.id }
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: move(stop, to: stop.position + 0.01)
                            case .decrement: move(stop, to: stop.position - 0.01)
                            @unknown default: break
                            }
                        }
                        .position(x: inset + stop.position * track, y: 24)
                        .zIndex(selected?.id == stop.id ? 1 : 0)
                }
            }
            .coordinateSpace(name: "gradient-ramp")
        }
        .frame(height: 37)
        .onChange(of: dragging) { _, active in if !active { finishStopDrag() } }
        .onDisappear(perform: finishStopDrag)
        .help("Select a color or drag it along the gradient")
    }

    private var palettes: some View {
        ScrollView {
            VStack(spacing: 3) {
                ForEach(GradientPalette.starter) { palette in
                    Button {
                        editor.change("Apply \(palette.name)", undo: undo) { $0.gradient.stops = palette.stops() }
                        selectedID = nil
                        showsPalettes = false
                    } label: {
                        HStack(spacing: 9) {
                            GradientSwatch(stops: palette.stops()).frame(width: 52, height: 16)
                            Text(palette.name)
                            Spacer()
                        }
                        .padding(3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .frame(height: 204)
    }

    private func color(for stop: GradientStop) -> Binding<Color> {
        Binding {
            stop.color.swiftUIColor
        } set: { newColor in
            guard let rgb = NSColor(newColor).usingColorSpace(.sRGB) else { return }
            let color = GradientColor(red: (0...1).clamping(rgb.redComponent), green: (0...1).clamping(rgb.greenComponent),
                                      blue: (0...1).clamping(rgb.blueComponent))
            editor.change("Change Color", undo: undo) { $0.gradient.recolorStop(stop.id, with: color) }
        }
    }

    private func addColor() {
        var id: GradientStop.ID?
        editor.change("Add Color", undo: undo) { id = $0.gradient.addStop() }
        selectedID = id
    }

    private func removeColor() {
        guard let selected else { return }
        editor.change("Remove Color", undo: undo) { $0.gradient.removeStop(selected.id) }
        selectedID = nil
    }

    private func move(_ stop: GradientStop, to position: Double) {
        editor.change("Move Color", undo: undo) { $0.gradient.moveStop(stop.id, to: position) }
    }

    private func finishStopDrag() {
        guard draggingStop != nil else { return }
        draggingStop = nil
        editor.endInteraction(undo: undo)
    }
}

struct GradientSwatch: View {
    let stops: [GradientStop]

    var body: some View {
        let ramp = GradientRamp(stops: stops)
        let samples = (0...24).map { index in
            let position = Double(index) / 24
            return Gradient.Stop(color: ramp.color(at: position).swiftUIColor, location: position)
        }
        RoundedRectangle(cornerRadius: 5)
            .fill(LinearGradient(stops: samples, startPoint: .leading, endPoint: .trailing))
            .accessibilityHidden(true)
    }
}

extension GradientColor {
    var swiftUIColor: Color { Color(red: red, green: green, blue: blue) }
}
