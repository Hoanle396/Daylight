import CoreGraphics
import simd

/// Something alive on the Dock.
class Resident {
    let geometry: DockGeometry
    var hovered: Int? { didSet { if hovered != oldValue { hoverChanged() } } }
    private let feel: (Tap) -> Void
    private var ride = Spring(.zero, pace: 2.9, damping: 0.72)

    init(geometry: DockGeometry, feel: @escaping (Tap) -> Void) { (self.geometry, self.feel) = (geometry, feel) }

    /// Moves on to `time`, and returns how it looks then. Nil when it is out of sight.
    func live(at time: Double, since elapsed: Double) -> Portrait? { nil }
    /// How it looks when nothing moves.
    func still() -> Portrait? { nil }
    /// Frames a second this moment needs to look smooth.
    var rate: Float { 60 }
    func hoverChanged() {}

    func touch(_ tap: Tap) { feel(tap) }

    /// How far the icon it is on has risen toward the pointer. It moves as the icons do, on a spring.
    func lift(on icon: Int?, elapsed: Double) -> CGPoint { ride.pull(toward: icon.map { geometry.ride(at: $0, hovered: hovered) } ?? .zero, for: elapsed) }

    /// Turned toward one side or the other, seen from a little above. `facing` is 1 for right, -1 for left.
    static func view(facing: CGFloat, tilt: CGFloat = 0, above: Float = 0.16, turnedOut: Float = 0.34) -> Joint {
        let yaw = -Float.pi / 2 * (1 - Float(facing)) - turnedOut * Float(facing)
        return Joint(turn: simd_quatf(angle: above, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: -Float(tilt), axis: SIMD3(0, 0, 1)) * simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0)))
    }
}
