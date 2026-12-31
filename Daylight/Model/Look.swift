import Foundation

/// Everything a theme decides about the desktop and the Dock.
nonisolated struct Look: Codable, Hashable, Sendable {
    /// Icon sizes Daylight's Dock offers, in points.
    static let dockSizes: ClosedRange<Double> = 32...80

    var wallpaper: Wallpaper
    var showsClock = true
    var showsApps = true
    var showsDesktopItems = true
    var appearance = Appearance.light
    var dock: DockStyle
    var dockSize: Double
    /// Icons wear the theme's colors until pointed at, unless this is on.
    var keepsIconColors = false
    /// Nil in looks saved before there was glass.
    var isGlass: Bool?
    var hidesDock = false
    var animatesDock = true
}

/// What the icons are made of.
nonisolated enum IconFinish: CaseIterable {
    case solid, glass, original

    var title: String {
        switch self {
        case .solid: "Solid"
        case .glass: "Glass"
        case .original: "Original"
        }
    }
}

nonisolated extension Look {
    var finish: IconFinish {
        get { keepsIconColors ? .original : isGlass == true ? .glass : .solid }
        set {
            keepsIconColors = newValue == .original
            isGlass = newValue == .glass ? true : nil
        }
    }
}

nonisolated enum Wallpaper: Codable, Hashable, Sendable {
    case art(WallpaperArt)
    case file(URL)
}

nonisolated enum Appearance: String, Codable, Sendable {
    case light, dark
}

nonisolated enum DockStyle: String, Codable, CaseIterable, Sendable {
    case sill, pebbles, ridge, slices, vine, crest

    var title: String {
        switch self {
        case .sill: "Sill"
        case .pebbles: "Sea Glass"
        case .ridge: "Sunrise"
        case .slices: "Slices"
        case .vine: "Vine"
        case .crest: "Crest"
        }
    }

    /// The colors its icons come in, taken in turn along the Dock.
    var tiles: [UInt32] {
        switch self {
        case .sill: [0xC9704A, 0xDDA044, 0x8A9A68, 0xA8604A, 0xC79E6E]
        case .pebbles: [0x2B9DB3, 0x5DBFA9, 0x1C7898, 0xF08C70, 0x47B4CE]
        case .ridge: [0x5B76C9, 0xEE9C8E, 0x8198E0, 0x4460AE, 0xF2B07C]
        case .slices: [0xF58220, 0xF0B400, 0xF0605F, 0x8DB020]
        case .vine: [0x4E9A41, 0x86B93E, 0x2F7F52, 0xE8849B, 0x6AAB4C]
        case .crest: [0xDC7660, 0xB85678, 0xF0A064, 0x8C4A74, 0xE58E7E]
        }
    }

    /// Dark enough to read as text on cream.
    var text: UInt32 {
        switch self {
        case .sill: 0x6B3F22
        case .pebbles: 0x0C5268
        case .ridge: 0x2F4888
        case .slices: 0x9A3D00
        case .vine: 0x23581F
        case .crest: 0x74324F
        }
    }

    func tile(at index: Int) -> UInt32 { tiles[index % tiles.count] }
}

nonisolated extension UInt32 {
    /// The light color all icon artwork is printed in.
    static let cream: UInt32 = 0xFFFAF0
}

nonisolated struct Theme: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var look: Look
}

nonisolated extension Theme {
    static let builtIns: [Theme] = [
        Theme(id: "windowlight", name: "Windowlight", look: Look(wallpaper: .art(.windowlight), dock: .sill, dockSize: 62)),
        Theme(id: "shallows", name: "Shallows", look: Look(wallpaper: .art(.shallows), dock: .pebbles, dockSize: 58)),
        Theme(id: "ridgeline", name: "Ridgeline", look: Look(wallpaper: .art(.ridgeline), dock: .ridge, dockSize: 64)),
        Theme(id: "citrus", name: "Citrus", look: Look(wallpaper: .art(.citrus), dock: .slices, dockSize: 52)),
        Theme(id: "canopy", name: "Canopy", look: Look(wallpaper: .art(.canopy), dock: .vine, dockSize: 62)),
        Theme(id: "dune", name: "Dune", look: Look(wallpaper: .art(.dune), dock: .crest, dockSize: 62)),
    ]

    /// What makes a built-in theme itself, in a line.
    var note: String? {
        switch id {
        case "windowlight": "A sunny corner, with plants, a stack of books, and a cat on your apps."
        case "shallows": "Palms, clear water, and the time drawn in the sand."
        case "ridgeline": "Snowy peaks over a lake. Icons rise from behind the hills when you point at them."
        case "citrus": "An orange tree in the sun, and every app a slice of its fruit."
        case "canopy": "Deep in the woods, where apps grow along a vine and a squirrel lives."
        case "dune": "An oasis at dusk, with a caravan passing behind your apps."
        default: nil
        }
    }
}
