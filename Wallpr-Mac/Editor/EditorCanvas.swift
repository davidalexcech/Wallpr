import SwiftUI

struct EditorCanvas: View {
    @ObservedObject var editor: WallpaperEditor
    @Binding var previewDevice: WallpaperDevice?
    let inspectorVisible: Bool
    let isSaving: Bool
    let save: () -> Void
    @Environment(\.undoManager) private var undo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showsHandles = false
    @State private var showsBrush = false
    @State private var showsArtworkEdit = false
    @State private var selectedStroke: UUID?
    @State private var brushRadius = 0.1
    @State private var inspectorTab = InspectorTab.appearance
    @State private var selectedObject: UUID?
    @State private var previewPalette: [GradientStop]?
    @State private var canvasZoom = 1.0
    @State private var zoomStart: Double?

    private var displayedComposition: WallpaperComposition {
        var composition = editor.composition
        if let previewPalette { GradientPalette.apply(previewPalette, to: &composition) }
        return composition
    }

    private enum InspectorTab: String, CaseIterable {
        case appearance = "Appearance"
        case edit = "Shape & Edit"
    }

    var body: some View {
        HStack(spacing: 0) {
            GeometryReader { proxy in
                VStack(spacing: 4) {
                    if let device = previewDevice {
                        VStack(spacing: 10) {
                            DeviceShowcase(
                                device: device, composition: displayedComposition.fitted(for: device),
                                isEditing: editor.isEditing || previewPalette != nil
                            )
                            .frame(width: max(1, proxy.size.width * 0.78), height: max(1, proxy.size.height * 0.78))
                            Label(device.name, systemImage: device.symbol)
                                .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    } else {
                        let height =
                            max(1, min((proxy.size.width - 48) / WallpaperCanvas.aspect, proxy.size.height - 106))
                            * canvasZoom
                        ScrollView(canvasZoom > 1 ? [.horizontal, .vertical] : []) {
                            board(CGSize(width: height * WallpaperCanvas.aspect, height: height))
                                .padding(20)
                                .frame(minWidth: max(1, proxy.size.width), minHeight: max(1, proxy.size.height - 58))
                        }
                        .frame(width: proxy.size.width, height: max(1, proxy.size.height - 58))
                        .simultaneousGesture(
                            MagnificationGesture()
                                .onChanged { scale in
                                    if zoomStart == nil { zoomStart = canvasZoom }
                                    canvasZoom = min(4, max(1, (zoomStart ?? 1) * scale))
                                }
                                .onEnded { _ in zoomStart = nil })
                    }
                    CanvasDock(editor: editor, zoom: $canvasZoom, device: previewDevice, isSaving: isSaving, save: save)
                        .padding(.bottom, 12)
                }
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
            .background { CanvasBackdrop(stops: displayedComposition.gradient.stops, editing: editor.isEditing) }
            if inspectorVisible {
                Divider()
                if let device = previewDevice {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            Label(device.name, systemImage: device.symbol).font(.title3.weight(.semibold))
                            DeviceFitControls(editor: editor, device: device)
                            Divider()
                            DeviceLookControls(editor: editor, device: device)
                        }.padding(16)
                    }.frame(width: 310)
                } else {
                    inspector.frame(width: 310)
                        .transition(reduceMotion ? .identity : .move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: previewDevice)
        .onChange(of: inspectorVisible) { _, visible in
            if !visible { clearCanvasTools() }
        }
        .onChange(of: inspectorTab) { _, tab in
            if tab == .appearance { clearCanvasTools() }
        }
        .onChange(of: editor.composition.generatorID) { _, _ in
            clearCanvasTools()
            selectedStroke = nil
        }
    }

    private func clearCanvasTools() {
        showsHandles = false
        showsBrush = false
        showsArtworkEdit = false
        selectedObject = nil
    }

    private func board(_ size: CGSize) -> some View {
        let corner = RoundedRectangle(cornerRadius: 16)
        return ZStack {
            GradientPreview(composition: displayedComposition, isEditing: editor.isEditing || previewPalette != nil)
                .contentShape(Rectangle())
                .onTapGesture {
                    if editor.composition.generatorID == GradientGenerator.id && !showsBrush && !showsArtworkEdit {
                        showsHandles.toggle()
                    }
                }
                .help(
                    editor.composition.generatorID == GradientGenerator.id
                        ? (showsHandles ? "Click to hide shape handles" : "Click to edit the gradient")
                        : "Wallpaper preview")
            if showsHandles && editor.composition.generatorID == GradientGenerator.id {
                GeometryHandles(editor: editor, size: size)
            }
            if showsArtworkEdit {
                ArtworkHandles(editor: editor, size: size)
            }
            if inspectorVisible, inspectorTab == .edit,
                editor.composition.generatorID == WallpaperGeneration.radiantCoreID,
                !showsBrush, !showsArtworkEdit
            {
                RadiantCenterHandle(editor: editor, size: size)
            }
            if inspectorTab == .edit, let selectedObject, !showsBrush, !showsArtworkEdit,
                editor.composition.objects?.contains(where: { $0.id == selectedObject }) == true
            {
                ObjectHandles(editor: editor, size: size, id: selectedObject)
            }
            if showsBrush {
                BrushCanvas(editor: editor, size: size, radius: brushRadius, selected: $selectedStroke)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(corner)
        .overlay { corner.strokeBorder(.primary.opacity(0.13)).allowsHitTesting(false) }
        .shadow(color: .black.opacity(0.20), radius: 14, y: 6)
    }

    private var inspector: some View {
        VStack(spacing: 0) {
            StudioTabs(
                selection: $inspectorTab,
                options: [
                    (.appearance, "Appearance", "slider.horizontal.3"),
                    (.edit, "Shape & Edit", "square.3.layers.3d"),
                ]
            )
            .padding(12)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if inspectorTab == .edit {
                        Label("Shape & Edit", systemImage: "square.and.pencil").font(.headline).padding(.horizontal, 16)
                            .padding(.top, 16)
                        LayerPanel(editor: editor, selectedObject: $selectedObject) { id in
                            previewDevice = nil
                            showsBrush = false
                            showsHandles = false
                            showsArtworkEdit = false
                            selectedObject = id
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            if editor.composition.generatorID == GradientGenerator.id {
                                Picker("Shape", selection: shapeSelection) {
                                    ForEach(GradientShapeSelection.allCases, id: \.self) { option in
                                        Text(option.rawValue.capitalized).tag(option)
                                    }
                                }

                            }
                            if editor.composition.generatorID == WallpaperGeneration.radiantCoreID {
                                Text("Drag the star on the canvas to move its light.")
                                    .font(.caption).foregroundStyle(.secondary)
                                Button("Center Star") {
                                    editor.change("Center Star", undo: undo) {
                                        $0.radiantCenter = GradientPoint(x: 0.5, y: 0.5)
                                    }
                                }
                            }
                            if editor.composition.generatorID == GradientGenerator.id {
                                Button(showsHandles ? "Done Editing Shape" : "Edit Gradient Shape") {
                                    previewDevice = nil
                                    showsBrush = false
                                    showsArtworkEdit = false
                                    showsHandles.toggle()
                                }
                            }
                            Divider().padding(.vertical, 4)
                            Label("Artwork", systemImage: "move.3d").font(.subheadline.weight(.semibold))
                            Button(showsArtworkEdit ? "Done Editing Artwork" : "Move, Rotate & Scale") {
                                previewDevice = nil
                                showsHandles = false
                                showsBrush = false
                                showsArtworkEdit.toggle()
                            }
                            Button("Reset Artwork Transform", systemImage: "arrow.uturn.backward") {
                                editor.change("Reset Artwork Transform", undo: undo) { $0.framing = ArtworkTransform() }
                            }
                            .disabled(editor.composition.framing == ArtworkTransform())
                            Text("Transform the whole artwork with the canvas handles.")
                                .font(.caption).foregroundStyle(.secondary)
                            Divider().padding(.vertical, 4)
                            Label("Bend Brush", systemImage: "paintbrush").font(.subheadline.weight(.semibold))
                            Button(
                                showsBrush ? "Done Painting" : "Paint Bends",
                                systemImage: showsBrush ? "checkmark" : "paintbrush.pointed"
                            ) {
                                previewDevice = nil
                                showsHandles = false
                                showsArtworkEdit = false
                                showsBrush.toggle()
                            }
                            HStack {
                                Text("Brush Size")
                                Slider(value: $brushRadius, in: 0.02...0.25)
                                    .accessibilityLabel("Brush size")
                            }
                            if !editor.composition.brushStrokes.isEmpty {
                                Picker("Stroke", selection: $selectedStroke) {
                                    Text("Select a stroke").tag(nil as UUID?)
                                    ForEach(Array(editor.composition.brushStrokes.enumerated()), id: \.element.id) {
                                        index, stroke in
                                        Text("Stroke \(index + 1)").tag(Optional(stroke.id))
                                    }
                                }
                                if let id = selectedStroke,
                                    let stroke = editor.composition.brushStrokes.first(where: { $0.id == id })
                                {
                                    HStack {
                                        Text("Size")
                                        Slider(
                                            value: strokeValue(id, keyPath: \.radius), in: 0.02...0.25,
                                            onEditingChanged: { strokeEditing($0, title: "Resize Brush Stroke") }
                                        )
                                        .accessibilityLabel("Selected stroke size")
                                    }
                                    HStack {
                                        Text("Strength")
                                        Slider(
                                            value: strokeValue(id, keyPath: \.strength), in: 0...2,
                                            onEditingChanged: { strokeEditing($0, title: "Adjust Brush Strength") }
                                        )
                                        .accessibilityLabel("Selected stroke strength")
                                    }
                                    Button("Delete Stroke", systemImage: "trash") {
                                        editor.change("Delete Brush Stroke", undo: undo) {
                                            $0.brushStrokes.removeAll { $0.id == stroke.id }
                                        }
                                        selectedStroke = nil
                                    }
                                }
                            }
                            Text(
                                editor.composition.brushStrokes.count >= 24
                                    ? "The brush supports up to 24 strokes. Delete a stroke to paint another."
                                    : "Drag across the artwork to paint a bend. Select a stroke to change it later."
                            )
                            .font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(16)
                    } else {
                        GeneratorControls(editor: editor, shapeSelection: shapeSelection)
                        if WallpaperGeneration.usesEditablePalette(editor.composition.generatorID) {
                            InspectorSection("Colors", symbol: "swatchpalette", tint: .pink) {
                                GradientColors(editor: editor, previewPalette: $previewPalette)
                            }
                        }
                        InspectorSection("Look", symbol: "dial.medium", tint: .indigo) {
                            WallpaperLook(editor: editor)
                        }
                    }
                }.padding(.top, 10)
            }
        }
        .background(.thinMaterial)
        .accessibilityLabel("Wallpaper Inspector")
    }

    private func strokeValue(_ id: UUID, keyPath: WritableKeyPath<BrushStroke, Double>) -> Binding<Double> {
        Binding {
            editor.composition.brushStrokes.first(where: { $0.id == id })?[keyPath: keyPath] ?? 0
        } set: { value in
            editor.change("Adjust Brush Stroke", undo: undo) {
                if let index = $0.brushStrokes.firstIndex(where: { $0.id == id }) {
                    $0.brushStrokes[index][keyPath: keyPath] = value
                }
            }
        }
    }

    private func strokeEditing(_ editing: Bool, title: String) {
        if editing { editor.beginInteraction(title) } else { editor.endInteraction(undo: undo) }
    }

    private var shapeSelection: Binding<GradientShapeSelection> {
        Binding {
            editor.composition.shapeSelection
        } set: { selection in
            editor.change("Change Gradient Shape", undo: undo) { $0.selectShape(selection) }
            showsHandles = selection != .random
            showsBrush = false
            showsArtworkEdit = false
        }
    }
}
