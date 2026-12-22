import SwiftUI

struct EditorCanvas: View {
    @ObservedObject var editor: WallpaperEditor
    @Binding var previewDevice: WallpaperDevice?
    var exportBusy: Bool
    var exportDevice: (WallpaperDevice) -> Void
    var exportAll: () -> Void
    var exportOriginal: () -> Void
    @Environment(\.undoManager) private var undo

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

    private var showsAppearancePicker: Bool {
        [GradientGenerator.id, WallpaperGeneration.prismsID, WallpaperGeneration.wavesID,
         WallpaperGeneration.causticsID, WallpaperGeneration.contoursID, WallpaperGeneration.magneticFieldsID, WallpaperGeneration.layeredPaperID,
         WallpaperGeneration.natureID, WallpaperGeneration.starfieldID, WallpaperGeneration.earthID]
            .contains(editor.composition.generatorID)
    }

    private enum InspectorTab: String, CaseIterable { case appearance = "Appearance", edit = "Shape & Edit" }

    var body: some View {
        HStack(spacing: 0) {
        GeometryReader { proxy in
            VStack(spacing: 14) {
                if previewDevice != nil {
                    DeviceWorkspace(editor: editor, composition: displayedComposition,
                                    exportBusy: exportBusy, exportDevice: exportDevice,
                                    exportAll: exportAll, exportOriginal: exportOriginal,
                                    done: { previewDevice = nil })
                        .frame(width: max(1, proxy.size.width - 24), height: max(1, proxy.size.height - 24))
                } else {
                    let height = max(1, min((proxy.size.width - 48) / WallpaperCanvas.aspect, proxy.size.height - 86)) * canvasZoom
                    ScrollView([.horizontal, .vertical]) {
                        board(CGSize(width: height * WallpaperCanvas.aspect, height: height))
                            .padding(20)
                            .frame(minWidth: max(1, proxy.size.width), minHeight: max(1, proxy.size.height - 52))
                    }
                    .frame(height: max(1, proxy.size.height - 52))
                    .simultaneousGesture(MagnificationGesture()
                        .onChanged { scale in
                            if zoomStart == nil { zoomStart = canvasZoom }
                            canvasZoom = min(4, max(1, (zoomStart ?? 1) * scale))
                        }
                        .onEnded { _ in zoomStart = nil })
                    HStack {
                        Button("Zoom Out", systemImage: "minus.magnifyingglass") { canvasZoom = max(1, canvasZoom - 0.25) }
                            .labelStyle(.iconOnly).disabled(canvasZoom <= 1)
                        Slider(value: $canvasZoom, in: 1...4, step: 0.25).frame(width: 140).accessibilityLabel("Canvas zoom")
                        Button("Zoom In", systemImage: "plus.magnifyingglass") { canvasZoom = min(4, canvasZoom + 0.25) }
                            .labelStyle(.iconOnly).disabled(canvasZoom >= 4)
                        Button("\(Int(canvasZoom * 100))%") { canvasZoom = 1 }.help("Fit canvas")
                    }
                    .controlSize(.small)
                }
            }
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        if previewDevice == nil {
            Divider()
            inspector.frame(width: 310)
        }
        }
    }

    private func board(_ size: CGSize) -> some View {
        let corner = RoundedRectangle(cornerRadius: 16)
        return ZStack {
            GradientPreview(composition: displayedComposition, isEditing: editor.isEditing || previewPalette != nil)
                .contentShape(Rectangle())
                .onTapGesture { if editor.composition.generatorID == GradientGenerator.id && !showsBrush && !showsArtworkEdit { showsHandles.toggle() } }
                .help(editor.composition.generatorID == GradientGenerator.id ?
                      (showsHandles ? "Click to hide shape handles" : "Click to edit the gradient") : "Wallpaper preview")
            if showsHandles && editor.composition.generatorID == GradientGenerator.id {
                GeometryHandles(editor: editor, size: size)
            }
            if showsArtworkEdit {
                ArtworkHandles(editor: editor, size: size)
            }
            if inspectorTab == .edit, let selectedObject, !showsBrush, !showsArtworkEdit,
               editor.composition.objects?.contains(where: { $0.id == selectedObject }) == true {
                ObjectHandles(editor: editor, size: size, id: selectedObject)
            }
            if showsBrush {
                BrushCanvas(editor: editor, size: size, radius: brushRadius, selected: $selectedStroke)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(corner)
        .overlay { corner.strokeBorder(.primary.opacity(0.13)).allowsHitTesting(false) }
        .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
    }

    private var inspector: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                inspectorButton(.appearance, symbol: "slider.horizontal.3", label: "Appearance")
                inspectorButton(.edit, symbol: "square.3.layers.3d", label: "Shape & Edit")
            }
            .padding(12)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if inspectorTab == .edit {
                Text("Shape & Edit").font(.headline).padding(.horizontal, 16).padding(.top, 16)
                layerPanel
                VStack(alignment: .leading, spacing: 10) {
                    if editor.composition.generatorID == GradientGenerator.id {
                        Picker("Shape", selection: shapeSelection) {
                            ForEach(GradientShapeSelection.allCases, id: \.self) { option in
                                Text(option.rawValue.capitalized).tag(option)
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
                    Text("Artwork").font(.subheadline.weight(.semibold))
                    Button(showsArtworkEdit ? "Done Editing Artwork" : "Move, Rotate & Scale") {
                        previewDevice = nil
                        showsHandles = false
                        showsBrush = false
                        showsArtworkEdit.toggle()
                    }
                    Button("Reset Artwork Transform") {
                        editor.change("Reset Artwork Transform", undo: undo) { $0.framing = ArtworkTransform() }
                    }
                    .disabled(editor.composition.framing == ArtworkTransform())
                    Text("Transform the whole artwork with the canvas handles.")
                        .font(.caption).foregroundStyle(.secondary)
                    Divider().padding(.vertical, 4)
                    Text("Bend Brush").font(.subheadline.weight(.semibold))
                    Button(showsBrush ? "Done Painting" : "Paint Bends") {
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
                            ForEach(Array(editor.composition.brushStrokes.enumerated()), id: \.element.id) { index, stroke in
                                Text("Stroke \(index + 1)").tag(Optional(stroke.id))
                            }
                        }
                        if let id = selectedStroke,
                           let stroke = editor.composition.brushStrokes.first(where: { $0.id == id }) {
                            HStack {
                                Text("Size")
                                Slider(value: strokeValue(id, keyPath: \.radius), in: 0.02...0.25,
                                       onEditingChanged: { strokeEditing($0, title: "Resize Brush Stroke") })
                                    .accessibilityLabel("Selected stroke size")
                            }
                            HStack {
                                Text("Strength")
                                Slider(value: strokeValue(id, keyPath: \.strength), in: 0...2,
                                       onEditingChanged: { strokeEditing($0, title: "Adjust Brush Strength") })
                                    .accessibilityLabel("Selected stroke strength")
                            }
                            Button("Delete Stroke", systemImage: "trash") {
                                editor.change("Delete Brush Stroke", undo: undo) { $0.brushStrokes.removeAll { $0.id == stroke.id } }
                                selectedStroke = nil
                            }
                        }
                    }
                    Text(editor.composition.brushStrokes.count >= 24 ?
                         "The brush supports up to 24 strokes. Delete a stroke to paint another." :
                         "Drag across the artwork to paint a bend. Select a stroke to change it later.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(16)
                    } else {
                if showsAppearancePicker {
                VStack(alignment: .leading, spacing: 10) {
                    if editor.composition.generatorID == GradientGenerator.id {
                        Picker("Shape", selection: shapeSelection) {
                            ForEach(GradientShapeSelection.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                        }
                    } else if editor.composition.generatorID == WallpaperGeneration.starfieldID {
                        Picker("Style", selection: Binding(
                            get: { editor.composition.starfieldStyle ?? .starfield },
                            set: { style in editor.change("Change Starfield Style", undo: undo) { $0.starfieldStyle = style } }
                        )) {
                            ForEach(StarfieldStyle.allCases, id: \.self) { style in Text(style.title).tag(style) }
                        }
                    } else if editor.composition.generatorID == WallpaperGeneration.earthID {
                        Toggle("Moon", isOn: Binding(
                            get: { (editor.composition.objects ?? []).contains { $0.kind == .planet && $0.planetModel == .moon } },
                            set: { enabled in
                                editor.change("Toggle Moon", undo: undo) { composition in
                                    if enabled {
                                        let earth = composition.objects?.first { $0.kind == .earth }
                                        let radius = (earth?.radius ?? 0.32) * 0.273
                                        var moon = WallpaperObject(kind: .planet, center: GradientPoint(x: 0.78, y: 0.30), radius: max(0.02, radius))
                                        moon.planetModel = .moon
                                        composition.objects = (composition.objects ?? WallpaperObject.generated(for: WallpaperGeneration.earthID, seed: composition.gradient.seed, symmetry: composition.adjustments.symmetry) ?? []) + [moon]
                                    } else {
                                        composition.objects?.removeAll { $0.kind == .planet && $0.planetModel == .moon }
                                    }
                                }
                            }
                        ))
                    } else if editor.composition.generatorID == WallpaperGeneration.natureID {
                        Picker("Scenery", selection: Binding(
                            get: {
                                let options = editor.composition.natureOptions ?? NatureOptions()
                                return options.randomScene ? "random" : options.scene.rawValue
                            },
                            set: { value in
                                editor.change("Change Scenery", undo: undo) { composition in
                                    let previous = composition.natureOptions
                                    if value == "random" {
                                        composition.natureOptions = NatureOptions.randomized(seed: composition.gradient.seed)
                                    } else if let scene = NatureScene(rawValue: value) {
                                        composition.natureOptions = NatureOptions.preset(scene)
                                    }
                                    composition.natureOptions?.timeOfDay = previous?.timeOfDay
                                    composition.natureOptions?.style = previous?.style
                                }
                            }
                        )) {
                            Text("Random").tag("random")
                            ForEach(NatureScene.allCases, id: \.self) { scene in
                                Text(scene.title).tag(scene.rawValue)
                            }
                        }
                        let scene = (editor.composition.natureOptions ?? NatureOptions()).scene
                        if (editor.composition.natureOptions ?? NatureOptions()).randomScene {
                            Text("Current scene: \(scene.title). New Wallpaper and New Variation choose a scene.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Picker("Style", selection: Binding(
                            get: { (editor.composition.natureOptions ?? NatureOptions()).resolvedStyle },
                            set: { style in editor.change("Change Style", undo: undo) {
                                var options = $0.natureOptions ?? NatureOptions()
                                options.style = style
                                $0.natureOptions = options
                            } }
                        )) {
                            ForEach(NatureStyle.allCases, id: \.self) { style in Text(style.title).tag(style) }
                        }
                        Picker("Time of Day", selection: Binding(
                            get: { (editor.composition.natureOptions ?? NatureOptions()).resolvedTimeOfDay },
                            set: { time in editor.change("Change Time of Day", undo: undo) {
                                var options = $0.natureOptions ?? NatureOptions()
                                options.timeOfDay = time
                                $0.natureOptions = options
                            } }
                        )) {
                            ForEach(NatureTimeOfDay.allCases, id: \.self) { time in Text(time.title).tag(time) }
                        }
                        Toggle((editor.composition.natureOptions ?? NatureOptions()).resolvedTimeOfDay == .night ? "Moon" : "Sun", isOn: natureOption(\.showSun))
                        Toggle("Clouds", isOn: natureOption(\.showClouds))
                        if scene != .desert { Toggle("Trees", isOn: natureOption(\.showTrees)) }
                        if scene != .desert { Toggle(scene == .waterfall ? "Waterfall" : "Water", isOn: natureOption(\.showWater)) }
                    } else if editor.composition.generatorID == WallpaperGeneration.prismsID {
                        Picker("Prism Style", selection: Binding(
                            get: { editor.composition.prismStyle },
                            set: { style in editor.change("Change Prism Style", undo: undo) { $0.setPrismStyle(style) } }
                        )) {
                            ForEach(PrismStyle.allCases, id: \.self) { style in
                                Text(style.title).tag(style)
                            }
                        }
                    } else if editor.composition.generatorID == WallpaperGeneration.wavesID || editor.composition.generatorID == WallpaperGeneration.causticsID {
                        Picker(editor.composition.generatorID == WallpaperGeneration.wavesID ? "Wave Style" : "Caustics Style", selection: waveStyle) {
                            ForEach(WaveStyle.allCases, id: \.self) { style in
                                Text(style.title).tag(style)
                            }
                        }
                    } else if editor.composition.generatorID == WallpaperGeneration.layeredPaperID {
                        Picker("Paper Style", selection: waveStyle) {
                            Text("Curved").tag(WaveStyle.flowing)
                            Text("Straight").tag(WaveStyle.soft)
                            Text("Folded").tag(WaveStyle.layered)
                        }
                    } else if editor.composition.generatorID == WallpaperGeneration.contoursID {
                        Picker("Contour Style", selection: contourStyle) {
                            ForEach(ContourStyle.allCases, id: \.self) { style in
                                Text(style.title).tag(style)
                            }
                        }
                    } else if editor.composition.generatorID == WallpaperGeneration.magneticFieldsID {
                        Picker("Field Style", selection: Binding(
                            get: { editor.composition.magneticStyle },
                            set: { style in editor.change("Change Field Style", undo: undo) { $0.magneticStyle = style } }
                        )) {
                            ForEach(MagneticStyle.allCases, id: \.self) { style in Text(style.title).tag(style) }
                        }
                    }
                }.padding(16)
                }
                if WallpaperGeneration.usesEditablePalette(editor.composition.generatorID) {
                    Text("Colors").font(.headline).padding(.horizontal, 16).padding(.top, showsAppearancePicker ? 0 : 16)
                    GradientColors(editor: editor, previewPalette: $previewPalette)
                    Divider()
                }
                Text("Look").font(.headline).padding(.horizontal, 16).padding(.top, 16)
                WallpaperLook(editor: editor)
                    }
                }
            }
        }
        .background(.regularMaterial)
        .accessibilityLabel("Wallpaper Inspector")
    }

    private func inspectorButton(_ tab: InspectorTab, symbol: String, label: String) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.18)) { inspectorTab = tab } } label: {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 42)
                .foregroundStyle(inspectorTab == tab ? Color.accentColor : Color.primary)
                .background(inspectorTab == tab ? Color.accentColor.opacity(0.16) : .clear, in: Capsule())
                .contentShape(Capsule())
        }.buttonStyle(.plain).wallprGlass().help(label).accessibilityLabel(label)
         .accessibilityAddTraits(inspectorTab == tab ? .isSelected : [])
    }

    @ViewBuilder private var layerPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Layers", systemImage: "square.3.layers.3d").font(.subheadline.weight(.semibold))
                Spacer()
                if editor.composition.objects != nil {
                    Button(action: addObject) { Image(systemName: "plus") }
                        .buttonStyle(.borderless)
                        .disabled((editor.composition.objects?.count ?? 0) >= 24 ||
                                  (editor.composition.generatorID == WallpaperGeneration.earthID &&
                                   (editor.composition.objects ?? []).contains { $0.kind == .earth }) ||
                                  (editor.composition.generatorID == WallpaperGeneration.planetsID &&
                                   Set((editor.composition.objects ?? []).filter { $0.kind == .planet }.map(\.planetModel)).count >= PlanetModel.allCases.count))
                        .help("Add an object")
                        .accessibilityLabel("Add object")
                }
            }
            if let objects = editor.composition.objects {
                if objects.isEmpty {
                    Text("No objects. Use + to add one.").font(.caption).foregroundStyle(.secondary)
                }
                ForEach(Array(objects.enumerated().reversed()), id: \.element.id) { index, object in
                    HStack(spacing: 6) {
                        Button {
                            editor.change(object.isVisible ? "Hide Object" : "Show Object", undo: undo) {
                                if let index = $0.objects?.firstIndex(where: { $0.id == object.id }) {
                                    $0.objects?[index].isVisible.toggle()
                                }
                            }
                        } label: { Image(systemName: object.isVisible ? "eye" : "eye.slash") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(object.isVisible ? "Hide \(object.kind.title)" : "Show \(object.kind.title)")
                        Button {
                            previewDevice = nil
                            showsBrush = false
                            showsHandles = false
                            showsArtworkEdit = false
                            selectedObject = object.id
                        } label: {
                            Label("\(object.kind == .planet ? object.planetModel.title : object.kind.title) \(index + 1)", systemImage: object.kind == .paperLayer ? "square.stack" : (object.kind == .aurora ? "sparkles" : (object.kind == .magneticPole ? "magnet" : "globe")))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 5)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedObject == object.id ? .isSelected : [])
                    }
                    .padding(.horizontal, 8)
                    .background(selectedObject == object.id ? Color.accentColor.opacity(0.20) : .clear,
                                in: RoundedRectangle(cornerRadius: 5))
                }
                if let id = selectedObject,
                   let object = objects.first(where: { $0.id == id }),
                   object.kind == .planet || object.kind == .earth {
                    if object.kind == .planet {
                        Picker("Planet", selection: Binding<PlanetModel>(
                            get: {
                                guard let planet = editor.composition.objects?.first(where: { $0.id == id }) else { return .jupiter }
                                return planet.planetModel
                            },
                            set: { model in
                                guard !(editor.composition.objects ?? []).contains(where: { $0.id != id && $0.kind == .planet && $0.planetModel == model }) else { return }
                                editor.change("Change Planet", undo: undo) {
                                    if let index = $0.objects?.firstIndex(where: { $0.id == id }) { $0.objects?[index].planetModel = model }
                                }
                            }
                        )) {
                            ForEach(PlanetModel.allCases, id: \.self) { model in
                                Text(model.title).tag(model).disabled(objects.contains { $0.id != id && $0.kind == .planet && $0.planetModel == model })
                            }
                        }
                    }
                    HStack {
                        Text("Surface Rotation")
                        Slider(value: Binding(
                            get: {
                                return editor.composition.objects?.first(where: { $0.id == id })?.surfaceRotation ?? 0
                            },
                            set: { rotation in
                                editor.change("Rotate Planet Surface", undo: undo) {
                                    if let index = $0.objects?.firstIndex(where: { $0.id == id }) { $0.objects?[index].surfaceRotation = rotation }
                                }
                            }
                        ), in: -180...180) { Text("Surface Rotation") } onEditingChanged: { editing in
                            if editing { editor.beginInteraction("Rotate Planet Surface") }
                            else { editor.endInteraction(undo: undo) }
                        }.labelsHidden()
                    }
                }
                HStack {
                    Button("Move Up", systemImage: "chevron.up") { moveObject(1) }
                        .help("Move layer forward")
                    Button("Move Down", systemImage: "chevron.down") { moveObject(-1) }
                        .help("Move layer backward")
                    Spacer()
                    Button("Delete", systemImage: "trash") {
                        guard let id = selectedObject else { return }
                        editor.change("Delete Object", undo: undo) { $0.objects?.removeAll { $0.id == id } }
                        selectedObject = nil
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .disabled(selectedObject == nil)
                Text("Select a layer to move, resize, or rotate it on the canvas.")
                    .font(.caption).foregroundStyle(.secondary)
            } else if WallpaperObject.generated(for: editor.composition.generatorID,
                                                seed: editor.composition.gradient.seed,
                                                symmetry: editor.composition.adjustments.symmetry) != nil {
                Button("Enable Object Editing") {
                    editor.change("Enable Object Editing", undo: undo) {
                        $0.objects = WallpaperObject.generated(for: $0.generatorID, seed: $0.gradient.seed,
                                                               symmetry: $0.adjustments.symmetry)
                    }
                }
                Text("Turn this saved design’s generated elements into editable layers.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Label("Artwork", systemImage: "photo")
                    .font(.callout).foregroundStyle(.secondary)
                Text("This generator uses a continuous effect. You can transform the whole artwork below.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        Divider()
    }

    private func addObject() {
        guard let objects = editor.composition.objects, objects.count < 24 else { return }
        let kind: WallpaperObjectKind
        switch editor.composition.generatorID {
        case WallpaperGeneration.auroraID: kind = .aurora
        case WallpaperGeneration.magneticFieldsID: kind = .magneticPole
        case WallpaperGeneration.layeredPaperID: kind = .paperLayer
        case WallpaperGeneration.earthID: kind = .earth
        default: kind = .planet
        }
        let offset = Double(objects.count - 2)
        let center = kind == .magneticPole ? GradientPoint(x: 0.5 + 0.22 * cos(offset * 2.4), y: 0.5 + 0.22 * sin(offset * 2.4)) : GradientPoint(x: 0.5, y: 0.5)
        var object = WallpaperObject(kind: kind, center: center,
                                     radius: kind == .paperLayer ? 0.32 : (kind == .aurora ? 0.35 : (kind == .magneticPole ? 0.1 : 0.15)),
                                     variant: kind == .planet ? 1 : (kind == .paperLayer ? objects.count % 24 : (kind == .magneticPole ? objects.count % 2 : 0)))
        if kind == .planet {
            guard let model = PlanetModel.allCases.first(where: { candidate in !objects.contains { $0.kind == .planet && $0.planetModel == candidate } }) else { return }
            object.planetModel = model
            object.surfaceRotation = 0
        }
        if kind == .earth {
            guard !objects.contains(where: { $0.kind == .earth || ($0.kind == .planet && $0.planetModel == .earth) }) else { return }
            object.surfaceRotation = 0
        }
        editor.change("Add Object", undo: undo) { $0.objects?.append(object) }
        selectedObject = object.id
        showsBrush = false
        showsHandles = false
        showsArtworkEdit = false
        previewDevice = nil
    }

    private func moveObject(_ direction: Int) {
        guard let id = selectedObject else { return }
        editor.change("Reorder Object", undo: undo) {
            guard let index = $0.objects?.firstIndex(where: { $0.id == id }),
                  let count = $0.objects?.count else { return }
            let target = index + direction
            guard (0..<count).contains(target) else { return }
            $0.objects?.swapAt(index, target)
        }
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
        if editing { editor.beginInteraction(title) }
        else { editor.endInteraction(undo: undo) }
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

    private func natureOption(_ keyPath: WritableKeyPath<NatureOptions, Bool>) -> Binding<Bool> {
        Binding {
            (editor.composition.natureOptions ?? NatureOptions())[keyPath: keyPath]
        } set: { value in
            editor.change("Change Scenery Feature", undo: undo) {
                var options = $0.natureOptions ?? NatureOptions()
                options[keyPath: keyPath] = value
                $0.natureOptions = options
            }
        }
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

private struct ObjectHandles: View {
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
            guard let index = $0.objects?.firstIndex(where: { $0.id == id }) else { return }
            change(&$0.objects![index])
        }
    }
}

private struct BrushCanvas: View {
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

private struct ArtworkHandles: View {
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
