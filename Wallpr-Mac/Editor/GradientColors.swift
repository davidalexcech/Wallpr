import AppKit
import SwiftUI

struct GradientColors: View {
    @ObservedObject var editor: WallpaperEditor
    @Binding var previewPalette: [GradientStop]?
    @Environment(\.undoManager) private var undo

    @State private var selectedID: GradientStop.ID?
    @State private var showsPalettes = false
    @State private var paletteSearch = ""
    @State private var paletteCount = 0
    @State private var paletteTone: WallpaperTone? = nil
    @State private var hoveredPalette: Int?
    @State private var dragStart: GradientStop?
    @GestureState private var dragging = false
    @FocusState private var focusedID: GradientStop.ID?
    @FocusState private var focusedPalette: Int?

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
                    .popover(isPresented: $showsPalettes, arrowEdge: .trailing) { palettes }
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
        }
        .padding(14)
        .onChange(of: showsPalettes) { _, shown in
            if !shown { previewPalette = nil; hoveredPalette = nil; focusedPalette = nil }
        }
        .onChange(of: paletteSearch) { _, _ in previewPalette = nil; hoveredPalette = nil; focusedPalette = nil }
        .onChange(of: paletteCount) { _, _ in previewPalette = nil; hoveredPalette = nil; focusedPalette = nil }
        .onChange(of: paletteTone) { _, _ in previewPalette = nil; hoveredPalette = nil; focusedPalette = nil }
        .onChange(of: focusedPalette) { _, id in
            guard showsPalettes else { return }
            if let id, let palette = GradientPalette.catalog.first(where: { $0.id == id }) {
                previewPalette = palette.stops()
            } else if hoveredPalette == nil {
                previewPalette = nil
            }
        }
        .onDisappear { previewPalette = nil; hoveredPalette = nil }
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
        let matches = GradientPalette.filtered(search: paletteSearch, tone: paletteTone, colorCount: paletteCount)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Palettes").font(.title2.weight(.semibold))
                    Text("Find a color story for your wallpaper.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button { showsPalettes = false } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Close palettes")
                    .help("Close palettes")
            }
            HStack(spacing: 10) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search names or colors", text: $paletteSearch)
                        .textFieldStyle(.plain)
                    if !paletteSearch.isEmpty {
                        Button { paletteSearch = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Clear palette search")
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                Menu {
                    Button("Any number of colors") { paletteCount = 0 }
                    Divider()
                    Button("2 colors") { paletteCount = 2 }
                    Button("3 colors") { paletteCount = 3 }
                    Button("4 colors") { paletteCount = 4 }
                    Button("5 or more colors") { paletteCount = 5 }
                } label: {
                    Label(paletteCount == 0 ? "All colors" : (paletteCount == 5 ? "5+ colors" : "\(paletteCount) colors"),
                          systemImage: "slider.horizontal.3")
                }
                .fixedSize()
                .help("Filter by number of color stops")
            }
            Picker("Tone", selection: $paletteTone) {
                Text("All").tag(WallpaperTone?.none)
                ForEach(WallpaperTone.allCases, id: \.self) { tone in
                    Text(tone.title).tag(Optional(tone))
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help("Filter palettes by tone")
            HStack {
                Text("\(matches.count) \(matches.count == 1 ? "palette" : "palettes")")
                Spacer()
                Text("Hover or focus to preview · Select to apply")
            }
            .font(.caption).foregroundStyle(.secondary)
            if matches.isEmpty {
                VStack(spacing: 9) {
                    Text("No palettes found").font(.headline)
                    Text("Try a different name, color, or filter.").foregroundStyle(.secondary)
                    Button("Clear Filters") {
                        paletteSearch = ""
                        paletteTone = nil
                        paletteCount = 0
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        ForEach(WallpaperTone.allCases, id: \.self) { tone in
                            let section = matches.filter { $0.tone == tone }
                            if !section.isEmpty {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(tone.title).font(.headline)
                                    Text("\(section.count)").font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(.top, 2)
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                    ForEach(section) { palette in paletteCard(palette) }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 2).padding(.bottom, 4)
                }
                .id(paletteTone?.rawValue ?? "all")
            }
        }
        .padding(20)
        .frame(width: 610, height: 640)
    }

    private func paletteCard(_ palette: GradientPalette) -> some View {
        let isSelected = stops.map(\.color) == palette.colors
        return Button {
            previewPalette = nil
            editor.change("Apply \(palette.name)", undo: undo) { GradientPalette.apply(palette.stops(), to: &$0) }
            selectedID = nil
            showsPalettes = false
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                GradientSwatch(stops: palette.stops()).frame(height: 58)
                HStack(spacing: 5) {
                    Text(palette.name).lineLimit(1).fontWeight(.medium)
                    Spacer(minLength: 4)
                    if isSelected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
                }.font(.callout)
            }
            .padding(8)
            .background(hoveredPalette == palette.id || focusedPalette == palette.id ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.045),
                        in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.7) : Color.clear, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .focused($focusedPalette, equals: palette.id)
        .accessibilityLabel("\(palette.name), \(palette.tone.title), \(palette.colors.count) colors")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help("Preview \(palette.name); select to apply")
        .onHover { hovering in
            if hovering {
                hoveredPalette = palette.id
                previewPalette = palette.stops()
            } else if hoveredPalette == palette.id {
                hoveredPalette = nil
                previewPalette = focusedPalette.flatMap { id in GradientPalette.catalog.first { $0.id == id }?.stops() }
            }
        }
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
