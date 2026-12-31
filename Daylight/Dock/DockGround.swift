import SwiftUI

/// What the icons stand on, float in or grow from.
struct DockGround: View {
    enum Layer { case back, front }
    let geometry: DockGeometry
    let layer: Layer
    @Environment(\.displayScale) private var displayScale
    /// Shown until a new size is ready, so nothing blinks while the Dock grows or shrinks.
    @State private var last: CGImage?

    var body: some View {
        let image = Scenery.shared.picture(Scenery.request(geometry, layer, scale: displayScale))
        ZStack {
            if let shown = image ?? last { Image(decorative: shown, scale: 1).resizable().interpolation(.high) }
            if geometry.style == .sill, layer == .back { shadowsOnTheSill }
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: geometry) {
            await Scenery.shared.prepare(geometry, scale: displayScale)
            if !Task.isCancelled { last = Scenery.shared.picture(Scenery.request(geometry, layer, scale: displayScale)) }
        }
    }

    /// What the icons themselves cast on the wood.
    private var shadowsOnTheSill: some View {
        Canvas { context, _ in
            let tile = geometry.tile, height = geometry.size.height
            context.addFilter(.blur(radius: 0.035 * tile))
            for index in 0..<geometry.count {
                let x = geometry.slot(index).center.x - tile / 2
                context.fill(Path { path in
                    path.addLines([CGPoint(x: x + 0.05 * tile, y: height - 0.535 * tile), CGPoint(x: x + 0.96 * tile, y: height - 0.535 * tile), CGPoint(x: x + 1.26 * tile, y: height - 0.425 * tile), CGPoint(x: x + 0.34 * tile, y: height - 0.425 * tile)])
                }, with: .color(Color(0x5A3416, 0.42)))
            }
        }
    }

    /// The dune behind the icons, where the caravan walks.
    static func farDune(at x: CGFloat, _ geometry: DockGeometry) -> CGFloat {
        let tile = geometry.tile, edge = min(1, max(0, min(x, geometry.size.width - x) / (4.2 * tile)))
        return geometry.size.height - tile * edge * (2 - edge) * (1.52 + 0.12 * sin(x / (3.2 * tile)))
    }
}
