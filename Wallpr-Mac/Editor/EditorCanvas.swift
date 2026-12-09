import SwiftUI

struct EditorCanvas: View {
    @ObservedObject var editor: WallpaperEditor
    @Binding var previewDevice: WallpaperDevice?
    @Environment(\.undoManager) private var undo

    @State private var showsHandles = false
    @State private var showsWarp = false
    @State private var selectedBend = 0

    var body: some View {
        HStack(spacing: 0) {
        GeometryReader { proxy in
            VStack(spacing: 14) {
                if let previewDevice {
                    DeviceShowcase(device: previewDevice, composition: editor.composition, isEditing: editor.isEditing)
                        .id(previewDevice)
                        .frame(width: max(1, proxy.size.width - 44), height: max(1, proxy.size.height - 138))
                    previewOptions(previewDevice)
                } else {
                    let height = max(1, min((proxy.size.width - 48) / WallpaperCanvas.aspect, proxy.size.height - 86))
                    board(CGSize(width: height * WallpaperCanvas.aspect, height: height))
                }
            }
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        Divider()
        inspector
            .frame(width: 310)
        }
    }

    private func previewOptions(_ device: WallpaperDevice) -> some View {
        let isSelected = editor.composition.exportSize == device.size
        return HStack(spacing: 10) {
            Text(device.name).fontWeight(.medium)
            Text(device.size.pixelLabel)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            if device.size.cropsCanvas {
                Label("Cropped to fill", systemImage: "crop")
                    .foregroundStyle(.secondary)
            }
            Button(isSelected ? "Size Selected" : "Use This Size") {
                editor.change("Set Wallpaper Size", undo: undo) { $0.exportSize = device.size }
            }
            .disabled(isSelected)
            .help("Set the export size to \(device.size.pixelLabel) pixels")
        }
        .controlSize(.small)
        .font(.callout)
    }

    private func board(_ size: CGSize) -> some View {
        let corner = RoundedRectangle(cornerRadius: 16)
        return ZStack {
            GradientPreview(composition: editor.composition, isEditing: editor.isEditing)
                .contentShape(Rectangle())
                .onTapGesture { if editor.composition.generatorID == GradientGenerator.id && !showsWarp { showsHandles.toggle() } }
                .help(editor.composition.generatorID == GradientGenerator.id ?
                      (showsHandles ? "Click to hide shape handles" : "Click to edit the gradient") : "Wallpaper preview")
            if showsHandles && editor.composition.generatorID == GradientGenerator.id {
                GeometryHandles(editor: editor, size: size)
            }
            if showsWarp {
                WarpHandles(editor: editor, size: size, selectedBend: $selectedBend)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(corner)
        .overlay { corner.strokeBorder(.primary.opacity(0.13)).allowsHitTesting(false) }
        .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
    }

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(editor.composition.generatorID == GradientGenerator.id ? "Shape & Bend" :
                     (editor.composition.generatorID == WallpaperGeneration.wavesID ? "Waves & Bend" :
                     (editor.composition.generatorID == WallpaperGeneration.contoursID ? "Contours & Bend" : "Bend"))).font(.headline).padding(.horizontal, 16).padding(.top, 16)
                VStack(alignment: .leading, spacing: 10) {
                    if editor.composition.generatorID == GradientGenerator.id {
                        Picker("Shape", selection: shapeSelection) {
                            ForEach(GradientShapeSelection.allCases, id: \.self) { option in
                                Text(option.rawValue.capitalized).tag(option)
                            }
                        }
                    } else if editor.composition.generatorID == WallpaperGeneration.wavesID {
                        Picker("Wave Style", selection: waveStyle) {
                            ForEach(WaveStyle.allCases, id: \.self) { style in
                                Text(style.title).tag(style)
                            }
                        }
                    } else if editor.composition.generatorID == WallpaperGeneration.contoursID {
                        Picker("Contour Style", selection: contourStyle) {
                            ForEach(ContourStyle.allCases, id: \.self) { style in
                                Text(style.title).tag(style)
                            }
                        }
                    }
                    HStack {
                        if editor.composition.generatorID == GradientGenerator.id {
                            Button(showsHandles ? "Done Editing" : "Edit Shape") {
                                previewDevice = nil
                                showsWarp = false
                                showsHandles.toggle()
                            }
                        }
                        Button(showsWarp ? "Done Bending" : "Bend") {
                            previewDevice = nil
                            showsHandles = false
                            showsWarp.toggle()
                        }
                    }
                    HStack {
                        Button("Add Bend", systemImage: "plus") {
                            editor.change("Add Bend", undo: undo) {
                                let position = Double($0.extraWarps.count % 3) * 0.15 + 0.35
                                $0.extraWarps.append(ArtworkWarp(center: GradientPoint(x: position, y: 0.35)))
                            }
                            selectedBend = editor.composition.bends.count - 1
                            showsWarp = true
                            showsHandles = false
                            previewDevice = nil
                        }
                        .disabled(editor.composition.bends.count >= 8)
                        Button("Remove Bend", systemImage: "minus") {
                            editor.change("Remove Bend", undo: undo) { $0.removeBend(at: selectedBend) }
                            selectedBend = min(selectedBend, editor.composition.bends.count - 1)
                        }
                    }
                    Button("Reset All Bends") {
                        editor.change("Reset Bends", undo: undo) { $0.warp = ArtworkWarp(); $0.extraWarps = [] }
                        selectedBend = 0
                    }
                    .disabled(editor.composition.warp == ArtworkWarp() && editor.composition.extraWarps.isEmpty)
                    Text("Select a bend center, then drag its pull handle. Add up to eight bends.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(16)
                Divider()
                Text("Colors").font(.headline).padding(.horizontal, 16).padding(.top, 16)
                GradientColors(editor: editor)
                Divider()
                Text("Look").font(.headline).padding(.horizontal, 16).padding(.top, 16)
                WallpaperLook(editor: editor)
            }
        }
        .background(.regularMaterial)
        .accessibilityLabel("Wallpaper Inspector")
    }

    private var contourStyle: Binding<ContourStyle> {
        Binding {
            editor.composition.contourStyle
        } set: { style in
            editor.change("Change Contour Style", undo: undo) { $0.contourStyle = style }
        }
    }

    private var waveStyle: Binding<WaveStyle> {
        Binding {
            editor.composition.waveStyle
        } set: { style in
            editor.change("Change Wave Style", undo: undo) { $0.waveStyle = style }
        }
    }

    private var shapeSelection: Binding<GradientShapeSelection> {
        Binding {
            editor.composition.shapeSelection
        } set: { selection in
            editor.change("Change Gradient Shape", undo: undo) { $0.selectShape(selection) }
            showsHandles = selection != .random
            showsWarp = false
        }
    }
}

private struct WarpHandles: View {
    @ObservedObject var editor: WallpaperEditor
    @Environment(\.undoManager) private var undo
    let size: CGSize
    @Binding var selectedBend: Int

    var body: some View {
        let bends = editor.composition.bends
        let index = min(selectedBend, bends.count - 1)
        let warp = bends[index]
        let center = CGPoint(x: warp.center.x * size.width, y: warp.center.y * size.height)
        let pull = CGPoint(x: min(max(12, center.x + 42 + warp.dx * size.width), max(12, size.width - 12)),
                           y: min(max(12, center.y + warp.dy * size.height), max(12, size.height - 12)))
        ZStack {
            CanvasGuide { $0.addLines([center, pull]) }
            ForEach(Array(bends.enumerated()), id: \.offset) { number, bend in
                let point = CGPoint(x: bend.center.x * size.width, y: bend.center.y * size.height)
                CanvasHandle("Bend \(number + 1) Center", symbol: number == index ? "plus" : "circle.fill", point: point,
                             editor: editor, onSelect: { selectedBend = number }) { location in
                    selectedBend = number
                    editor.change("Move Bend Center", undo: undo) {
                        var updated = $0.bends[number]
                        updated.center = GradientPoint(x: (0.05...0.95).clamping(location.x / size.width),
                                                       y: (0.05...0.95).clamping(location.y / size.height))
                        $0.setBend(updated, at: number)
                    }
                }
            }
            CanvasHandle("Bend Pull", symbol: "arrow.up.left.and.arrow.down.right", point: pull, editor: editor) { location in
                editor.change("Pull Artwork", undo: undo) {
                    var updated = $0.bends[index]
                    updated.dx = (-0.5...0.5).clamping((location.x - center.x - 42) / size.width)
                    updated.dy = (-0.5...0.5).clamping((location.y - center.y) / size.height)
                    $0.setBend(updated, at: index)
                }
            }
        }
    }
}

private struct GeometryHandles: View {
    @ObservedObject var editor: WallpaperEditor
    @Environment(\.undoManager) private var undo
    let size: CGSize

    var body: some View {
        let map = CanvasCoordinates(framing: editor.composition.framing, size: size)
        switch editor.composition.gradient.geometry {
        case let .linear(start, end):
            let first = map.screen(start)
            let last = map.screen(end)
            ZStack {
                CanvasGuide { $0.addLines([first, last]) }
                handle("Gradient Start", point: first) { .linear(start: map.artwork($0), end: end) }
                handle("Gradient End", point: last) { .linear(start: start, end: map.artwork($0)) }
            }

        case let .radial(center, radius):
            let middle = map.screen(center)
            let diagonal = hypot(size.width, size.height) * editor.composition.framing.scale
            let scaledRadius = radius * diagonal
            let direction = middle.x > size.width / 2 ? -1.0 : 1.0
            let room = max(middle.x, size.width - middle.x) - 13
            let edge = CGPoint(x: middle.x + direction * min(scaledRadius / 2, room), y: middle.y)
            ZStack {
                CanvasGuide { path in
                    path.addLines([middle, edge])
                    path.addEllipse(in: CGRect(x: middle.x - scaledRadius, y: middle.y - scaledRadius,
                                               width: scaledRadius * 2, height: scaledRadius * 2))
                }
                handle("Gradient Center", point: middle, symbol: "plus") {
                    .radial(center: map.artwork($0), radius: radius)
                }
                handle("Gradient Radius", point: edge, symbol: "arrow.left.and.right") { location in
                    let distance = min(room, hypot(location.x - middle.x, location.y - middle.y))
                    let radius = distance * 2 / diagonal
                    return .radial(center: center, radius: GradientGeometry.radiusRange.clamping(radius))
                }
            }

        case let .angular(center, angle, sweep):
            let middle = map.screen(center)
            let turn = editor.composition.framing.rotation / 360
            let first = polarPoint(around: middle, turns: angle + turn, distance: size.height * 0.19)
            let visibleSweep = GradientGeometry.editableSweepRange.clamping(sweep)
            let last = polarPoint(around: middle, turns: angle + turn + visibleSweep, distance: size.height * 0.25)
            ZStack {
                CanvasGuide { $0.addLines([first, middle, last]) }
                handle("Gradient Center", point: middle, symbol: "plus") {
                    .angular(center: map.artwork($0), startAngle: angle, sweep: sweep)
                }
                handle("Gradient Start Angle", point: first) { location in
                    let start = normalizedTurn(atan2(location.y - middle.y, location.x - middle.x) / (2 * .pi) - turn)
                    return .angular(center: center, startAngle: start, sweep: sweep)
                }
                handle("Gradient Sweep", point: last, symbol: "arrow.clockwise") { location in
                    let end = atan2(location.y - middle.y, location.x - middle.x) / (2 * .pi) - turn
                    let difference = normalizedTurn(end - angle)
                    // Keep the handle on the same side of the start when crossing it.
                    let unwrapped = difference + (visibleSweep - difference).rounded()
                    return .angular(center: center, startAngle: angle,
                                    sweep: GradientGeometry.editableSweepRange.clamping(unwrapped))
                }
            }
        }
    }

    private func handle(_ label: String, point: CGPoint, symbol: String = "circle.fill",
                        update: @escaping (CGPoint) -> GradientGeometry) -> some View {
        CanvasHandle(label, symbol: symbol, point: point, editor: editor) { location in
            editor.change(label, undo: undo) { $0.gradient.geometry = update(location) }
        }
    }

    private func polarPoint(around center: CGPoint, turns: Double, distance: Double) -> CGPoint {
        let angle = turns * 2 * .pi
        let x = cos(angle)
        let y = sin(angle)
        let edgeX = x < 0 ? 13 : size.width - 13
        let edgeY = y < 0 ? 13 : size.height - 13
        let roomX = abs(x) > 0.0001 ? (edgeX - center.x) / x : distance
        let roomY = abs(y) > 0.0001 ? (edgeY - center.y) / y : distance
        let reach = max(10, min(distance, roomX, roomY))
        return CGPoint(x: center.x + x * reach, y: center.y + y * reach)
    }

    private func normalizedTurn(_ turns: Double) -> Double { turns - floor(turns) }
}

private struct CanvasCoordinates {
    let size: CGSize
    let mapping: ArtworkMapping

    init(framing: ArtworkTransform, size: CGSize) {
        self.size = size
        mapping = framing.mapping(aspect: size.width / size.height)
    }

    func screen(_ artwork: GradientPoint) -> CGPoint {
        let point = mapping.canvasPoint(artwork)
        return CGPoint(x: point.x * size.width, y: point.y * size.height)
    }

    func artwork(_ screen: CGPoint) -> GradientPoint {
        let x = (0.03...0.97).clamping(screen.x / size.width)
        let y = (0.03...0.97).clamping(screen.y / size.height)
        return mapping.artworkPoint(GradientPoint(x: x, y: y)).bounded()
    }
}

private struct CanvasGuide: View {
    let draw: (inout Path) -> Void

    var body: some View {
        let path = Path(draw)
        path.stroke(.black.opacity(0.7), lineWidth: 3)
            .overlay { path.stroke(.white.opacity(0.9), lineWidth: 1) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct CanvasHandle: View {
    let label: String
    let symbol: String
    let point: CGPoint
    let editor: WallpaperEditor
    let onSelect: () -> Void
    let onChange: (CGPoint) -> Void

    @Environment(\.undoManager) private var undo
    @State private var start: CGPoint?
    @GestureState private var dragging = false
    @FocusState private var focused: Bool

    init(_ label: String, symbol: String, point: CGPoint, editor: WallpaperEditor, onSelect: @escaping () -> Void = {},
         onChange: @escaping (CGPoint) -> Void) {
        self.label = label
        self.symbol = symbol
        self.point = point
        self.editor = editor
        self.onSelect = onSelect
        self.onChange = onChange
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.black)
            .frame(width: 23, height: 23)
            .background(.white, in: Circle())
            .overlay {
                Circle().strokeBorder(focused ? Color.accentColor : .black.opacity(0.65), lineWidth: focused ? 2 : 1)
            }
            .contentShape(Circle())
            .focusable()
            .focused($focused)
            .onMoveCommand(perform: nudge)
            .onTapGesture(perform: onSelect)
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .updating($dragging) { _, active, _ in active = true }
                .onChanged { gesture in
                    if start == nil {
                        onSelect()
                        start = point
                        editor.beginInteraction(label)
                    }
                    if let start {
                        onChange(CGPoint(x: start.x + gesture.translation.width, y: start.y + gesture.translation.height))
                    }
                }
                .onEnded { _ in finishDrag() }
            )
            .onChange(of: dragging) { _, active in if !active { finishDrag() } }
            .onDisappear(perform: finishDrag)
            .help(label)
            .accessibilityLabel(label)
            .accessibilityHint("Use the arrow keys or VoiceOver actions to move this handle.")
            .accessibilityActions {
                Button("Move Left") { nudge(.left) }
                Button("Move Right") { nudge(.right) }
                Button("Move Up") { nudge(.up) }
                Button("Move Down") { nudge(.down) }
            }
            .position(point)
    }

    private func finishDrag() {
        guard start != nil else { return }
        start = nil
        editor.endInteraction(undo: undo)
    }

    private func nudge(_ direction: MoveCommandDirection) {
        var target = point
        switch direction {
        case .left: target.x -= 4
        case .right: target.x += 4
        case .up: target.y -= 4
        case .down: target.y += 4
        @unknown default: return
        }
        onChange(target)
    }
}
