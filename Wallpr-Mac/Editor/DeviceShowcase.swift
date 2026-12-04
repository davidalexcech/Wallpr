import SwiftUI

struct DeviceShowcase: View {
    let device: WallpaperDevice
    let composition: WallpaperComposition
    let isEditing: Bool

    var body: some View {
        GeometryReader { proxy in
            let screen = screenSize(in: proxy.size)
            Group {
                switch device {
                case .mac:
                    laptop(screen)
                case .iPhone:
                    handheld(screen, isPhone: true)
                case .iPadPortrait, .iPadLandscape:
                    handheld(screen, isPhone: false)
                }
            }
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(device.name) wallpaper preview")
    }

    private func screenSize(in room: CGSize) -> CGSize {
        let inset = device == .mac ? CGSize(width: 62, height: 37) : CGSize(width: 31, height: 31)
        let height = max(1, min((room.width - inset.width) / device.size.aspect, room.height - inset.height))
        return CGSize(width: height * device.size.aspect, height: height)
    }

    private func display(_ size: CGSize, cornerRadius: Double) -> some View {
        GradientPreview(composition: composition, isEditing: isEditing, viewport: device.size)
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    private func laptop(_ size: CGSize) -> some View {
        let lid = RoundedRectangle(cornerRadius: 13)
        return VStack(spacing: 0) {
            display(size, cornerRadius: 5)
                .overlay(alignment: .top) {
                    UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4)
                        .fill(.black)
                        .frame(width: size.width * 0.083, height: 7)
                        .accessibilityHidden(true)
                }
                .padding(8)
                .background(.black, in: lid)
                .overlay { lid.strokeBorder(Color(white: 0.27), lineWidth: 1) }

            UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10)
                .fill(LinearGradient(colors: [Color(white: 0.52), Color(white: 0.22)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: size.width + 58, height: 10)
                .overlay(alignment: .top) {
                    Capsule()
                        .fill(Color(white: 0.26))
                        .frame(width: size.width * 0.17, height: 3)
                }
                .accessibilityHidden(true)
        }
        .shadow(color: .black.opacity(0.25), radius: 11, y: 7)
    }

    private func handheld(_ size: CGSize, isPhone: Bool) -> some View {
        let bezel = isPhone ? 7.0 : 11.0
        let radius = isPhone ? min(29, size.width * 0.16) : 14
        let shell = RoundedRectangle(cornerRadius: radius + bezel)
        return display(size, cornerRadius: radius)
            .overlay(alignment: .top) {
                if isPhone {
                    Capsule().fill(.black)
                        .frame(width: size.width * 0.24, height: size.width * 0.055)
                        .padding(.top, 6)
                        .accessibilityHidden(true)
                }
            }
            .padding(bezel)
            .background(Color(white: 0.075), in: shell)
            .overlay { shell.strokeBorder(Color(white: 0.36), lineWidth: 1) }
            .overlay(alignment: device == .iPadPortrait ? .trailing : .top) {
                if !isPhone {
                    Circle().fill(Color(white: 0.25))
                        .frame(width: 3.5, height: 3.5)
                        .padding(4)
                        .accessibilityHidden(true)
                }
            }
            .shadow(color: .black.opacity(0.23), radius: 10, y: 5)
    }
}
