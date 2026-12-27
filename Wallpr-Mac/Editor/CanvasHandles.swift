import SwiftUI

struct RadiantCenterHandle: View {
    @ObservedObject var editor: WallpaperEditor
    let size: CGSize
    @Environment(\.undoManager) private var undo

    var body: some View {
        let center = editor.composition.radiantCenter ?? PrismaticFlarePattern.defaultCenter(seed: editor.composition.gradient.seed)
        let mapping = editor.composition.framing.mapping(aspect: size.width / size.height)
        let position = mapping.canvasPoint(center)
        CanvasHandle("Move Star", symbol: "sparkle", point: CGPoint(x: position.x * size.width, y: position.y * size.height), editor: editor) { location in
            let point = mapping.artworkPoint(GradientPoint(x: location.x / size.width, y: location.y / size.height))
            editor.change("Move Star", undo: undo) {
                $0.radiantCenter = GradientPoint(x: (-2...3).clamping(point.x), y: (-2...3).clamping(point.y))
            }
        }
    }
}

struct ObjectHandles: View {
    @ObservedObject var editor: WallpaperEditor
    let size: CGSize
    let id: UUID
    @Environment(\.undoManager) private var undo

    var body: some View {
        if let object = editor.composition.objects?.first(where: { $0.id == id }), object.isVisible {
            let mapping = editor.composition.framing.mapping(aspect: size.width / size.height)
            let angle = object.rotation * .pi / 180
            let xFactor = object.kind == .planet && object.planetModel == .saturn ? 1.8 : 1.0
            let yFactor = 1.0
            let halfWidth = object.radius * xFactor
            let halfHeight = object.radius * yFactor
            let corners = [(-halfWidth, -halfHeight), (halfWidth, -halfHeight),
                           (halfWidth, halfHeight), (-halfWidth, halfHeight)].map { x, y in
                screen(GradientPoint(x: object.center.x + (x * cos(angle) - y * sin(angle)) / WallpaperCanvas.aspect,
                                     y: object.center.y + x * sin(angle) + y * cos(angle)), mapping: mapping)
            }
            let center = screen(object.center, mapping: mapping)
            let top = CGPoint(x: (corners[0].x + corners[1].x) / 2, y: (corners[0].y + corners[1].y) / 2)
            let length = max(1, hypot(top.x - center.x, top.y - center.y))
            let rotate = CGPoint(x: top.x + (top.x - center.x) / length * 24,
                                 y: top.y + (top.y - center.y) / length * 24)
            ZStack {
                CanvasGuide { path in
                    path.addLines(corners + [corners[0]])
                    path.addLines([top, rotate])
                }
                CanvasHandle("Move \(object.kind.title)", symbol: "arrow.up.and.down.and.arrow.left.and.right", point: center, editor: editor) { location in
                    let point = mapping.artworkPoint(GradientPoint(x: location.x / size.width, y: location.y / size.height))
                    update("Move Object") {
                        $0.center = GradientPoint(x: (-2...3).clamping(point.x), y: (-2...3).clamping(point.y))
                    }
                }
                CanvasHandle("Resize \(object.kind.title)", symbol: "arrow.up.left.and.arrow.down.right", point: corners[2], editor: editor) { location in
                    let distance = hypot(location.x - center.x, location.y - center.y)
                    let denominator = size.height * editor.composition.framing.scale * hypot(xFactor, yFactor)
                    update("Resize Object") { $0.radius = (0.02...1).clamping(distance / max(denominator, 0.001)) }
                }
                CanvasHandle("Rotate \(object.kind.title)", symbol: "rotate.right", point: rotate, editor: editor) { location in
                    let value = atan2(location.x - center.x, center.y - location.y) * 180 / .pi - editor.composition.framing.rotation
                    let normalized = value - floor((value + 180) / 360) * 360
                    update("Rotate Object") { $0.rotation = normalized }
                }
            }
        }
    }

    private func screen(_ point: GradientPoint, mapping: ArtworkMapping) -> CGPoint {
        let result = mapping.canvasPoint(point)
        return CGPoint(x: result.x * size.width, y: result.y * size.height)
    }

    private func update(_ name: String, _ change: (inout WallpaperObject) -> Void) {
        editor.change(name, undo: undo) {
            guard let index = $0.objects?.firstIndex(where: { $0.id == id }),
                  var object = $0.objects?[index] else { return }
            change(&object)
            $0.objects?[index] = object
        }
    }
}

struct BrushCanvas: View {
    @ObservedObject var editor: WallpaperEditor
    let size: CGSize
    let radius: Double
    @Binding var selected: UUID?
    @Environment(\.undoManager) private var undo
    @State private var activeID: UUID?
    @State private var lastPoint: GradientPoint?
    @GestureState private var dragging = false

    var body: some View {
        Rectangle().fill(.clear).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 2)
                .updating($dragging) { _, active, _ in active = true }
                .onChanged { gesture in
                    let point = normalized(gesture.location)
                    if activeID == nil {
                        guard editor.composition.brushStrokes.count < 24 else { return }
                        let stroke = BrushStroke(radius: radius)
                        activeID = stroke.id
                        selected = stroke.id
                        lastPoint = normalized(gesture.startLocation)
                        editor.beginInteraction("Paint Bend")
                        editor.change("Paint Bend", undo: undo) { $0.brushStrokes.append(stroke) }
                    }
                    guard let id = activeID, let previous = lastPoint else { return }
                    let dx = point.x - previous.x
                    let dy = point.y - previous.y
                    guard hypot(dx, dy) >= 0.002 else { return }
                    editor.change("Paint Bend", undo: undo) {
                        guard let index = $0.brushStrokes.firstIndex(where: { $0.id == id }) else { return }
                        let remaining = 128 - $0.brushStrokes[index].dabs.count
                        guard remaining > 0 else { return }
                        let steps = min(remaining, max(1, Int(ceil(hypot(dx, dy) / (radius * 0.3)))))
                        for step in 0..<steps {
                            let fraction = Double(step) / Double(steps)
                            let center = GradientPoint(x: previous.x + dx * fraction, y: previous.y + dy * fraction)
                            $0.brushStrokes[index].dabs.append(BrushDab(center: center,
                                dx: dx / Double(steps), dy: dy / Double(steps)))
                        }
                    }
                    lastPoint = point
                }
                .onEnded { _ in finish() }
            )
            .onChange(of: dragging) { _, active in if !active { finish() } }
            .onDisappear(perform: finish)
            .accessibilityLabel("Bend brush canvas")
            .accessibilityHint("Drag to paint a bend in the artwork.")
    }

    private func normalized(_ point: CGPoint) -> GradientPoint {
        GradientPoint(x: (0...1).clamping(point.x / size.width), y: (0...1).clamping(point.y / size.height))
    }

    private func finish() {
        guard let id = activeID else { return }
        if editor.composition.brushStrokes.first(where: { $0.id == id })?.dabs.isEmpty == true {
            editor.change("Paint Bend", undo: undo) { $0.brushStrokes.removeAll { $0.id == id } }
            selected = nil
        }
        activeID = nil
        lastPoint = nil
        editor.endInteraction(undo: undo)
    }
}

struct ArtworkHandles: View {
    @ObservedObject var editor: WallpaperEditor
    let size: CGSize
    @Environment(\.undoManager) private var undo

    var body: some View {
        let transform = editor.composition.framing
        let mapping = transform.mapping(aspect: size.width / size.height)
        let points = [GradientPoint(x: 0.2, y: 0.2), GradientPoint(x: 0.8, y: 0.2),
                      GradientPoint(x: 0.8, y: 0.8), GradientPoint(x: 0.2, y: 0.8)].map { point in
            let result = mapping.canvasPoint(point)
            return CGPoint(x: result.x * size.width, y: result.y * size.height)
        }
        let center = CGPoint(x: (0.5 + transform.x) * size.width, y: (0.5 + transform.y) * size.height)
        let top = CGPoint(x: (points[0].x + points[1].x) / 2, y: (points[0].y + points[1].y) / 2)
        let rotation = CGPoint(x: center.x + (top.x - center.x) * 1.18,
                               y: center.y + (top.y - center.y) * 1.18)
        ZStack {
            CanvasGuide { path in
                path.addLines(points + [points[0]])
                path.addLines([top, rotation])
            }
            CanvasHandle("Move Artwork", symbol: "arrow.up.and.down.and.arrow.left.and.right", point: center, editor: editor) { location in
                editor.change("Move Artwork", undo: undo) {
                    $0.framing.x = ArtworkTransform.offsetRange.clamping(location.x / size.width - 0.5)
                    $0.framing.y = ArtworkTransform.offsetRange.clamping(location.y / size.height - 0.5)
                }
            }
            CanvasHandle("Resize Artwork", symbol: "arrow.up.left.and.arrow.down.right", point: points[2], editor: editor) { location in
                let distance = hypot(location.x - center.x, location.y - center.y)
                editor.change("Resize Artwork", undo: undo) {
                    $0.framing.scale = ArtworkTransform.scaleRange.clamping(distance / (0.3 * hypot(size.width, size.height)))
                }
            }
            CanvasHandle("Rotate Artwork", symbol: "rotate.right", point: rotation, editor: editor) { location in
                let angle = atan2(location.x - center.x, center.y - location.y) * 180 / .pi
                editor.change("Rotate Artwork", undo: undo) { $0.framing.rotation = angle }
            }
        }
    }
}

struct GeometryHandles: View {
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
