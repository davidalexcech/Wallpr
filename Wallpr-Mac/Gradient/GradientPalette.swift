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
        .init(50, "Dawn", [0x30244F, 0xB45E83, 0xF5B882, 0xFCE4BB]),
        .init(51, "Deep Ocean", [0x061C36, 0x125B79, 0x28A6A1, 0xB3E5CA]),
        .init(52, "Moss", [0x182D2A, 0x496E4B, 0xA8BE73, 0xE2DFB2]),
        .init(53, "Orchid", [0x301C4E, 0x7754A5, 0xCD8FC2, 0xF4C9CA]),
        .init(54, "Ember", [0x361A2C, 0xA03E48, 0xE98454, 0xF8D38D]),
        .init(55, "Glacier", [0x19355A, 0x6388B4, 0xB8D5DF, 0xEDF3E9]),
        .init(56, "Desert", [0x4A2C3B, 0xA96257, 0xDFA77B, 0xF2DFC1]),
        .init(57, "Night Garden", [0x17243B, 0x3D5970, 0x758E8A, 0xD3CBA5]),
        // Restrained neutrals anchor a single chromatic accent in each collection.
        .init(58, "Paper & Ink", [0x202B36, 0x526576, 0xB2B4A9, 0xE9E3D4]),
        .init(59, "Clay Studio", [0x3E292D, 0x976056, 0xCF9A7F, 0xEEE0C6]),
        .init(60, "Tidal Glass", [0x143D4A, 0x4B8A88, 0xA6CBC0, 0xE7E9D8]),
        .init(61, "Plum Velvet", [0x2A203D, 0x674A75, 0xA77B9B, 0xE3BBC1]),
        .init(62, "Citron Shadow", [0x202D2B, 0x566D46, 0xA7B96A, 0xE5E3AC]),
        .init(63, "Blue Hour", [0x111C37, 0x364B7A, 0x7286B2, 0xC4CADC]),
        .init(64, "Burnished Copper", [0x302728, 0x7C4E44, 0xBC7B59, 0xE7BD85]),
        .init(65, "Rose Mist", [0x4A344C, 0xA16C84, 0xD2A6AC, 0xF1DDD4]),
        .init(66, "Forest Floor", [0x172B2A, 0x3E5D4F, 0x81947A, 0xD0CEB3]),
        .init(67, "Violet Dusk", [0x252844, 0x5D5985, 0xA693B2, 0xDFCCD0]),
        .init(68, "Rainbow", [0xE94D59, 0xF49442, 0xF3D45B, 0x68C987, 0x49B8D5, 0x647CE0, 0xA860C7]),
        .init(69, "Afterglow", [0x29214C, 0x67417D, 0xB75D88, 0xE98A79, 0xF5C78E, 0xF9E5BB]),
        .init(70, "Tropical Tide", [0x103B52, 0x176E83, 0x3FB7AE, 0xA6D8B8, 0xF1D99C, 0xED9E79]),
        .init(71, "Wildflower", [0x36436E, 0x816BB4, 0xC594C4, 0xEEB9AA, 0xEBD381, 0x9DBC82]),
        .init(72, "Mineral", [0x252A3D, 0x4C6376, 0x8BADA8, 0xD6D6B6, 0xB49178, 0x705568]),
        .init(73, "Sorbet", [0xE88392, 0xF3B38C, 0xF6DBA3, 0xB9DDAE, 0x9FD5D9, 0xB9B0E5]),
    ]
}
