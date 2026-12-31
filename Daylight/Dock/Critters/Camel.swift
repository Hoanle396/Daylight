import CoreGraphics
import simd

/// One camel of a caravan on the far dune. It turns round at either end and comes back.
final class Camel: Resident {
    private let index: Int
    private var gone: CGFloat
    private var lean: Spring

    init(_ index: Int, geometry: DockGeometry, feel: @escaping (Tap) -> Void) {
        self.index = index
        gone = geometry.size.width * 0.24
        lean = Spring(CGPoint(x: 1, y: 0), pace: 0.45, damping: 1)
        super.init(geometry: geometry, feel: feel)
    }

    private var isYoung: Bool { index == 2 }
    private var unit: CGFloat { geometry.tile * (isYoung ? 0.84 : 1.16) }

    override func live(at time: Double, since elapsed: Double) -> Portrait? {
        gone += CGFloat(min(elapsed, 0.1)) * 0.20 * geometry.tile
        return portrait(elapsed: elapsed)
    }

    override func still() -> Portrait? { portrait(elapsed: 0) }

    private func portrait(elapsed: Double) -> Portrait {
        // There and back again, each keeping its place in the line.
        let tile = geometry.tile, edge = 3.4 * tile, length = max(geometry.size.width - 2 * edge, tile), behind = CGFloat(index) * 1.15 * tile
        let lap = (gone - behind + 4 * length).truncatingRemainder(dividingBy: 2 * length), x = edge + (lap < length ? lap : 2 * length - lap)
        let ground = DockGround.farDune(at: x, geometry), slope = (DockGround.farDune(at: x + 3, geometry) - DockGround.farDune(at: x - 3, geometry)) / 6
        let pose = lean.pull(toward: CGPoint(x: lap < length ? 1 : -1, y: atan(slope)), for: elapsed)
        // Its feet cover as much ground as it does.
        let stride = Float((gone - behind) / (0.42 * unit)) * 2 * .pi + Float(index) * 1.7
        var portrait = Portrait(Fauna.camel(stride: stride, rug: [0xC23B2E, 0x2F7F8C, 0xE0A92E][index % 3], isYoung: isYoung), from: Self.view(facing: pose.x, tilt: pose.y, above: 0.10, turnedOut: 0.38),
                                root: CGPoint(x: x, y: ground + 0.03 * tile), unit: unit, middle: CGPoint(x: 0, y: -0.40), half: CGSize(width: 0.60, height: 0.48))
        portrait.shadow = 0.8
        portrait.shadowWidth = 0.34
        return portrait
    }
}
