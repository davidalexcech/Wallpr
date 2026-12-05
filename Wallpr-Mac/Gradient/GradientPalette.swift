struct GradientPalette: Identifiable {
    let id: Int
    let name: String
    let colors: [GradientColor]

    private init(_ id: Int, _ name: String, _ swatches: [UInt32]) {
        self.id = id
        self.name = name
        colors = swatches.map(GradientColor.init(hex:))
    }

    func stops() -> [GradientStop] {
        colors.enumerated().map { index, color in
            GradientStop(id: index, color: color, position: Double(index) / Double(colors.count - 1))
        }
    }

    // Keep a legacy preset's ID aligned with its index in LegacyCatalog.
    static let starter: [Self] = [
        .init(17, "Silver", [0x272C31, 0xC7CFD7]),
        .init(1, "Blue", [0x082C50, 0xAFD1F8]),
        .init(11, "Amber", [0x3B2704, 0xFAC36E]),
        .init(6, "Blue & Orange", [0x62A8F8, 0xD8952E]),
        .init(7, "Violet & Yellow", [0xA195F5, 0xADAA32]),
        .init(8, "Turquoise & Coral", [0x1DBAC6, 0xF97772]),
        .init(9, "Green & Magenta", [0x54BF66, 0xD87DD8]),
        .init(24, "Twilight", [0x879EFA, 0xEA8A18, 0x94B32A]),
        .init(44, "Green Tea", [0x90B430, 0x8A9DFA, 0xDF7BCE]),
        .init(30, "Fire & Ice", [0xF97772, 0xBEA326, 0x1DBAC6, 0x8E9CFA]),
        .init(31, "Galactic Dust", [0x819FFB, 0xDE7BCF, 0xC79F24, 0x3EC173]),
        .init(48, "Mulberry & Lime", [0x5A2287, 0xB8E45C]),
        .init(49, "Rosewood & Mint", [0x8A3A65, 0x97E8CA]),
    ]
}
