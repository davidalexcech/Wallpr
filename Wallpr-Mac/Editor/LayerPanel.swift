import SwiftUI

struct LayerPanel: View {
    @ObservedObject var editor: WallpaperEditor
    @Binding var selectedObject: UUID?
    let select: (UUID) -> Void
    @State private var rotating = false
    @Environment(\.undoManager) private var undo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Layers", systemImage: "square.3.layers.3d").font(.subheadline.weight(.semibold))
                Spacer()
                if editor.composition.objects != nil {
                    Button(action: addObject) { Image(systemName: "plus") }
                        .buttonStyle(.borderless)
                        .disabled(
                            (editor.composition.objects?.count ?? 0) >= 24
                                || (editor.composition.generatorID == WallpaperGeneration.earthID
                                    && (editor.composition.objects ?? []).contains { $0.kind == .earth })
                                || (editor.composition.generatorID == WallpaperGeneration.planetsID
                                    && Set(
                                        (editor.composition.objects ?? []).filter { $0.kind == .planet }.map(
                                            \.planetModel)
                                    ).count >= PlanetModel.allCases.count)
                        )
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
                        } label: {
                            Image(systemName: object.isVisible ? "eye" : "eye.slash")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(
                            object.isVisible ? "Hide \(object.kind.title)" : "Show \(object.kind.title)")
                        Button {
                            select(object.id)
                        } label: {
                            Label(
                                "\(object.kind == .planet ? object.planetModel.title : object.kind.title) \(index + 1)",
                                systemImage: object.kind == .paperLayer
                                    ? "square.stack"
                                    : (object.kind == .aurora
                                        ? "sparkles" : (object.kind == .magneticPole ? "magnet" : "globe"))
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedObject == object.id ? .isSelected : [])
                    }
                    .padding(.horizontal, 8)
                    .background(
                        selectedObject == object.id ? Color.accentColor.opacity(0.20) : .clear,
                        in: RoundedRectangle(cornerRadius: 5))
                }
                if let id = selectedObject,
                    let object = objects.first(where: { $0.id == id }),
                    object.kind == .planet || object.kind == .earth
                {
                    if object.kind == .planet {
                        Picker(
                            "Planet",
                            selection: Binding<PlanetModel>(
                                get: {
                                    guard let planet = editor.composition.objects?.first(where: { $0.id == id }) else {
                                        return .jupiter
                                    }
                                    return planet.planetModel
                                },
                                set: { model in
                                    guard
                                        !(editor.composition.objects ?? []).contains(where: {
                                            $0.id != id && $0.kind == .planet && $0.planetModel == model
                                        })
                                    else { return }
                                    editor.change("Change Planet", undo: undo) {
                                        if let index = $0.objects?.firstIndex(where: { $0.id == id }) {
                                            $0.objects?[index].planetModel = model
                                        }
                                    }
                                }
                            )
                        ) {
                            ForEach(PlanetModel.allCases, id: \.self) { model in
                                Text(model.title).tag(model).disabled(
                                    objects.contains { $0.id != id && $0.kind == .planet && $0.planetModel == model })
                            }
                        }
                    }
                    HStack {
                        Text("Surface Rotation")
                        Slider(
                            value: Binding(
                                get: {
                                    return editor.composition.objects?.first(where: { $0.id == id })?.surfaceRotation
                                        ?? 0
                                },
                                set: { rotation in
                                    editor.change("Rotate Planet Surface", undo: undo) {
                                        if let index = $0.objects?.firstIndex(where: { $0.id == id }) {
                                            $0.objects?[index].surfaceRotation = rotation
                                        }
                                    }
                                }
                            ), in: -180...180
                        ) {
                            Text("Surface Rotation")
                        } onEditingChanged: { editing in
                            if editing {
                                rotating = true
                                editor.beginInteraction("Rotate Planet Surface")
                            } else {
                                finishRotation()
                            }
                        }.labelsHidden().onDisappear(perform: finishRotation)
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
            } else if WallpaperObject.generated(
                for: editor.composition.generatorID,
                seed: editor.composition.gradient.seed,
                symmetry: editor.composition.adjustments.symmetry) != nil
            {
                Button("Enable Object Editing") {
                    editor.change("Enable Object Editing", undo: undo) {
                        $0.objects = WallpaperObject.generated(
                            for: $0.generatorID, seed: $0.gradient.seed,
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

    private func finishRotation() {
        guard rotating else { return }
        rotating = false
        editor.endInteraction(undo: undo)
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
        let center =
            kind == .magneticPole
            ? GradientPoint(x: 0.5 + 0.22 * cos(offset * 2.4), y: 0.5 + 0.22 * sin(offset * 2.4))
            : GradientPoint(x: 0.5, y: 0.5)
        var object = WallpaperObject(
            kind: kind, center: center,
            radius: kind == .paperLayer ? 0.32 : (kind == .aurora ? 0.35 : (kind == .magneticPole ? 0.1 : 0.15)),
            variant: kind == .planet
                ? 1 : (kind == .paperLayer ? objects.count % 24 : (kind == .magneticPole ? objects.count % 2 : 0)))
        if kind == .planet {
            guard
                let model = PlanetModel.allCases.first(where: { candidate in
                    !objects.contains { $0.kind == .planet && $0.planetModel == candidate }
                })
            else { return }
            object.planetModel = model
            object.surfaceRotation = 0
        }
        if kind == .earth {
            guard !objects.contains(where: { $0.kind == .earth || ($0.kind == .planet && $0.planetModel == .earth) })
            else { return }
            object.surfaceRotation = 0
        }
        editor.change("Add Object", undo: undo) { $0.objects?.append(object) }
        select(object.id)
    }

    private func moveObject(_ direction: Int) {
        guard let id = selectedObject else { return }
        editor.change("Reorder Object", undo: undo) {
            guard let index = $0.objects?.firstIndex(where: { $0.id == id }),
                let count = $0.objects?.count
            else { return }
            let target = index + direction
            guard (0..<count).contains(target) else { return }
            $0.objects?.swapAt(index, target)
        }
    }
}
