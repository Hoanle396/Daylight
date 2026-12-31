import CoreGraphics

/// Where everything in a Daylight Dock goes. Lengths are multiples of the icon size,
/// so the same Dock can be drawn in miniature.
struct DockGeometry: Equatable {
    struct Slot: Equatable {
        var center: CGPoint
        /// In radians.
        var angle: CGFloat = 0
    }

    let style: DockStyle
    let count: Int
    /// The first icon after the gap that sets folders and Trash apart from apps.
    let split: Int
    let tile: CGFloat

    /// Icons shrink when there are too many for the screen.
    init(style: DockStyle, count: Int, split: Int? = nil, size: CGFloat, room: CGFloat) {
        let split = split ?? count
        self.init(style: style, count: count, split: split, tile: min(size, room / Self.width(style, count, split)))
    }

    private init(style: DockStyle, count: Int, split: Int, tile: CGFloat) {
        self.style = style
        self.count = count
        self.split = split
        self.tile = tile
    }

    func scaled(by scale: CGFloat) -> DockGeometry { DockGeometry(style: style, count: count, split: split, tile: tile * scale) }

    private static func pitch(_ style: DockStyle) -> CGFloat {
        switch style {
        case .sill, .crest: 1.18
        case .pebbles: 1.22
        case .ridge: 1.20
        case .slices: 1.48
        case .vine: 1.16
        }
    }

    /// Ground beyond the first and last icon, both ends together.
    private static func ends(_ style: DockStyle) -> CGFloat {
        switch style {
        case .sill: 3.4
        case .pebbles: 1.6
        case .ridge, .crest: 3.2
        case .slices: 0.4
        case .vine: 2.0
        }
    }

    private static let gap: CGFloat = 0.5

    private static func width(_ style: DockStyle, _ count: Int, _ split: Int) -> CGFloat { CGFloat(count) * pitch(style) + ends(style) + (split < count ? gap : 0) }

    var pitch: CGFloat { Self.pitch(style) * tile }
    /// Where the first icon's place begins.
    private var slot0: CGFloat { Self.ends(style) / 2 * tile }
    /// Tall enough for the icon that is pointed at and its name.
    var size: CGSize { CGSize(width: Self.width(style, count, split) * tile, height: tile * 3.1) }
    /// The part of the height the Dock fills at rest.
    var restHeight: CGFloat { tile * 1.9 }

    func slot(_ index: Int) -> Slot {
        let x = (Self.ends(style) / 2 + (index >= split ? Self.gap : 0)) * tile + (CGFloat(index) + 0.5) * pitch, h = size.height
        switch style {
        case .sill: return Slot(center: CGPoint(x: x, y: h - 1.02 * tile))
        case .pebbles: return Slot(center: CGPoint(x: x, y: h - (0.92 + 0.10 * sin(CGFloat(index) * 2.4)) * tile))
        case .ridge: return Slot(center: CGPoint(x: x, y: h - (1.04 + 0.05 * sin(CGFloat(index) * 1.7)) * tile))
        case .slices: return Slot(center: CGPoint(x: x, y: h - 0.95 * tile))
        case .vine:
            let side: CGFloat = index.isMultiple(of: 2) ? -1 : 1
            return Slot(center: CGPoint(x: x, y: ground(at: x) + side * 0.13 * tile), angle: side * 0.12)
        case .crest:
            let slope = (ground(at: x + 1) - ground(at: x - 1)) / 2
            return Slot(center: CGPoint(x: x + slope * tile * 0.5, y: ground(at: x) - 0.47 * tile), angle: atan(slope))
        }
    }

    /// Icons near the pointer rise with it and make room, like a wave passing under them.
    func swell(at index: Int, hovered: Int?, onlyHovered: Bool = false) -> (amount: CGFloat, push: CGFloat) {
        guard let hovered, !onlyHovered || hovered == index else { return (0, 0) }
        let distance = index - hovered, amounts: [CGFloat] = [1, 0.46, 0.14], pushes: [CGFloat] = [0, 0.20, 0.25, 0.14, 0.05], steps = abs(distance)
        return (steps < amounts.count ? amounts[steps] : 0, steps < pushes.count ? pushes[steps] * (distance < 0 ? -1 : 1) : 0)
    }

    var iconScale: CGFloat { style == .slices ? 0.92 : 1 }
    /// How far the icon that is pointed at leaves its place. On the hills it rises clear of the ridge, like the sun.
    var lift: CGFloat { style == .ridge ? 0.42 : 0.10 }
    static let growth: CGFloat = 0.30

    /// The top of an icon, where something could stand.
    func top(of index: Int) -> CGPoint {
        let slot = slot(index), half = style == .slices ? 0.745 : 0.5
        return CGPoint(x: slot.center.x, y: slot.center.y - (half - 0.015) * tile)
    }

    /// How far that top moves while something is pointed at.
    func ride(at index: Int, hovered: Int?) -> CGPoint {
        let swell = swell(at: index, hovered: hovered), height = style == .slices ? 1.49 : iconScale
        return CGPoint(x: swell.push * tile, y: -(Self.growth * height + lift) * swell.amount * tile)
    }

    /// The line icons relate to: a crest they stand on, hills they stand behind, a stem they grow from.
    func ground(at x: CGFloat) -> CGFloat {
        let h = size.height, edge = ease(min(x, size.width - x) / (1.7 * tile))
        switch style {
        case .crest: return h - tile * (0.02 + edge * (0.50 + 0.23 * sin(x / (1.5 * tile))))
        case .vine: return h - tile * (0.92 + 0.12 * sin(x / (0.9 * tile)))
        case .ridge:
            // Lowest in front of each icon, highest between two.
            let x = split < count && x > slot0 + CGFloat(split) * pitch ? x - Self.gap * tile : x
            let steps = x / pitch - Self.ends(style) / 2 / Self.pitch(style) - 0.5
            return h - tile * edge * (0.60 + 0.42 * abs(steps - steps.rounded()))
        case .pebbles: return h - 0.62 * tile
        case .sill, .slices: return h - 0.52 * tile
        }
    }

    private func ease(_ t: CGFloat) -> CGFloat {
        let t = min(max(t, 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// The icon under a point, if any.
    func index(at point: CGPoint) -> Int? {
        let isPastGap = split < count && point.x >= slot0 + CGFloat(split) * pitch + Self.gap * tile
        let nearest = Int(((point.x - slot0 - (isPastGap ? Self.gap * tile : 0)) / pitch).rounded(.down))
        guard (0..<count).contains(nearest), isPastGap || nearest < split else { return nil }
        let center = slot(nearest).center
        return abs(point.x - center.x) <= pitch / 2 && point.y >= center.y - 0.75 * tile ? nearest : nil
    }
}
