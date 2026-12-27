import SwiftUI

extension View {
    @ViewBuilder func wallprGlass<S: Shape>(in shape: S) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.regularMaterial, in: shape)
                .overlay(shape.stroke(.primary.opacity(0.1)).allowsHitTesting(false))
        }
    }
}

struct StudioTabs<Tab: Hashable>: View {
    @Binding var selection: Tab
    let options: [(id: Tab, title: String, symbol: String)]
    var showTitles = true
    @Namespace private var indicator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.id) { option in
                let selected = option.id == selection
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) { selection = option.id }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: option.symbol)
                            .font(.system(size: 14, weight: .semibold))
                        if showTitles || selected {
                            Text(option.title).font(.callout.weight(.semibold))
                                .lineLimit(1).minimumScaleFactor(0.82)
                                .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, 6)
                    .frame(maxWidth: showTitles || selected ? .infinity : 36, minHeight: 32)
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .background {
                        if selected {
                            Capsule().fill(Color.accentColor.opacity(0.19).gradient)
                                .overlay(Capsule().strokeBorder(.white.opacity(0.23)))
                                .matchedGeometryEffect(id: "selection", in: indicator)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain).help(option.title).accessibilityLabel(option.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4).wallprGlass(in: Capsule())
    }
}

/// Subtle feedback keeps previews feeling interactive without moving their layout.
struct WallpaperCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Feedback(label: configuration.label, pressed: configuration.isPressed)
    }

    private struct Feedback<Label: View>: View {
        let label: Label
        let pressed: Bool
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovered = false

        var body: some View {
            label
                .shadow(color: .black.opacity(hovered && !pressed && isEnabled ? 0.13 : 0), radius: 5, y: 3)
                .scaleEffect(reduceMotion || !isEnabled ? 1 : pressed ? 0.975 : hovered ? 1.015 : 1)
                .opacity(isEnabled && pressed ? 0.88 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: hovered)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: pressed)
                .onHover { hovered = $0 }
        }
    }
}

struct StudioSearchField: View {
    let title: String
    @Binding var text: String
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").foregroundStyle(focused ? Color.accentColor : .secondary)
            TextField(title, text: $text)
                .textFieldStyle(.plain)
                .accessibilityLabel(title)
                .focused($focused)
            if !text.isEmpty {
                Button("Clear search", systemImage: "xmark.circle.fill") {
                    text = ""
                    focused = true
                }
                .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(.primary.opacity(0.055), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.accentColor.opacity(focused ? 0.65 : 0)))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
    }
}

struct InspectorSection<Content: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    let content: Content
    @State private var expanded = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ title: String, symbol: String, tint: Color, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.26)) { expanded.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: symbol).foregroundStyle(tint)
                        .frame(width: 25, height: 25)
                        .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))
                    Text(title).font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                }
                .padding(12).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityValue(expanded ? "Expanded" : "Collapsed")
            if expanded {
                Divider().padding(.horizontal, 12)
                content.transition(.opacity)
            }
        }
        .background(.background.opacity(0.45), in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(.primary.opacity(0.07)).allowsHitTesting(false))
        .padding(.horizontal, 10).padding(.bottom, 10)
    }
}
