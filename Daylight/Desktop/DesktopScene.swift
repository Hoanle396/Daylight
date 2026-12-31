import SwiftUI

/// The desktop behind everything: the scene, with the time set into it.
struct DesktopScene: View {
    let look: Look
    /// In screen points. The scene is laid out at this size and scaled.
    let size: CGSize
    /// How finely to draw it.
    let pixels: CGSize
    let scale: CGFloat
    var showsClock = true

    var body: some View {
        ZStack {
            WallpaperPicture(wallpaper: look.wallpaper, size: size, pixels: pixels).scaleEffect(scale)
            if look.showsClock, showsClock {
                TimelineView(.everyMinute) { Clock(wallpaper: look.wallpaper, date: $0.date, size: CGSize(width: size.width * scale, height: size.height * scale)) }
                if case .art(let art) = look.wallpaper, art.hasForeground {
                    WallpaperPicture(wallpaper: look.wallpaper, size: size, pixels: pixels, foregroundOnly: true).scaleEffect(scale)
                }
            }
        }
        .frame(width: size.width * scale, height: size.height * scale)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The time, made of whatever the scene is made of.
private struct Clock: View {
    let wallpaper: Wallpaper
    let date: Date
    let size: CGSize

    private var h: CGFloat { size.height }
    private func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint { WallpaperArt.place(x, y, on: size) }
    private var time: String { date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute(.twoDigits)) }
    private var day: String { date.formatted(.dateTime.weekday(.wide).day().month(.wide)) }

    var body: some View {
        ZStack {
            switch wallpaper {
            case .art(.windowlight):
                // One more patch of sun on the wall.
                VStack(spacing: -h * 0.012) {
                    Text(time).font(.system(size: h * 0.19, weight: .semibold, design: .serif)).monospacedDigit()
                    Text(day).font(.system(size: h * 0.027, weight: .medium, design: .serif)).italic()
                }
                .foregroundStyle(Color(0xFFF8E6))
                .shadow(color: Color(0xFFE7B4, 0.9), radius: h * 0.014)
                .blur(radius: h * 0.0010)
                .fixedSize()
                .position(place(0.47, 0.19))
            case .art(.shallows):
                VStack(spacing: -h * 0.008) {
                    Text(time).font(.custom("Bradley Hand", size: h * 0.20).bold())
                    Text(day).font(.custom("Bradley Hand", size: h * 0.042).bold())
                }
                // Dug into the sand: dark inside, a bright lip below, and lying flat on the beach.
                .foregroundStyle(Color(0xCDB18A).shadow(.inner(color: Color(0x7A5A34, 0.75), radius: h * 0.003, y: h * 0.004)))
                .shadow(color: .white.opacity(0.9), radius: 0, x: 0, y: h * 0.0024)
                .fixedSize()
                .rotation3DEffect(.degrees(52), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
                .rotationEffect(.degrees(-3))
                .position(place(0.27, 0.755))
            case .art(.ridgeline):
                VStack(spacing: -h * 0.028) {
                    Text(day).font(.system(size: h * 0.026, weight: .semibold)).fontWidth(.expanded).foregroundStyle(.white.opacity(0.95))
                    Text(time).font(.system(size: h * 0.185, weight: .bold)).fontWidth(.expanded).monospacedDigit()
                        .foregroundStyle(LinearGradient(colors: [.white, Color(0xFFEDE4, 0.86)], startPoint: .top, endPoint: .bottom))
                }
                .shadow(color: Color(0x5A6FB0, 0.35), radius: h * 0.016)
                .fixedSize()
                .position(place(0.46, 0.192))
            case .art(.citrus):
                // The sticker on the fruit.
                VStack(spacing: -h * 0.002) {
                    Text("Daylight").font(.system(size: h * 0.013, weight: .heavy, design: .rounded)).foregroundStyle(Color(0x2F7F35))
                    Text(time).font(.system(size: h * 0.054, weight: .black, design: .rounded)).monospacedDigit().foregroundStyle(Color(0xE2540A))
                    Text(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))).font(.system(size: h * 0.0135, weight: .bold, design: .rounded)).foregroundStyle(Color(0x2F7F35))
                }
                .fixedSize()
                .frame(width: h * 0.205, height: h * 0.138)
                .background {
                    Ellipse().fill(RadialGradient(colors: [Color(0xFFFEF8), Color(0xF1E7D2)], center: UnitPoint(x: 0.4, y: 0.3), startRadius: 0, endRadius: h * 0.13))
                        .overlay { Ellipse().inset(by: h * 0.006).stroke(Color(0x4FA446), lineWidth: h * 0.0035) }
                        .shadow(color: Color(0x7A3000, 0.55), radius: h * 0.004, y: h * 0.002)
                }
                .rotation3DEffect(.degrees(14), axis: (x: 0.6, y: -1, z: 0))
                .rotationEffect(.degrees(-9))
                .position(place(0.362, 0.49))
            case .art(.canopy):
                VStack(spacing: -h * 0.018) {
                    Text(time).font(.system(size: h * 0.25, weight: .light, design: .rounded)).monospacedDigit()
                    Text(day).font(.system(size: h * 0.030, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.white)
                .shadow(color: Color(0x24521A, 0.75), radius: h * 0.020)
                .fixedSize()
                .position(place(0.35, 0.36))
            case .art(.dune):
                VStack(spacing: -h * 0.040) {
                    Text(day).font(.system(size: h * 0.028, weight: .medium, design: .serif)).italic().foregroundStyle(Color(0x8E3F5C))
                    Text(time).font(.system(size: h * 0.29, weight: .regular, design: .serif))
                        .foregroundStyle(LinearGradient(colors: [Color(0xE0667A), Color(0xF7A878)], startPoint: .top, endPoint: .bottom))
                }
                .fixedSize()
                .position(place(0.50, 0.265))
            case .file:
                VStack(spacing: 0) {
                    Text(time).font(.system(size: h * 0.16, weight: .semibold, design: .rounded)).monospacedDigit()
                    Text(day).font(.system(size: h * 0.026, weight: .medium, design: .rounded))
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: h * 0.012)
                .fixedSize()
                .position(x: size.width / 2, y: h * 0.24)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

/// The apps kept on the desktop, each in a place the scene already has for it.
struct DesktopApps: View {
    static let limit = 6

    /// Large enough to read as part of the scene on any display.
    static func side(on size: CGSize) -> CGFloat { min(max(size.height * 0.074, 64), 112) }

    let look: Look
    let items: [DockContents.Item]
    let size: CGSize
    let scale: CGFloat
    let hovered: Int?
    var actions: DockActions?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let spots = Self.spots(for: look.wallpaper, size: size), side = Self.side(on: size) * scale
        ZStack(alignment: .topLeading) {
            ForEach(Array(zip(items, spots).enumerated()), id: \.element.0.id) { index, pair in
                let glyph = AppGlyph(item: pair.0, style: look.dock, index: index, side: side, isLit: hovered == index, finish: look.finish)
                    .scaleEffect(hovered == index ? 1.12 : 1)
                    .overlay(alignment: .bottom) {
                        if hovered == index {
                            Text(pair.0.name)
                                .font(.system(size: 13 * scale, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(look.dock.text))
                                .padding(.horizontal, 10 * scale).padding(.vertical, 4 * scale)
                                .background(Color(.cream), in: .capsule)
                                .fixedSize()
                                .offset(y: side * 0.62)
                        }
                    }
                Group {
                    if let actions {
                        Button { actions.open(pair.0) } label: { glyph.contentShape(.rect) }
                            .buttonStyle(.plain)
                            .contextMenu { DockMenu(item: pair.0, actions: actions) }
                            .accessibilityLabel(pair.0.name)
                    } else { glyph }
                }
                .position(x: pair.1.x * scale, y: pair.1.y * scale)
            }
        }
        .frame(width: size.width * scale, height: size.height * scale, alignment: .topLeading)
        .animation(reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.42), value: hovered)
    }

    static func index(at point: CGPoint, count: Int, wallpaper: Wallpaper, size: CGSize) -> Int? {
        spots(for: wallpaper, size: size).prefix(count).firstIndex { hypot($0.x - point.x, $0.y - point.y) < side(on: size) * 0.62 }
    }

    /// In screen points, from the top left.
    static func spots(for wallpaper: Wallpaper, size: CGSize) -> [CGPoint] {
        func places(_ units: [(CGFloat, CGFloat)]) -> [CGPoint] { units.map { WallpaperArt.place($0.0, $0.1, on: size) } }
        let w = size.width, h = size.height
        switch wallpaper {
        // On the wall, either side of the time.
        case .art(.windowlight): return places([(0.08, 0.16), (0.17, 0.16), (0.26, 0.16), (0.70, 0.16), (0.79, 0.16), (0.88, 0.16)])
        // Afloat, and among the clouds.
        case .art(.shallows): return places([(0.72, 0.66), (0.81, 0.76), (0.90, 0.65), (0.63, 0.15), (0.75, 0.25), (0.87, 0.14)])
        // On the lake.
        case .art(.ridgeline): return places([(0.26, 0.82), (0.36, 0.72), (0.46, 0.82), (0.56, 0.72), (0.66, 0.82), (0.76, 0.72)])
        // One to an orange. The biggest has the time on it.
        case .art(.citrus): return places([(0.214, 0.440), (0.555, 0.455), (0.729, 0.530), (0.117, 0.637), (0.279, 0.727), (0.619, 0.722)])
        case .art(.canopy): return places([(0.61, 0.20), (0.73, 0.34), (0.85, 0.20), (0.61, 0.50), (0.75, 0.62), (0.88, 0.48)])
        case .art(.dune): return places([(0.10, 0.72), (0.21, 0.82), (0.32, 0.70), (0.44, 0.82), (0.57, 0.72), (0.70, 0.82)])
        case .file: return (0..<limit).map { CGPoint(x: w / 2 + (CGFloat($0) - 2.5) * side(on: size) * 1.8, y: h * 0.48) }
        }
    }
}
