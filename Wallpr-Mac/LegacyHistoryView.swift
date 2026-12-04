import SwiftUI
import UniformTypeIdentifiers

struct LegacyHistoryView: View {
    @State private var history: LegacyHistory?
    @State private var sourceName = ""
    @State private var selectedID: String?
    @State private var showingImporter = false
    @State private var importError: String?

    private var selectedEntry: LegacyHistory.Entry? {
        history?.entries.first { $0.id == selectedID }
    }

    var body: some View {
        NavigationSplitView {
            Group {
                if let history, !history.entries.isEmpty {
                    List(selection: $selectedID) {
                        ForEach(history.entries.reversed()) { entry in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(LegacyCatalog.styles[entry.snapshot.settings.motif])
                                    .font(.headline)
                                Text(LegacyCatalog.palettes[entry.snapshot.settings.palette])
                                    .foregroundStyle(.secondary)
                                Text(entry.created.prefix(10))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                            .tag(entry.id)
                        }
                    }
                } else {
                    ContentUnavailableView("No Variants", systemImage: "clock")
                }
            }
            .navigationTitle("History")
            .navigationSplitViewColumnWidth(min: 220, ideal: 255, max: 340)
        } detail: {
            if let entry = selectedEntry, let history {
                variant(entry, history: history)
            } else if history != nil {
                ContentUnavailableView("No Saved Variants", systemImage: "photo.on.rectangle",
                                       description: Text("Choose another Gradient Studio history file to continue."))
            } else {
                ContentUnavailableView {
                    Label("Open Gradient Studio History", systemImage: "clock.arrow.circlepath")
                } description: {
                    Text("Browse saved styles, palettes, and settings from Gradient Studio 1.6.")
                } actions: {
                    Button("Open History…") { showingImporter = true }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .frame(minWidth: 720, minHeight: 470)
        .toolbar {
            Button {
                showingImporter = true
            } label: {
                Label("Open History…", systemImage: "folder")
            }
            .keyboardShortcut("o")
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                let loaded = try LegacyHistory.read(from: url)
                history = loaded
                sourceName = url.lastPathComponent
                selectedID = loaded.entries.first { $0.id == loaded.active }?.id ?? loaded.entries.last?.id
            } catch {
                importError = error.localizedDescription
            }
        }
        .alert("Couldn’t Open History", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("OK") { importError = nil }
        } message: {
            Text(importError ?? "")
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let history {
                HStack {
                    Text(sourceName)
                    Spacer()
                    Text("\(history.entries.count) variants")
                    if history.skipped > 0 {
                        Label("\(history.skipped) skipped", systemImage: "exclamationmark.triangle")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(.bar)
            }
        }
    }

    private func variant(_ entry: LegacyHistory.Entry, history: LegacyHistory) -> some View {
        let snapshot = entry.snapshot
        let settings = snapshot.settings
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(LegacyCatalog.styles[settings.motif]).font(.largeTitle.bold())
                    Text(LegacyCatalog.palettes[settings.palette]).font(.title3)
                    Text("\(entry.action) · \(entry.created)").foregroundStyle(.secondary)
                }
                GroupBox("Composition") {
                    VStack(alignment: .leading, spacing: 8) {
                        LabeledContent("Seed", value: String(settings.seed))
                        LabeledContent("Style selection", value: snapshot.auto_style ? "Automatic" : "Manual")
                        LabeledContent("Palette selection", value: snapshot.auto_palette ? "Automatic" : "Manual")
                        LabeledContent("Frame", value: transformLabel(settings.frame))
                        ForEach(settings.objects, id: \.key) { edit in
                            LabeledContent(edit.key, value: transformLabel(edit.transform))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox("Adjustments") {
                    VStack(spacing: 8) {
                        adjustment("Light", settings.light, key: "light", history: history)
                        adjustment("Monochrome", settings.mono, key: "mono", history: history)
                        adjustment("Complexity", settings.detail, key: "detail", history: history)
                        adjustment("Symmetry", settings.symmetry, key: "symmetry", history: history)
                        adjustment("Grain", settings.grain, key: "grain", history: history)
                        adjustment("Blur", settings.blur, key: "blur", history: history)
                        LabeledContent("Planet complexity", value: String(settings.planet_detail))
                    }
                }
                GroupBox("Export Settings") {
                    VStack(spacing: 8) {
                        LabeledContent("Size", value: "\(LegacyCatalog.sizes[snapshot.size]) · \(LegacyCatalog.dimensions[snapshot.size])")
                        LabeledContent("Format", value: snapshot.codec)
                    }
                }
            }
            .frame(maxWidth: 660, alignment: .leading)
            .padding(28)
            .frame(maxWidth: .infinity)
        }
    }

    private func adjustment(_ title: String, _ amount: Int, key: String, history: LegacyHistory) -> some View {
        LabeledContent(title) {
            HStack {
                if history.locks.contains(key) {
                    Image(systemName: "lock.fill").accessibilityLabel("Locked")
                }
                Text(amount.formatted()).monospacedDigit()
            }
        }
    }

    private func transformLabel(_ transform: LegacyHistory.Transform) -> String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...3))
        return "X \(transform.x.formatted(format)) · Y \(transform.y.formatted(format)) · \(transform.scale.formatted(format))× · \(transform.angle.formatted(format))°"
    }
}
