import SwiftUI

struct GeneratorGallery: View {
    // Only the committed round changes during gallery browsing. Live slider
    // values belong to the canvas and need not invalidate every thumbnail.
    let editor: WallpaperEditor
    let gallery: [String: WallpaperComposition]
    let selectedID: String
    let isEditing: Bool
    @Binding var generatorSearch: String
    @Binding var collapsedSearchCategories: Set<WallpaperGeneratorCategory>
    @Binding var expandedGeneratorCategories: Set<WallpaperGeneratorCategory>
    @FocusState private var focusedGenerator: String?
    @Environment(\.undoManager) private var undo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let query = generatorSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = WallpaperGeneration.definitions.filter {
            query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)
                || $0.category.rawValue.localizedCaseInsensitiveContains(query)
        }
        return VStack(spacing: 0) {
            StudioSearchField(title: "Search generators", text: $generatorSearch)
                .padding(.horizontal, 10)
            if matching.isEmpty {
                ContentUnavailableView.search(text: generatorSearch)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text(query.isEmpty ? "Explore" : "Results").font(.title3.weight(.semibold))
                            Text("\(matching.count)").foregroundStyle(.secondary).monospacedDigit()
                            Spacer()
                            let all = Set(matching.map(\.category))
                            let expanded =
                                query.isEmpty
                                ? all.isSubset(of: expandedGeneratorCategories)
                                : collapsedSearchCategories.isDisjoint(with: all)
                            Button(expanded ? "Collapse All" : "Expand All") {
                                withAnimation(reduceMotion ? nil : .snappy(duration: 0.26)) {
                                    if query.isEmpty {
                                        expandedGeneratorCategories = expanded ? [] : all
                                    } else {
                                        collapsedSearchCategories = expanded ? all : []
                                    }
                                }
                            }
                            .buttonStyle(.borderless).font(.caption)
                        }
                        .padding(.horizontal, 2)

                        ForEach(WallpaperGeneratorCategory.allCases) { category in
                            let items = matching.filter { $0.category == category }
                            if !items.isEmpty {
                                let expanded =
                                    query.isEmpty
                                    ? expandedGeneratorCategories.contains(category)
                                    : !collapsedSearchCategories.contains(category)
                                VStack(alignment: .leading, spacing: 0) {
                                    Button {
                                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                                            if query.isEmpty {
                                                expandedGeneratorCategories.formSymmetricDifference([category])
                                            } else {
                                                collapsedSearchCategories.formSymmetricDifference([category])
                                            }
                                        }
                                    } label: {
                                        HStack {
                                            Image(systemName: category.symbol).foregroundStyle(category.tint)
                                                .frame(width: 24, height: 24)
                                                .background(
                                                    category.tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 7))
                                            Text(category.rawValue).font(.subheadline.weight(.semibold))
                                            Spacer(minLength: 4)
                                            Text("\(items.count)").font(.caption.monospacedDigit()).foregroundStyle(
                                                .secondary
                                            )
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(.primary.opacity(0.06), in: Capsule())
                                            Image(systemName: "chevron.right").font(.caption2.bold())
                                                .foregroundStyle(.secondary).rotationEffect(.degrees(expanded ? 90 : 0))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityValue(expanded ? "Expanded" : "Collapsed")
                                    if expanded {
                                        LazyVGrid(
                                            columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2),
                                            spacing: 10
                                        ) {
                                            ForEach(items, id: \.id) { generator in
                                                generatorCard(generator)
                                            }
                                        }
                                        .padding(.top, 8)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 12)
                }
                .accessibilityLabel("Generator gallery")
            }
        }
    }

    private func generatorCard(_ generator: WallpaperGeneratorDefinition) -> some View {
        let selected = selectedID == generator.id
        return Button {
            editor.selectGalleryGenerator(to: generator.id, undo: undo)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                if let candidate = gallery[generator.id] {
                    GradientPreview(composition: candidate, isEditing: false, isThumbnail: true)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(alignment: .topTrailing) {
                            if selected {
                                Image(systemName: "checkmark").font(.caption2.bold())
                                    .foregroundStyle(.white).frame(width: 19, height: 19)
                                    .background(.black.opacity(0.55), in: Circle())
                                    .overlay(Circle().strokeBorder(.white.opacity(0.5)))
                                    .padding(6).transition(.scale.combined(with: .opacity))
                            }
                        }
                        .animation(reduceMotion ? nil : .snappy(duration: 0.24), value: selected)
                        .accessibilityHidden(true)
                } else {
                    RoundedRectangle(cornerRadius: 7).fill(.quaternary).aspectRatio(1, contentMode: .fit)
                }
                HStack(spacing: 3) {
                    Text(generator.name).lineLimit(1).minimumScaleFactor(0.82)
                    if generator.isBeta { Text("Beta").font(.caption2).foregroundStyle(.secondary) }
                }
                .font(.caption.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(5)
            .background(
                selected ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.045),
                in: RoundedRectangle(cornerRadius: 14)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        selected || focusedGenerator == generator.id ? Color.accentColor : Color.clear,
                        lineWidth: selected ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(WallpaperCardButtonStyle())
        .focused($focusedGenerator, equals: generator.id)
        .disabled(gallery[generator.id] == nil || isEditing)
        .help(selected ? "Current generator: \(generator.name)" : "Open \(generator.name)")
        .accessibilityLabel(generator.name)
        .accessibilityValue(selected ? "Selected" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

}

extension WallpaperGeneratorCategory {
    fileprivate var tint: Color {
        switch self {
        case .colorAndForm: .pink
        case .liquidAndLight: .cyan
        case .structure: .indigo
        case .space: .purple
        case .nature: .green
        case .inDevelopment: .orange
        }
    }

    fileprivate var symbol: String {
        switch self {
        case .colorAndForm: "paintpalette"
        case .liquidAndLight: "drop"
        case .structure: "square.3.layers.3d"
        case .space: "moon.stars"
        case .nature: "mountain.2"
        case .inDevelopment: "hammer"
        }
    }
}
