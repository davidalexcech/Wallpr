import AppKit
import SwiftUI

struct GradientColors: View {
    @ObservedObject var editor: WallpaperEditor
    @Environment(\.undoManager) private var undo

    @State private var selectedID: GradientStop.ID?
    @State private var showsPalettes = false
    @State private var paletteSearch = ""
    @State private var dragStart: GradientStop?
    @GestureState private var dragging = false
    @FocusState private var focusedID: GradientStop.ID?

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
            if let selected {
                Stepper(value: Binding(
                    get: { selected.position * 100 },
                    set: { move(selected.id, to: $0 / 100) }
                ), in: 0...100, step: 1) {
                    HStack {
                        Text("Position")
                        Spacer()
                        Text(selected.position, format: .percent.precision(.fractionLength(0...1)))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityValue(Text(selected.position, format: .percent.precision(.fractionLength(0...1))))
                .help("Adjust the selected color’s position")
            }
            Button("Distribute Colors Evenly") {
                editor.change("Distribute Colors", undo: undo) { $0.gradient.distributeStops() }
            }
            .help("Space the colors evenly across the gradient")
            if showsPalettes { palettes }
        }
        .padding(14)
        .onChange(of: focusedID) { _, id in
            if let id { selectedID = id }
        }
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
                    stopHandle(stop, number: index + 1, track: track)
                        .position(x: inset + stop.position * track, y: 24)
                        .zIndex(selected?.id == stop.id ? 1 : 0)
                }
            }
        }
        .frame(height: 37)
        .onChange(of: dragging) { _, active in if !active { finishStopDrag() } }
        .onDisappear(perform: finishStopDrag)
    }

    private func stopHandle(_ stop: GradientStop, number: Int, track: Double) -> some View {
        let isSelected = selected?.id == stop.id
        let isFocused = focusedID == stop.id
        return Button {
            selectedID = stop.id
            focusedID = stop.id
        } label: {
            Circle()
                .fill(stop.color.swiftUIColor)
                .overlay {
                    Circle().strokeBorder(.white, lineWidth: 2)
                    if isSelected {
                        Circle().strokeBorder(Color.accentColor, lineWidth: 2).padding(-2)
                    }
                    if isFocused {
                        Circle().strokeBorder(.primary, style: StrokeStyle(lineWidth: 1, dash: [2, 2])).padding(-4)
                    }
                }
                .shadow(color: .black.opacity(0.45), radius: 2)
                .frame(width: 19, height: 19)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusable()
        .focused($focusedID, equals: stop.id)
        .onKeyPress(keys: [.leftArrow, .rightArrow]) { press in
            let step = press.modifiers.contains(.option) ? 0.001 : 0.01
            nudge(stop.id, by: press.key == .leftArrow ? -step : step)
            return .handled
        }
        .highPriorityGesture(DragGesture(minimumDistance: 3, coordinateSpace: .global)
            .updating($dragging) { _, active, _ in active = true }
            .onChanged { gesture in
                if dragStart == nil {
                    dragStart = stop
                    selectedID = stop.id
                    editor.beginInteraction("Move Color")
                }
                if let dragStart, dragStart.id == stop.id {
                    move(stop.id, to: dragStart.position + gesture.translation.width / track)
                }
            }
            .onEnded { _ in finishStopDrag() }
        )
        .help("Drag or press the arrow keys to move this color. Hold Option for finer steps.")
        .accessibilityLabel("Color \(number)")
        .accessibilityValue(Text(stop.position, format: .percent.precision(.fractionLength(0...1))))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Select this color to recolor it. Adjust its position with the arrow keys or VoiceOver actions.")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: nudge(stop.id, by: 0.01)
            case .decrement: nudge(stop.id, by: -0.01)
            @unknown default: break
            }
        }
    }

    private var palettes: some View {
        let query = paletteSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = GradientPalette.starter.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
        return VStack(spacing: 6) {
            TextField("Search palettes", text: $paletteSearch)
                .textFieldStyle(.roundedBorder)
            if matches.isEmpty {
                Text("No matching palettes")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 3) {
                        ForEach(matches) { palette in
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

    private func move(_ id: GradientStop.ID, to position: Double) {
        editor.change("Move Color", undo: undo) { $0.gradient.moveStop(id, to: position) }
    }

    private func nudge(_ id: GradientStop.ID, by delta: Double) {
        guard let stop = stops.first(where: { $0.id == id }) else { return }
        selectedID = id
        move(id, to: stop.position + delta)
    }

    private func finishStopDrag() {
        guard dragStart != nil else { return }
        dragStart = nil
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
