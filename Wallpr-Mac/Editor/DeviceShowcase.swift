import SwiftUI

/// Front-facing hardware frames keep the wallpaper display in the same crop as export.
struct DeviceShowcase: View {
    let device: WallpaperDevice
    let composition: WallpaperComposition
    let isEditing: Bool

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
        let inset = device == .mac ? CGSize(width: 24, height: 24) : CGSize(width: 18, height: 18)
        let height = max(1, min((room.width - inset.width) / device.size.aspect, room.height - inset.height))
        return CGSize(width: height * device.size.aspect, height: height)
    }

    private func display(_ size: CGSize, cornerRadius: Double) -> some View {
        GradientPreview(composition: composition, isEditing: isEditing, viewport: device.size)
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
    let done: () -> Void
    @State private var landscape = false
    @Environment(\.undoManager) private var undo

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Device Previews").font(.title2.weight(.semibold))
                    Text("Adjust each wallpaper independently before export.").font(.caption).foregroundStyle(.secondary)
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
                    card(.mac)
                    card(landscape ? .iPadLandscape : .iPadPortrait)
                    card(.iPhone)
                }
            }
        }
        .padding(12)
    }

    private func card(_ device: WallpaperDevice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(device.exportName).font(.headline)
                Spacer()
                if device == .iPadPortrait || device == .iPadLandscape {
                    Button("Rotate iPad", systemImage: "rotate.right") { landscape.toggle() }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                        .help("Switch iPad orientation")
                }
            }
            DeviceShowcase(device: device, composition: composition.fitted(for: device), isEditing: editor.isEditing || exportBusy)
                .frame(maxWidth: .infinity).frame(height: 205)
            Text(device == .mac ? "6K square export" : device == .iPhone ? "Portrait export" : "Square export · both orientations")
                .font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
            DeviceFitControls(editor: editor, device: device)
            Button("Export \(device.exportName)…", systemImage: "square.and.arrow.up") { exportDevice(device) }
                .disabled(exportBusy).frame(maxWidth: .infinity)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct DeviceFitControls: View {
    @ObservedObject var editor: WallpaperEditor
    let device: WallpaperDevice
    @Environment(\.undoManager) private var undo
    @State private var expanded = false
    @State private var adjusting = false

    var body: some View {
        DisclosureGroup("Adjust Framing", isExpanded: $expanded) {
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
