import SwiftUI

extension Color {
    init(_ hex: UInt32, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// One app, dressed for a Dock style. The Dock and the desktop both use it.
struct AppGlyph: View {
    let item: DockContents.Item
    let style: DockStyle
    let index: Int
    let side: CGFloat
    let isLit: Bool
    var finish = IconFinish.solid

    var body: some View {
        let shape = outline(side), tile = Color(style.tile(at: index)), showsColor = isLit || finish == .original, isGlass = finish == .glass && !isLit
        artwork(showsColor: showsColor)
            .frame(width: side, height: side)
            .background {
                if isGlass {
                    // Real glass, so whatever is behind bends through it, with the color in the glass.
                    Color.clear.glassEffect(.clear, in: shape)
                    LinearGradient(colors: [tile.opacity(0.42), tile.opacity(0.66)], startPoint: .top, endPoint: .bottom)
                } else {
                    tile
                    // Light falls from above, as on everything else in the scene.
                    LinearGradient(stops: [.init(color: .white.opacity(0.26), location: 0), .init(color: .white.opacity(0.03), location: 0.5), .init(color: .black.opacity(0.12), location: 1)], startPoint: .top, endPoint: .bottom)
                }
            }
            .clipShape(shape)
            .overlay {
                shape.stroke(LinearGradient(colors: [.white.opacity(isGlass ? 0.95 : 0.70), .white.opacity(0.10), .white.opacity(isGlass ? 0.50 : 0.20)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: max(0.5, side * 0.022))
                    .padding(side * 0.011)
            }
            .background { ornament(isGlass ? tile.opacity(0.55) : tile) }
    }

    @ViewBuilder private func artwork(showsColor: Bool) -> some View {
        ZStack {
            if let icon = IconStore.shared.icon(for: item) {
                Image(decorative: icon.drawing, scale: 1).resizable().interpolation(.high)
                    .shadow(color: .black.opacity(0.20), radius: side * 0.018, y: side * 0.016)
                    .opacity(showsColor ? 0 : 1)
                Image(decorative: icon.original, scale: 1).resizable().interpolation(.high)
                    .opacity(showsColor ? 1 : 0)
            } else if item.kind != .app {
                Image(systemName: item.kind == .trash ? "trash.fill" : "folder.fill")
                    .font(.system(size: side * 0.44, weight: .medium))
                    .foregroundStyle(Color(.cream))
                    .shadow(color: .black.opacity(0.20), radius: side * 0.018, y: side * 0.016)
            }
        }
    }

    private func outline(_ side: CGFloat) -> AnyShape {
        switch style {
        case .sill: AnyShape(.rect(cornerRadius: side * 0.27))
        case .pebbles: AnyShape(Pebble(turn: Double(index) * 1.9))
        case .ridge, .slices: AnyShape(.circle)
        case .vine:
            index.isMultiple(of: 2)
                ? AnyShape(.rect(topLeadingRadius: side * 0.12, bottomLeadingRadius: side * 0.48, bottomTrailingRadius: side * 0.12, topTrailingRadius: side * 0.48))
                : AnyShape(.rect(topLeadingRadius: side * 0.48, bottomLeadingRadius: side * 0.12, bottomTrailingRadius: side * 0.48, topTrailingRadius: side * 0.12))
        case .crest: AnyShape(.rect(topLeadingRadius: side * 0.5, bottomLeadingRadius: side * 0.16, bottomTrailingRadius: side * 0.16, topTrailingRadius: side * 0.5))
        }
    }

    @ViewBuilder private func ornament(_ tile: Color) -> some View {
        switch style {
        case .sill:
            // The sun is high on the left, so shadows run down and to the right.
            outline(side).fill(Color(0x5A3416, 0.34)).blur(radius: side * 0.07).offset(x: side * 0.13, y: side * 0.06)
        case .pebbles:
            // Colored light through glass, not a grey shadow.
            outline(side).fill(tile.opacity(0.65)).blur(radius: side * 0.10).offset(y: side * 0.10)
        case .ridge:
            ZStack {
                Circle().fill(RadialGradient(colors: [Color(0xFFDCA8, 0.95), Color(0xFFDCA8, 0)], center: .center, startRadius: side * 0.4, endRadius: side))
                    .frame(width: side * 2, height: side * 2)
                    .opacity(isLit ? 1 : 0)
                Circle().fill(Color(0x22386F, 0.30)).frame(width: side, height: side).blur(radius: side * 0.07).offset(y: side * 0.05)
            }
        case .slices:
            if let slice = Scenery.shared.slices[index % 4] {
                Image(decorative: slice, scale: 1).resizable().interpolation(.high)
                    .frame(width: side * 1.62, height: side * 1.62)
                    .rotationEffect(.degrees(isLit ? 72 : 0))
                    .shadow(color: Color(0x7A3B00, 0.32), radius: side * 0.09, y: side * 0.06)
            }
        case .vine:
            outline(side).fill(Color(0x163B10, 0.34)).blur(radius: side * 0.07).offset(y: side * 0.08)
        case .crest:
            outline(side).fill(Color(0x5C2340, 0.38)).blur(radius: side * 0.07).offset(x: side * 0.12, y: side * 0.03)
        }
    }
}

/// A stone worn smooth: nearly round, never quite.
private struct Pebble: Shape {
    let turn: Double

    func path(in rect: CGRect) -> Path {
        Path { path in
            for step in 0..<72 {
                let angle = Double(step) / 72 * 2 * .pi
                let radius = rect.width / 2 * (0.945 + 0.035 * sin(2 * angle + turn) + 0.02 * sin(3 * angle + turn * 1.7))
                let point = CGPoint(x: rect.midX + cos(angle) * radius, y: rect.midY + sin(angle) * radius)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
        }
    }
}
