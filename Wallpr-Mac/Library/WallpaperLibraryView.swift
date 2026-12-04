import SwiftUI

struct WallpaperLibraryView: View {
    let onOpen: (WallpaperComposition) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var entries: [SavedWallpaper]?
    @State private var selected: SavedWallpaper.ID?
    @State private var loadError: String?

    private var selectedEntry: SavedWallpaper? {
        entries?.first { $0.id == selected }
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let loadError {
                    ContentUnavailableView("Couldn’t Open Library", systemImage: "exclamationmark.triangle",
                                           description: Text(loadError))
                } else if let entries {
                    if entries.isEmpty {
                        ContentUnavailableView("No Saved Wallpapers", systemImage: "square.stack",
                                               description: Text("Use Save to Library to keep an editable wallpaper."))
                    } else {
                        List(entries, selection: $selected) { entry in
                            HStack(spacing: 10) {
                                GradientPreview(composition: entry.composition, isEditing: false,
                                                viewport: entry.composition.exportSize, isThumbnail: true)
                                    .aspectRatio(entry.composition.exportSize.aspect, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                    .frame(width: 56, height: 34)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading) {
                                    Text(entry.name)
                                    Text(entry.composition.gradient.geometry.shape.rawValue.capitalized)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(entry.savedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 3)
                            .tag(entry.id)
                        }
                        .listStyle(.inset)
                        .accessibilityLabel("Saved Wallpapers")
                    }
                } else {
                    ProgressView().accessibilityLabel("Loading library")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Open") {
                    if let selectedEntry {
                        onOpen(selectedEntry.composition)
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(selectedEntry == nil)
            }
            .padding(14)
        }
        .frame(width: 520, height: 360)
        .task {
            do {
                entries = try await WallpaperLibrary.shared.entries()
            } catch {
                loadError = error.localizedDescription
            }
        }
        .accessibilityLabel("Wallpaper Library")
    }
}
