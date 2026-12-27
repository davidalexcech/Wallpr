import SwiftUI

/// Front-facing hardware frames keep the wallpaper display in the same crop as export.
struct DeviceShowcase: View {
    let device: WallpaperDevice
    let composition: WallpaperComposition
    let isEditing: Bool
    var isThumbnail = false

    var body: some View {
        GeometryReader { proxy in
            let screen = screenSize(in: proxy.size)
            Group {
                if device == .mac { laptop(screen) }
                else { handheld(screen, isPhone: device == .iPhone) }
            }
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(device.name) wallpaper preview")
    }

    private func screenSize(in room: CGSize) -> CGSize {
        let fractions: CGSize
        switch device {
        case .mac: fractions = CGSize(width: 1265.0 / 1536.0, height: 778.0 / 1024.0)
        case .iPhone: fractions = CGSize(width: 797.0 / 887.0, height: 1710.0 / 1774.0)
        case .iPadPortrait: fractions = CGSize(width: 929.0 / 1086.0, height: 1313.0 / 1448.0)
        case .iPadLandscape: fractions = CGSize(width: 1313.0 / 1448.0, height: 929.0 / 1086.0)
        }
        let height = max(1, min((room.width - 12) * fractions.width / device.size.aspect,
                                (room.height - 12) * fractions.height))
        return CGSize(width: height * device.size.aspect, height: height)
    }

    private func display(_ size: CGSize, cornerRadius: Double) -> some View {
        GradientPreview(composition: composition, isEditing: isEditing, viewport: device.size, isThumbnail: isThumbnail)
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private func laptop(_ size: CGSize) -> some View {
        let width = size.width / (1265.0 / 1536.0)
        let height = size.height / (778.0 / 1024.0)
        return ZStack(alignment: .topLeading) {
            Image("DeviceMac").resizable().frame(width: width, height: height)
            display(size, cornerRadius: max(2, size.width * 0.008))
                .position(x: width * 0.5, y: height * (484.0 / 1024.0))
            UnevenRoundedRectangle(bottomLeadingRadius: 3, bottomTrailingRadius: 3)
                .fill(.black).frame(width: size.width * 0.11, height: max(3, size.height * 0.034))
                .position(x: width * 0.5, y: height * (95.0 / 1024.0) + max(3, size.height * 0.034) / 2)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }

    private func handheld(_ size: CGSize, isPhone: Bool) -> some View {
        let landscape = device == .iPadLandscape
        let imageWidth: CGFloat
        let imageHeight: CGFloat
        if isPhone {
            imageWidth = size.width / (797.0 / 887.0)
            imageHeight = size.height / (1710.0 / 1774.0)
        } else if landscape {
            imageWidth = size.width / (1313.0 / 1448.0)
            imageHeight = size.height / (929.0 / 1086.0)
        } else {
            imageWidth = size.width / (929.0 / 1086.0)
            imageHeight = size.height / (1313.0 / 1448.0)
        }
        return ZStack {
            if landscape {
                Image("DeviceTablet").resizable()
                    .frame(width: imageHeight, height: imageWidth)
                    .rotationEffect(.degrees(90))
            } else {
                Image(isPhone ? "DevicePhone" : "DeviceTablet").resizable()
                    .frame(width: imageWidth, height: imageHeight)
            }
            display(size, cornerRadius: isPhone ? size.width * 0.10 : min(size.width, size.height) * 0.035)
            if isPhone {
                Capsule().fill(.black).frame(width: size.width * 0.25, height: max(5, size.width * 0.065))
                    .position(x: imageWidth / 2, y: (imageHeight - size.height) / 2 + size.width * 0.06)
            }
        }
        .frame(width: imageWidth, height: imageHeight)
        .accessibilityHidden(true)
    }

}

struct DeviceWorkspace: View {
    @ObservedObject var editor: WallpaperEditor
    let composition: WallpaperComposition
    let exportBusy: Bool
    let exportDevice: (WallpaperDevice) -> Void
    let exportAll: () -> Void
    let exportOriginal: () -> Void
    let editDevice: (WallpaperDevice) -> Void
    let editOriginal: () -> Void
    let done: () -> Void
    @State private var landscape = false
    @Environment(\.undoManager) private var undo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Export Wallpapers").font(.title2.weight(.semibold))
                    Text("Select a preview to adjust it on the canvas.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Format", selection: Binding(get: { editor.composition.exportFormat }, set: { format in
                    editor.change("Set Export Format", undo: undo) { $0.exportFormat = format }
                })) {
                    ForEach(WallpaperFormat.allCases, id: \.self) { Text($0.title).tag($0) }
                }.fixedSize().disabled(exportBusy)
                Button("Export Original…", action: exportOriginal).disabled(exportBusy)
                Button("Export All…", systemImage: "square.and.arrow.up.on.square", action: exportAll)
                    .disabled(exportBusy).buttonStyle(.borderedProminent)
                Button("Done", action: done)
            }
            ScrollView(.vertical) {
                HStack(alignment: .top, spacing: 12) {
                    originalCard
                    card(.mac)
                    card(landscape ? .iPadLandscape : .iPadPortrait)
                    card(.iPhone)
                }
            }
        }
        .padding(12)
    }

    private var originalCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("6K Square", systemImage: "square").font(.headline)
            Button(action: editOriginal) {
                GradientPreview(composition: composition, isEditing: editor.isEditing || exportBusy, isThumbnail: true)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .padding(12)
                    .frame(maxWidth: .infinity).frame(height: 205)
                    .contentShape(Rectangle())
            }.buttonStyle(WallpaperCardButtonStyle()).help("Edit the square canvas")
            Text("Original artwork · 6K").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Button("Edit Canvas", systemImage: "square.and.pencil", action: editOriginal)
                .frame(maxWidth: .infinity)
            Button("Export Original…", systemImage: "square.and.arrow.up", action: exportOriginal)
                .disabled(exportBusy).frame(maxWidth: .infinity)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .wallprGlass(in: RoundedRectangle(cornerRadius: 20))
    }

    private func card(_ device: WallpaperDevice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(device.exportName, systemImage: device.symbol).font(.headline)
                Spacer()
                if device == .iPadPortrait || device == .iPadLandscape {
                    Button("Rotate iPad", systemImage: "rotate.right") { withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { landscape.toggle() } }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                        .help("Switch iPad orientation")
                }
            }
            Button { editDevice(device) } label: {
                DeviceShowcase(device: device, composition: composition.fitted(for: device), isEditing: editor.isEditing || exportBusy, isThumbnail: true)
                    .frame(maxWidth: .infinity).frame(height: 205)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WallpaperCardButtonStyle()).help("Edit \(device.name) on the canvas")
            Text(device == .mac ? "6K square export" : device == .iPhone ? "Portrait export" : "Square export · selected orientation")
                .font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
            Button("Edit Preview", systemImage: "slider.horizontal.3") { editDevice(device) }
                .frame(maxWidth: .infinity)
            Button("Export \(device.exportName)…", systemImage: "square.and.arrow.up") { exportDevice(device) }
                .disabled(exportBusy).frame(maxWidth: .infinity)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .wallprGlass(in: RoundedRectangle(cornerRadius: 20))
    }
}

struct DeviceFitControls: View {
    @ObservedObject var editor: WallpaperEditor
    let device: WallpaperDevice
    @Environment(\.undoManager) private var undo
    @State private var expanded = true
    @State private var adjusting = false

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 6) {
                control("Zoom", keyPath: \.scale, range: 0.5...2, step: 0.01)
                control("Rotate", keyPath: \.rotation, range: -180...180, step: 1)
                control("Horizontal", keyPath: \.x, range: -1...1, step: 0.01)
                control("Vertical", keyPath: \.y, range: -1...1, step: 0.01)
                Button("Reset Framing") {
                    finish()
                    editor.change("Reset Device Framing", undo: undo) { $0.deviceFittings[device] = ArtworkTransform() }
                }.disabled(editor.composition.deviceFittings[device] == ArtworkTransform())
            }.padding(.top, 6)
        } label: {
            Label("Adjust Framing", systemImage: "crop.rotate").font(.headline)
        }
        .controlSize(.small)
        .onDisappear(perform: finish)
    }

    private func control(_ title: String, keyPath: WritableKeyPath<ArtworkTransform, Double>,
                         range: ClosedRange<Double>, step: Double) -> some View {
        let value = Binding<Double>(get: { editor.composition.deviceFittings[device][keyPath: keyPath] }, set: { value in
            editor.change("Adjust \(device.exportName) Framing", undo: undo) {
                $0.deviceFittings[device][keyPath: keyPath] = value
            }
        })
        return VStack(alignment: .leading, spacing: 1) {
            HStack { Text(title); Spacer(); Text(value.wrappedValue, format: .number.precision(.fractionLength(0...2))).monospacedDigit().foregroundStyle(.secondary) }
            Slider(value: value, in: range, step: step) { Text("\(device.exportName) \(title)") } onEditingChanged: { editing in
                if editing { adjusting = true; editor.beginInteraction("Adjust \(device.exportName) Framing") }
                else { finish() }
            }.labelsHidden()
        }
    }

    private func finish() {
        guard adjusting else { return }
        adjusting = false
        editor.endInteraction(undo: undo)
    }
}

struct DeviceLookControls: View {
    @ObservedObject var editor: WallpaperEditor
    let device: WallpaperDevice
    @Environment(\.undoManager) private var undo
    @State private var adjusting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Device Look", systemImage: "slider.horizontal.3").font(.headline)
            Text("Changes apply only to \(device.name). Other values follow the shared artwork.")
                .font(.caption).foregroundStyle(.secondary)
            if !WallpaperGeneration.usesColorOnlyControls(editor.composition.generatorID) {
                ForEach([WallpaperAdjustment.complexity, .symmetry, .saturation, .blur, .grain], id: \.self) { adjustment in
                    control(adjustment)
                }
            } else {
                Text("This design uses its palette and framing.").font(.caption).foregroundStyle(.secondary)
            }
            Button("Use Shared Look", systemImage: "arrow.uturn.backward") {
                finish()
                editor.change("Reset Device Look", undo: undo) { $0.deviceLooks?[device] = nil }
            }
            .disabled(editor.composition.deviceLooks?[device] == nil)
        }
        .onDisappear(perform: finish)
    }

    private func control(_ key: WallpaperAdjustment) -> some View {
        let label = key == .saturation ? "Color" : key.rawValue.capitalized
        let range = key == .complexity && WallpaperGeneration.isSpace(editor.composition.generatorID) ? 0.0...200.0 : key.range
        let value = Binding<Double>(get: {
            min(range.upperBound, editor.composition.deviceLooks?[device]?[key] ?? editor.composition.adjustments[key])
        }, set: { value in
            editor.change("Adjust \(device.name) \(label)", undo: undo) { composition in
                if composition.deviceLooks == nil { composition.deviceLooks = DeviceLooks() }
                var look = composition.deviceLooks?[device] ?? DeviceLook()
                look[key] = value
                composition.deviceLooks?[device] = look
            }
        })
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                Spacer()
                if editor.composition.deviceLooks?[device]?[key] != nil {
                    Button("Use Shared \(label)", systemImage: "arrow.uturn.backward") {
                        finish()
                        editor.change("Reset Device \(label)", undo: undo) { composition in
                            guard var look = composition.deviceLooks?[device] else { return }
                            look[key] = nil
                            composition.deviceLooks?[device] = look.isEmpty ? nil : look
                        }
                    }.labelStyle(.iconOnly).buttonStyle(.borderless)
                }
                Text(value.wrappedValue, format: .number.precision(.fractionLength(0)))
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: 1) { Text("\(device.name) \(label)") } onEditingChanged: { editing in
                if editing { adjusting = true; editor.beginInteraction("Adjust \(device.name) \(label)") }
                else { finish() }
            }.labelsHidden()
        }
    }

    private func finish() {
        guard adjusting else { return }
        adjusting = false
        editor.endInteraction(undo: undo)
    }
}
