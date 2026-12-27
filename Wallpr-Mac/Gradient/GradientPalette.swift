import Foundation

enum PaletteCategory: String, CaseIterable {
    case standard = "Default", colorful = "Colorful", dark = "Dark", light = "Light", oled = "OLED"
}

struct GradientPalette: Identifiable {
    let id: Int
    let name: String
    let colors: [GradientColor]
    let swatches: [UInt32]
    let tone: WallpaperTone
    let category: PaletteCategory
    private let searchText: String

    private init(_ id: Int, _ name: String, _ swatches: [UInt32], tone: WallpaperTone = .default, category: PaletteCategory? = nil) {
        self.id = id
        self.name = name
        self.tone = tone
        let toneCategory: PaletteCategory = switch tone {
        case .default: .standard
        case .dark: .dark
        case .light: .light
        case .oled: .oled
        }
        self.category = category ?? toneCategory
        self.swatches = swatches
        colors = swatches.map(GradientColor.init(hex:))
        searchText = ([name, tone.title, self.category.rawValue] + swatches.map(Self.colorKeyword)).joined(separator: " ")
    }

    func stops() -> [GradientStop] {
        colors.enumerated().map { index, color in
            GradientStop(id: index, color: color, position: Double(index) / Double(colors.count - 1))
        }
    }

    // One authored collection supplies both the browser and random generation.
    static let catalog: [Self] = [
        // Colorful collection
        .init(1100, "Neon Currents", [0x050520, 0x0828B3, 0x00C8F6, 0x7226DB, 0xFD14C2, 0xFF3B24, 0xFFD065], category: .colorful),
        .init(1101, "Prismatic Tide", [0x080D3A, 0x1745D4, 0x05BFE5, 0x32E5C5, 0xB3F77C, 0xFFDF71], category: .colorful),
        .init(1102, "Electric Hibiscus", [0x1B073C, 0x5D1BC5, 0xC527D9, 0xFF397E, 0xFF8452, 0xFFD287], category: .colorful),
        .init(1103, "Solar Arcade", [0x10134C, 0x2F37C3, 0x9560E9, 0xF35FAE, 0xFF7850, 0xFFC64F], category: .colorful),
        .init(1104, "Iridescent Harbor", [0x081C3C, 0x0B65A9, 0x11C6CD, 0x70DFBA, 0xD5D889, 0xF69A75], category: .colorful),
        .init(1105, "Ultraviolet Pulse", [0x080D31, 0x163DAF, 0x3E87F0, 0xA146E1, 0xED3BAC, 0xFF758A], category: .colorful),
        .init(1106, "Tropical Spectrum", [0x102552, 0x145EC4, 0x27B6DC, 0x55D7AD, 0xDFE06B, 0xFFAD57, 0xF16679], category: .colorful),
        // Default collection
        .init(1000, "Quiet Orchard", [0x182350, 0x6B61BB, 0xB6A6F0], tone: .default),
        .init(1001, "Velvet Reverie", [0x142143, 0x346CB1, 0x85D5EE], tone: .default),
        .init(1002, "Underwater Letters", [0x103044, 0x256B78, 0x5CB9A7], tone: .default),
        .init(1003, "Borrowed Mist", [0x3E204B, 0xA4547D, 0xF1ACB0], tone: .default),
        .init(1004, "Wandering Dawn", [0x572C45, 0xCD6B74, 0xF6AF89], tone: .default),
        .init(1005, "Hushed Bloom", [0x382735, 0xA66F61, 0xF3CCAA], tone: .default),
        .init(1006, "Moss in Mist", [0x203833, 0x557A62, 0xB4CFA4], tone: .default),
        .init(1007, "Tender Gardens", [0x263646, 0x98B0C7], tone: .default),
        .init(1008, "Hidden Petals", [0x27365A, 0x5A5FA4, 0x879AD4, 0xACDCE2], tone: .default),
        .init(1009, "Drifting Glass", [0x482C55, 0x894E83, 0xCA7EA6, 0xF9D0BD], tone: .default),
        .init(1010, "Still Fireflies", [0x253663, 0x7354A0, 0xAF649B, 0xDF8A9B, 0xF1B482], tone: .default),
        .init(1011, "Paper Embers", [0x19385C, 0x3F668E, 0x6E98A4, 0xA6BEB2, 0xD6DAC4], tone: .default),
        .init(1012, "Lunar Distance", [0x162E51, 0x5274BD], tone: .default),
        .init(1013, "Hollow Halflight", [0x7B5142, 0xF0BE75], tone: .default),
        .init(1014, "Silver Tides", [0x605380, 0x9F81A7, 0xD3A6B8, 0xF3CBC1], tone: .default),
        .init(50, "Slow Water", [0x30244F, 0xB45E83, 0xF5B882, 0xFCE4BB], tone: .default),
        .init(51, "Ocean in Motion", [0x061C36, 0x125B79, 0x28A6A1, 0xB3E5CA], tone: .default),
        .init(52, "Fern Reverie", [0x182D2A, 0x496E4B, 0xA8BE73, 0xE2DFB2], tone: .default),
        .init(53, "Soft Silence", [0x301C4E, 0x7754A5, 0xCD8FC2, 0xF4C9CA], tone: .default),
        .init(54, "Faint Moonlight", [0x361A2C, 0xA03E48, 0xE98454, 0xF8D38D], tone: .default),
        .init(55, "Fleeting Daybreak", [0x19355A, 0x6388B4, 0xB8D5DF, 0xEDF3E9], tone: .default),
        .init(58, "Restless Afterglow", [0x202B36, 0x526576, 0xB2B4A9, 0xE9E3D4], tone: .default),
        .init(59, "Terracotta Echoes", [0x3E292D, 0x976056, 0xCF9A7F, 0xEEE0C6], tone: .default),
        .init(60, "Weightless Mirrors", [0x143D4A, 0x4B8A88, 0xA6CBC0, 0xE7E9D8], tone: .default),
        .init(61, "Half-lit Elsewhere", [0x2A203D, 0x674A75, 0xA77B9B, 0xE3BBC1], tone: .default),
        .init(63, "The Hour Before", [0x111C37, 0x364B7A, 0x7286B2, 0xC4CADC], tone: .default),
        .init(64, "Lost Memory", [0x302728, 0x7C4E44, 0xBC7B59, 0xE7BD85], tone: .default),
        .init(68, "A Thousand Colors", [0xE94D59, 0xF49442, 0xF3D45B, 0x68C987, 0x49B8D5, 0x647CE0, 0xA860C7], tone: .default),
        .init(69, "Gentle Evening", [0x29214C, 0x67417D, 0xB75D88, 0xE98A79, 0xF5C78E, 0xF9E5BB], tone: .default),
        .init(70, "Dreaming Hours", [0x103B52, 0x176E83, 0x3FB7AE, 0xA6D8B8, 0xF1D99C, 0xED9E79], tone: .default),
        .init(71, "Wildflower Hush", [0x36436E, 0x816BB4, 0xC594C4, 0xEEB9AA, 0xEBD381, 0x9DBC82], tone: .default),
        .init(1031, "Woven Starlight", [0x101B3C, 0x355A9A, 0x82BBD0, 0xE7C9B0], tone: .default),
        .init(1032, "Midnight Clouds", [0x241A49, 0x704E9D, 0xC786AF, 0xF2C797], tone: .default),
        .init(1033, "Falling Current", [0x123B4A, 0x317D83, 0x89BEAA, 0xDBDCB3], tone: .default),
        .init(1034, "Amber Solstice", [0x48233A, 0xA45458, 0xE99A6B, 0xF6D9A5], tone: .default),
        .init(1035, "Dusk in Bloom", [0x342A4F, 0x765D89, 0xC49C9E, 0xEAD3BD], tone: .default),
        .init(1036, "Meadow of Light", [0x143D3C, 0x4A7865, 0xA8B77E, 0xE8D6A3], tone: .default),
        .init(1037, "Lullaby in Blue", [0x282451, 0x4E65A0, 0x9AA3D2, 0xE8BDAF], tone: .default),
        .init(1038, "Rosewater Hours", [0x502943, 0x9C596B, 0xD99E91, 0xE8CFAE], tone: .default),
        .init(1039, "Stone and Linen", [0x332E38, 0x806C69, 0xC0A48D, 0xE9DAC5], tone: .default),
        .init(1040, "Quiet Inlet", [0x202D49, 0x536A91, 0x91A9BA, 0xD9D5C4], tone: .default),
        .init(1041, "Misted Stillness", [0x243B37, 0x60877A, 0xADC2A5, 0xE5D9C1], tone: .default),
        .init(1042, "A Waking Memory", [0x3F3040, 0x856477, 0xB79AA2, 0xE1C9BD], tone: .default),
        .init(1043, "Vesper Passage", [0x34365A, 0x6F79A4, 0xB0B9C9, 0xEED7C7], tone: .default),
        .init(1044, "Summer Shadows", [0x523744, 0xA27778, 0xD6B1A2, 0xF0D9C3], tone: .default),
        .init(1045, "Winter Softness", [0x172B43, 0x375F78, 0x6EA5A3, 0xC6D5B9], tone: .default),
        .init(1046, "Autumn Echoes", [0x2F3153, 0x655D8A, 0xA68EAC, 0xDBC0BD], tone: .default),
        .init(1047, "The Last Ember", [0x3E2D25, 0x886442, 0xC9A66E, 0xEBD8A7], tone: .default),
        .init(1048, "Morning Air", [0x45304A, 0x916D89, 0xC9A7B0, 0xF0D6C7], tone: .default),
        // Dark collection
        .init(2000, "Lanterns Below", [0x091527, 0x193652, 0x365B67, 0x8B5C56, 0xC08958], tone: .dark),
        .init(2001, "Embers in Rain", [0x1B1027, 0x48235B, 0x8A394F, 0xC57147, 0xD3A75F], tone: .dark),
        .init(2002, "Velvet Current", [0x081C2C, 0x164B66, 0x3C688D, 0x806290, 0xB67B8C], tone: .dark),
        .init(2003, "Vesper Orchard", [0x131B1D, 0x365442, 0x78815A, 0xA47665, 0xBB8C95], tone: .dark),
        .init(2004, "Gilded Silence", [0x1B132A, 0x4A315C, 0x76565D, 0xAB794B, 0xC6AB6A], tone: .dark),
        .init(2005, "After the Storm", [0x101927, 0x28455D, 0x537A83, 0x908B7B, 0xC2A982], tone: .dark),
        .init(2006, "The Long Blue", [0x0A1630, 0x233B76, 0x55568E, 0x9A6E83, 0xC48D6C], tone: .dark),
        .init(2007, "Mothlight", [0x1D1423, 0x563449, 0x8F635F, 0xB3946B, 0xC9B782], tone: .dark),
        .init(2008, "Fallen Constellations", [0x11142E, 0x2D3770, 0x614A83, 0xA05D7D, 0xC98975], tone: .dark),
        .init(2009, "Copper Weather", [0x121F28, 0x2F5662, 0x6E7069, 0xA26B4D, 0xD09B62], tone: .dark),
        .init(2010, "Where Moss Sleeps", [0x131B23, 0x2F4D4A, 0x5C795E, 0x9A905B, 0xC5AD7C], tone: .dark),
        .init(2011, "The Violet Hour", [0x18132A, 0x3E285C, 0x755098, 0xB3738C, 0xD3A177], tone: .dark),
        .init(2012, "Tide in Amber", [0x0B1C2B, 0x224B69, 0x50807F, 0x9B8A66, 0xC8A25B], tone: .dark),
        .init(2013, "Thorn and Sky", [0x1D1427, 0x572B52, 0x8E536A, 0xB98A76, 0x9CAC99], tone: .dark),
        .init(2014, "Lunar Nectar", [0x141A2D, 0x3C4079, 0x776996, 0xAA8D94, 0xD1B597], tone: .dark),
        .init(2015, "Fading Fireflies", [0x161523, 0x493660, 0x796A73, 0x9C935D, 0xC2B774], tone: .dark),
        .init(2016, "A Quiet Eclipse", [0x101727, 0x303D5B, 0x655C70, 0xA47970, 0xD2A17B], tone: .dark),
        .init(2017, "Tangled Horizon", [0x191827, 0x4A3A6B, 0x7B6088, 0xAE8581, 0xCDA67B], tone: .dark),
        .init(2018, "Nocturne in Bloom", [0x1D1426, 0x592E56, 0x965675, 0xBC827D, 0xD0A583], tone: .dark),
        .init(2019, "Pine After Rain", [0x101E1B, 0x2B5548, 0x628074, 0x9E8A76, 0xC6A380], tone: .dark),
        .init(2020, "Gathered Dusk", [0x161B31, 0x3F456C, 0x706A80, 0xA5858D, 0xC9A598], tone: .dark),
        .init(2021, "Lantern in the Fog", [0x142128, 0x375863, 0x748B88, 0xB29E7D, 0xD3B77F], tone: .dark),
        .init(2022, "Velvet Equinox", [0x14132A, 0x3E3270, 0x845383, 0xC57970, 0xE0A658], tone: .dark),
        .init(2023, "The Teal Lantern", [0x0A2030, 0x185A75, 0x4B8F8B, 0xA5966F, 0xD0A360], tone: .dark),
        .init(2024, "Rose in Orbit", [0x1A132D, 0x4E346E, 0x8F5A8F, 0xC4898D, 0xDDB288], tone: .dark),
        .init(2025, "A Sky Remembered", [0x102039, 0x30588A, 0x6B91A7, 0xB0A99B, 0xD7B293], tone: .dark),
        .init(2026, "The Pollen Sea", [0x0C2430, 0x236675, 0x629C88, 0xB4B46F, 0xD4B675], tone: .dark),
        .init(2027, "The Golden Hourglass", [0x21152A, 0x603C64, 0xA16C6C, 0xD29B66, 0xE2C58A], tone: .dark),
        .init(2028, "Drift into Green", [0x0D2325, 0x285F58, 0x659880, 0xA8B58B, 0xD0B998], tone: .dark),
        .init(2029, "The Hidden Harbor", [0x0A202B, 0x23546B, 0x5B8489, 0xA3A393, 0xD0B994], tone: .dark),
        .init(2030, "The Harvest Moon", [0x211920, 0x62433F, 0xA27352, 0xC7A068, 0xDACA87], tone: .dark),
        .init(2031, "Burnished Horizon", [0x191729, 0x494269, 0x8B6C7A, 0xC49882, 0xDCC0A0], tone: .dark),
        .init(2032, "A Candle on Neptune", [0x10152E, 0x36478B, 0x924C85, 0xD37B56, 0xB4A85E], tone: .dark),
        .init(2033, "Mulberry Tides", [0x22122F, 0x6E346D, 0xAB6B91, 0x72928A, 0x7BB5A2], tone: .dark),
        .init(2034, "The Fox and the Sea", [0x152032, 0x325F78, 0x899080, 0xC77E55, 0xDC9E55], tone: .dark),
        .init(2035, "Glassbird", [0x0A2031, 0x2E7287, 0x74A6A0, 0xB98D9F, 0xD4A0B2], tone: .dark),
        .init(2036, "Midnight Marigold", [0x17132E, 0x49367B, 0x936192, 0xD29A5A, 0xDFC671], tone: .dark),
        .init(2037, "In a Hidden Valley", [0x10251E, 0x3B7153, 0x8D9A69, 0xB97C83, 0xD7A2A6], tone: .dark),
        .init(2038, "Ultraviolet Orchard", [0x1B102F, 0x533883, 0x9A5A9F, 0xC99196, 0xC6B36F], tone: .dark),
        .init(2039, "The Opal Hour", [0x11212B, 0x315E75, 0x6B839D, 0xB3879A, 0xD9B79A], tone: .dark),
        .init(2040, "A Small Wildfire", [0x1A1327, 0x4D2958, 0x9A465B, 0xD17A4E, 0xDFAD62], tone: .dark),
        .init(2041, "Faded Festival", [0x141E33, 0x364E82, 0x775D98, 0xBC7795, 0xD6A884], tone: .dark),
        .init(2042, "A Leaf of Night", [0x132620, 0x416D51, 0x8C9B65, 0xC28877, 0xDBB3A1], tone: .dark),
        .init(2043, "Velvet Nightfall", [0x160D24, 0x3A1D48, 0x773B68, 0xB36A83], tone: .dark),
        .init(2044, "Distant Canvas", [0x1B1020, 0x472840, 0x85566A, 0xB8888A], tone: .dark),
        .init(2045, "Borrowed Rivers", [0x101D17, 0x284F38, 0x4D8051, 0x94A46B], tone: .dark),
        .init(2046, "Wandering Distance", [0x11172D, 0x283B76, 0x725095, 0xB66974, 0xD28B57], tone: .dark),
        .init(2047, "Hushed Solitude", [0x171328, 0x4C2862, 0x9B3F77, 0xD16B72], tone: .dark),
        .init(2048, "Fading Echoes", [0x09242D, 0x14556A, 0x437A80, 0xBC8C6C], tone: .dark),
        .init(2049, "Tender Current", [0x241318, 0x6F263B, 0xB44840, 0xE09146], tone: .dark),
        .init(2050, "Hidden Daybreak", [0x10231A, 0x26604A, 0x61935A, 0xB2AD66], tone: .dark),
        .init(2051, "Drifting Gardens", [0x131629, 0x3A3782, 0x8759AD, 0xC290B7], tone: .dark),
        .init(2052, "Still Shore", [0x0C1D25, 0x33525C, 0x7E756E, 0xC3A16F], tone: .dark),
        .init(2053, "Paper Stillness", [0x201121, 0x532A60, 0x8D5D9A, 0xD198A2], tone: .dark),
        .init(2054, "Lunar Evening", [0x101B1A, 0x345340, 0x72814D, 0xC4A85C], tone: .dark),
        .init(2055, "Hollow Water", [0x0C1A35, 0x264B89, 0x5B87AE, 0xD1A388], tone: .dark),
        .init(2056, "Silver Warmth", [0x16271E, 0x417058, 0x73987B, 0xBBBC91], tone: .dark),
        .init(2057, "Slow Stars", [0x13121F, 0x3F2B51, 0x754C72, 0xB36A76, 0xC99B70], tone: .dark),
        .init(2058, "Golden Dreams", [0x0B2220, 0x185A54, 0x398F7A, 0x9ABF89], tone: .dark),
        .init(2059, "Wild Mirrors", [0x111B31, 0x263E76, 0x596FAD, 0xA48AB4], tone: .dark),
        .init(2060, "Soft Fireflies", [0x130E24, 0x3A245E, 0x684B98, 0xB266A3, 0xD59B83], tone: .dark),
        .init(2061, "Faint Veil", [0x251923, 0x684352, 0x9F747B, 0xCBA791], tone: .dark),
        // Light collection
        .init(3000, "Blue Morning", [0xE5EAF8, 0xC8D6F1, 0xA9C3E5, 0x91A9D7], tone: .light),
        .init(3001, "A Blush of Morning", [0xF8E8E4, 0xF1C7C0, 0xE5A6A5, 0xC5869E], tone: .light),
        .init(3002, "Sleepy Meadow", [0xEFF1DF, 0xD5DFC4, 0xB3C9AB, 0x8CAD94], tone: .light),
        .init(3003, "Luminous Horizon", [0xFFF0D9, 0xF6D8AE, 0xE6B98D, 0xCE9680], tone: .light),
        .init(3004, "Faraway Horizons", [0xE7F1EE, 0xC4E2DB, 0x9CC9C3, 0x7DA9B3], tone: .light),
        .init(3005, "Violet Paper", [0xF4EAF6, 0xDDCDE9, 0xC4AFD7, 0xA992C5], tone: .light),
        .init(3006, "Peach at Daybreak", [0xFBECEB, 0xF5D2C7, 0xE9AD9E, 0xD98E89], tone: .light),
        .init(3007, "A Fold of Linen", [0xF4F1E8, 0xE2DACE, 0xC9BBAA, 0xA8988B], tone: .light),
        .init(3008, "Gilded Veil", [0xFAF0DA, 0xF3DDAA, 0xE4C782, 0xC9A56B], tone: .light),
        .init(3009, "Rose Petal Sky", [0xF8EAF0, 0xEBCEDD, 0xDAB1C9, 0xC28FAF], tone: .light),
        .init(3010, "Tidal Solitude", [0xF3F1E2, 0xE1E0BD, 0xC6CB94, 0xAAB575], tone: .light),
        .init(3011, "A Dream in Pastel", [0xDCE9FF, 0xBECFFF, 0xCBAEEB, 0xE9AFCE, 0xF8D2BB], tone: .light),
        .init(3012, "Rainlit Reverie", [0xFFF1D6, 0xFBD7A2, 0xF5AA86, 0xE68686], tone: .light),
        .init(3013, "Sea-worn Warmth", [0xDDF7F0, 0xAFE8D4, 0x8BCBC3, 0x9DAFE2, 0xD5B6E9], tone: .light),
        .init(3014, "Honeyed Haze", [0xFDF1C7, 0xF6D77B, 0xEDB487, 0xE99B9F], tone: .light),
        .init(3015, "The First Leaf", [0xE7F5E0, 0xBDE4AC, 0x97CEAD, 0x91C7D9], tone: .light),
        .init(3016, "Twilight Bloom", [0xFDE9EF, 0xF6C3D0, 0xEA9EAD, 0xD1A2D8], tone: .light),
        .init(3017, "Wistful Rainfall", [0xE1F1FF, 0xB5D5F6, 0x9CB9EB, 0xC0A7D7], tone: .light),
        .init(3018, "Open Gardens", [0xFCF1D9, 0xEAD5AA, 0xCACD9E, 0xA8C7AD], tone: .light),
        .init(3019, "Slowly Turning Petals", [0xFCE6DF, 0xF3BDA7, 0xD6969B, 0xB9A0C5], tone: .light),
        .init(3020, "Dancing Glass", [0xE5F4F4, 0xB7E5E1, 0x90C9D0, 0xA3B6DA], tone: .light),
        .init(3021, "Winding Fireflies", [0xFDF6DC, 0xF0E4A5, 0xD3D08B, 0xA9C393], tone: .light),
        .init(3022, "Softly Falling Embers", [0xEFE5FC, 0xD7BDF4, 0xC498DC, 0xE4AEC9], tone: .light),
        .init(3023, "A Distant Shore", [0xE2F4FF, 0xB2DEF5, 0x83C2DD, 0x83A4D7], tone: .light),
        .init(3024, "Somewhere Beyond Halflight", [0xEEF6DC, 0xD1EAA9, 0xAED18F, 0x90BEA4], tone: .light),
        .init(3025, "Beneath Tides", [0xF5E9FF, 0xDABFF1, 0xADA6E3, 0x93BBD9], tone: .light),
        .init(3026, "Garden After Rain", [0xE2F7F1, 0xB5E8D3, 0x87D3B7, 0x7DBBC6], tone: .light),
        .init(3027, "A Trace of Haze", [0xF7E5EC, 0xEABAC6, 0xD898A9, 0xC49BBE], tone: .light),
        .init(3028, "The Shape of Wildflowers", [0xFDF4CF, 0xF8DF8F, 0xE9B977, 0xD7967E], tone: .light),
        .init(3029, "Echoes of Silence", [0xF6EAE2, 0xE0C8B3, 0xC5AC98, 0xA69CA5], tone: .light),
        .init(3030, "A Study in Moonlight", [0xFCE9DC, 0xF1C7A7, 0xE2A78E, 0xC994A8], tone: .light),
        .init(3031, "Quiet Dawn", [0xF9F1DF, 0xEDDAB8, 0xD5C2A3, 0xB4B5A5], tone: .light),
        // Oled collection
        .init(4000, "A Distant Signal", [0x000000, 0x000000, 0x0A102A, 0x263E7E, 0x805481, 0xC47A68], tone: .oled),
        .init(4001, "Tide of Stars", [0x000000, 0x000000, 0x071D28, 0x145064, 0x36817F, 0xA59965], tone: .oled),
        .init(4002, "Beneath the Ember", [0x000000, 0x000000, 0x220E1C, 0x66304C, 0xA94C4B, 0xD78C50], tone: .oled),
        .init(4003, "Night in Bloom", [0x000000, 0x000000, 0x140D2B, 0x413479, 0x835F9D, 0xC88C98], tone: .oled),
        .init(4004, "Celestial Orchard", [0x000000, 0x000000, 0x121822, 0x384B57, 0x647B65, 0xAC9663], tone: .oled),
        .init(4005, "After the Last Light", [0x000000, 0x000000, 0x1D0D20, 0x5F284C, 0x9A5362, 0xC18D70], tone: .oled),
        .init(4006, "The Sleeping Forest", [0x000000, 0x000000, 0x0B1B16, 0x28563F, 0x688359, 0xAB9868], tone: .oled),
        .init(4007, "Echoes of Copper", [0x000000, 0x000000, 0x141421, 0x42415D, 0x845763, 0xC58B5E], tone: .oled),
        .init(4008, "Vanishing Point", [0x000000, 0x000000, 0x0C1A28, 0x2C475F, 0x68777F, 0xB39D80], tone: .oled),
        .init(4009, "The Glass Hour", [0x000000, 0x000000, 0x071D22, 0x205857, 0x5B897E, 0xB4A482], tone: .oled),
        .init(4010, "Wandering Magenta", [0x000000, 0x000000, 0x190D2B, 0x4E286A, 0x944A86, 0xC87D8F], tone: .oled),
        .init(4011, "Deepwater Lantern", [0x000000, 0x000000, 0x09162C, 0x1B4374, 0x477482, 0xAD9175], tone: .oled),
        .init(4012, "A Lantern Between Worlds", [0x000000, 0x000000, 0x1A0E21, 0x532940, 0x916052, 0xC19468], tone: .oled),
        .init(4013, "Sable Constellation", [0x000000, 0x000000, 0x10162C, 0x2B3D69, 0x68647A, 0xB69482], tone: .oled),
        .init(4014, "Auburn Blue", [0x000000, 0x000000, 0x11162B, 0x364670, 0x765570, 0xB17960], tone: .oled),
        .init(4015, "A Window to Elsewhere", [0x000000, 0x000000, 0x140F2B, 0x3C2D69, 0x765288, 0xB9878D], tone: .oled),
        .init(4016, "Violet After Rain", [0x000000, 0x000000, 0x12142B, 0x313E71, 0x6D6491, 0xAF879C], tone: .oled),
        .init(4017, "Ink and Honey", [0x000000, 0x000000, 0x151622, 0x454258, 0x82715E, 0xBBA06B], tone: .oled),
        .init(4018, "Stillness in Color", [0x000000, 0x000000, 0x171128, 0x4B3566, 0x88627C, 0xB99483], tone: .oled),
        .init(4019, "Blackberry Comet", [0x000000, 0x000000, 0x13102C, 0x453578, 0x9B4F88, 0xD39560], tone: .oled),
        .init(4020, "Jasmine at Midnight", [0x000000, 0x000000, 0x141127, 0x4C315F, 0x99725B, 0xC5AD70], tone: .oled),
        .init(4021, "Dreams in Transit", [0x000000, 0x000000, 0x0E1B30, 0x24517D, 0x66818E, 0xBD9B85], tone: .oled),
        .init(4022, "The Orchid Compass", [0x000000, 0x000000, 0x1B102A, 0x6B3463, 0xA75E75, 0xC49B6B], tone: .oled),
        .init(4023, "Waking at Sea", [0x000000, 0x000000, 0x0B1C27, 0x1A5873, 0x4C967D, 0xB6AA5C], tone: .oled),
        .init(4024, "Paper Moons", [0x000000, 0x000000, 0x121C28, 0x335466, 0x6B8C88, 0xC0A984], tone: .oled),
        .init(4025, "The Kingfisher Dream", [0x000000, 0x000000, 0x09192E, 0x1B537D, 0x4B8C83, 0xC09A56], tone: .oled),
        .init(4026, "Lichen and Fire", [0x000000, 0x000000, 0x0B2019, 0x2D644A, 0x7C945A, 0xC47D5D], tone: .oled),
        .init(4027, "Beneath a Painted Sky", [0x000000, 0x000000, 0x10182C, 0x31517C, 0x7A7699, 0xC28B88], tone: .oled),
        .init(4028, "Saltwater Ember", [0x000000, 0x000000, 0x091C28, 0x1A5D72, 0x638D7A, 0xCA8D56], tone: .oled),
        .init(4029, "Ink Among Flowers", [0x000000, 0x000000, 0x180F25, 0x5A315F, 0xA95A83, 0xD39C95], tone: .oled),
        .init(4030, "The Night Orchard", [0x000000, 0x000000, 0x101A22, 0x345B51, 0x7C925D, 0xBF995E], tone: .oled),
        .init(4031, "Dusk in Flight", [0x000000, 0x000000, 0x18112C, 0x4C3D7B, 0x8D6B95, 0xC49485], tone: .oled),
        .init(4032, "Fleeting Shadows", [0x000000, 0x000000, 0x1D0B2A, 0x61236C, 0xB44F91], tone: .oled),
        .init(4033, "Restless Starlight", [0x000000, 0x000000, 0x251022, 0x662C5C, 0xA85185, 0xD4887A], tone: .oled),
    ]

    static func filtered(search: String = "", tone: WallpaperTone? = nil, colorCount: Int = 0, category: PaletteCategory? = nil) -> [Self] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return catalog.filter { palette in
            (tone == nil || palette.tone == tone) && (category == nil || palette.category == category) &&
            words.allSatisfy { palette.searchText.localizedCaseInsensitiveContains($0) } &&
            (colorCount == 0 || (colorCount == 5 ? palette.colors.count >= 5 : palette.colors.count == colorCount))
        }
    }

    // Search remains useful even when a poetic name does not mention its colors.
    private static func colorKeyword(_ hex: UInt32) -> String {
        let red = Double((hex >> 16) & 255) / 255
        let green = Double((hex >> 8) & 255) / 255
        let blue = Double(hex & 255) / 255
        let high = max(red, green, blue), low = min(red, green, blue), delta = high - low
        if high < 0.08 { return "black" }
        if delta < 0.035 || delta / high < 0.12 { return high > 0.8 ? "white cream neutral" : "gray grey neutral" }
        var hue: Double
        if high == red { hue = (green - blue) / delta }
        else if high == green { hue = (blue - red) / delta + 2 }
        else { hue = (red - green) / delta + 4 }
        if hue < 0 { hue += 6 }
        switch hue {
        case ..<0.25, 5.75...: return "red crimson"
        case ..<0.8: return "orange coral peach"
        case ..<1.4: return "yellow gold amber"
        case ..<2.5: return "green lime olive"
        case ..<3.3: return "teal turquoise mint"
        case ..<4.2: return "blue cyan aqua"
        case ..<5.0: return "purple violet indigo"
        default: return "pink rose magenta"
        }
    }

    /// Use the same operation for hover previews and committed palette choices.
    static func apply(_ stops: [GradientStop], to composition: inout WallpaperComposition) {
        composition.gradient.stops = stops
    }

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
