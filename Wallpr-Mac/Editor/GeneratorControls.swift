import SwiftUI

struct GeneratorControls: View {
    @ObservedObject var editor: WallpaperEditor
    let shapeSelection: Binding<GradientShapeSelection>
    @Environment(\.undoManager) private var undo

    private var showsAppearancePicker: Bool {
        [
            GradientGenerator.id, WallpaperGeneration.prismsID, WallpaperGeneration.wavesID,
            WallpaperGeneration.causticsID, WallpaperGeneration.contoursID, WallpaperGeneration.magneticFieldsID,
            WallpaperGeneration.layeredPaperID,
            WallpaperGeneration.natureID, WallpaperGeneration.starfieldID, WallpaperGeneration.earthID,
        ]
        .contains(editor.composition.generatorID)
    }

    var body: some View {
        if showsAppearancePicker {
            VStack(alignment: .leading, spacing: 10) {
                if editor.composition.generatorID == GradientGenerator.id {
                    Picker("Shape", selection: shapeSelection) {
                        ForEach(GradientShapeSelection.allCases, id: \.self) {
                            Text($0.rawValue.capitalized).tag($0)
                        }
                    }
                } else if editor.composition.generatorID == WallpaperGeneration.starfieldID {
                    Picker(
                        "Style",
                        selection: Binding(
                            get: { editor.composition.starfieldStyle ?? .starfield },
                            set: { style in
                                editor.change("Change Starfield Style", undo: undo) {
                                    $0.starfieldStyle = style
                                }
                            }
                        )
                    ) {
                        ForEach(StarfieldStyle.allCases, id: \.self) { style in
                            Text(style.title).tag(style)
                        }
                    }
                } else if editor.composition.generatorID == WallpaperGeneration.earthID {
                    Toggle(
                        "Moon",
                        isOn: Binding(
                            get: {
                                (editor.composition.objects ?? []).contains {
                                    $0.kind == .planet && $0.planetModel == .moon
                                }
                            },
                            set: { enabled in
                                editor.change("Toggle Moon", undo: undo) { composition in
                                    if enabled {
                                        let earth = composition.objects?.first { $0.kind == .earth }
                                        let radius = (earth?.radius ?? 0.32) * 0.273
                                        var moon = WallpaperObject(
                                            kind: .planet, center: GradientPoint(x: 0.78, y: 0.30),
                                            radius: max(0.02, radius))
                                        moon.planetModel = .moon
                                        composition.objects =
                                            (composition.objects ?? WallpaperObject.generated(
                                                for: WallpaperGeneration.earthID,
                                                seed: composition.gradient.seed,
                                                symmetry: composition.adjustments.symmetry) ?? []) + [
                                                moon
                                            ]
                                    } else {
                                        composition.objects?.removeAll {
                                            $0.kind == .planet && $0.planetModel == .moon
                                        }
                                    }
                                }
                            }
                        ))
                } else if editor.composition.generatorID == WallpaperGeneration.natureID {
                    Picker(
                        "Scenery",
                        selection: Binding(
                            get: {
                                let options = editor.composition.natureOptions ?? NatureOptions()
                                return options.randomScene ? "random" : options.scene.rawValue
                            },
                            set: { value in
                                editor.change("Change Scenery", undo: undo) { composition in
                                    let previous = composition.natureOptions
                                    if value == "random" {
                                        composition.natureOptions = NatureOptions.randomized(
                                            seed: composition.gradient.seed)
                                    } else if let scene = NatureScene(rawValue: value) {
                                        composition.natureOptions = NatureOptions.preset(scene)
                                    }
                                    composition.natureOptions?.timeOfDay = previous?.timeOfDay
                                    composition.natureOptions?.style = previous?.style
                                }
                            }
                        )
                    ) {
                        Text("Random").tag("random")
                        ForEach(NatureScene.allCases, id: \.self) { scene in
                            Text(scene.title).tag(scene.rawValue)
                        }
                    }
                    let scene = (editor.composition.natureOptions ?? NatureOptions()).scene
                    if (editor.composition.natureOptions ?? NatureOptions()).randomScene {
                        Text(
                            "Current scene: \(scene.title). New Wallpaper and New Variation choose a scene."
                        )
                        .font(.caption).foregroundStyle(.secondary)
                    }
                    Picker(
                        "Style",
                        selection: Binding(
                            get: {
                                (editor.composition.natureOptions ?? NatureOptions()).resolvedStyle
                            },
                            set: { style in
                                editor.change("Change Style", undo: undo) {
                                    var options = $0.natureOptions ?? NatureOptions()
                                    options.style = style
                                    $0.natureOptions = options
                                }
                            }
                        )
                    ) {
                        ForEach(NatureStyle.allCases, id: \.self) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    Picker(
                        "Time of Day",
                        selection: Binding(
                            get: {
                                (editor.composition.natureOptions ?? NatureOptions()).resolvedTimeOfDay
                            },
                            set: { time in
                                editor.change("Change Time of Day", undo: undo) {
                                    var options = $0.natureOptions ?? NatureOptions()
                                    options.timeOfDay = time
                                    $0.natureOptions = options
                                }
                            }
                        )
                    ) {
                        ForEach(NatureTimeOfDay.allCases, id: \.self) { time in
                            Text(time.title).tag(time)
                        }
                    }
                    Toggle(
                        (editor.composition.natureOptions ?? NatureOptions()).resolvedTimeOfDay
                            == .night ? "Moon" : "Sun", isOn: natureOption(\.showSun))
                    Toggle("Clouds", isOn: natureOption(\.showClouds))
                    if scene != .desert { Toggle("Trees", isOn: natureOption(\.showTrees)) }
                    if scene != .desert {
                        Toggle(
                            scene == .waterfall ? "Waterfall" : "Water", isOn: natureOption(\.showWater)
                        )
                    }
                } else if editor.composition.generatorID == WallpaperGeneration.prismsID {
                    Picker(
                        "Prism Style",
                        selection: Binding(
                            get: { editor.composition.prismStyle },
                            set: { style in
                                editor.change("Change Prism Style", undo: undo) {
                                    $0.setPrismStyle(style)
                                }
                            }
                        )
                    ) {
                        ForEach(PrismStyle.allCases, id: \.self) { style in
                            Text(style.title).tag(style)
                        }
                    }
                } else if editor.composition.generatorID == WallpaperGeneration.wavesID
                    || editor.composition.generatorID == WallpaperGeneration.causticsID
                {
                    Picker(
                        editor.composition.generatorID == WallpaperGeneration.wavesID
                            ? "Wave Style" : "Caustics Style", selection: waveStyle
                    ) {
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
                    Picker(
                        "Field Style",
                        selection: Binding(
                            get: { editor.composition.magneticStyle },
                            set: { style in
                                editor.change("Change Field Style", undo: undo) {
                                    $0.magneticStyle = style
                                }
                            }
                        )
                    ) {
                        ForEach(MagneticStyle.allCases, id: \.self) { style in
                            Text(style.title).tag(style)
                        }
                    }
                }
            }.padding(16)
        }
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
}
