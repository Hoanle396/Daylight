import CoreGraphics

/// A balloon with all morning to cross the valley, turning slowly as it goes.
final class Balloon: Resident {
    private var drift = 0.35

    override var rate: Float { 30 }

    override func live(at time: Double, since elapsed: Double) -> Portrait? {
        drift += min(elapsed, 0.1) / 150
        return still()
    }

    override func still() -> Portrait? {
        let tile = geometry.tile, turn = drift * 2 * .pi, edge = 2.4 * tile
        let place = CGPoint(x: edge + (geometry.size.width - 2 * edge) * (0.5 - 0.5 * cos(turn)), y: tile * (1.42 + 0.07 * sin(turn * 14)))
        return Portrait(Fauna.balloon(turn: Float(turn * 9)), from: Self.view(facing: 0, tilt: 0.035 * sin(turn * 11), above: 0.05), root: place, unit: tile * 1.18, middle: CGPoint(x: 0, y: -0.52), half: CGSize(width: 0.36, height: 0.54))
    }
}
