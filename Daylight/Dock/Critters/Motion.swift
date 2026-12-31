import CoreGraphics

// Small tools for moving things.

func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
func * (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }

func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { a + (b - a) * t }

/// Slow at both ends.
func eased(_ t: CGFloat) -> CGFloat {
    let t = min(max(t, 0), 1)
    return t * t * t * (t * (6 * t - 15) + 10)
}

/// How far `time` is through a span, eased.
func eased(_ time: CGFloat, from start: CGFloat, for length: CGFloat) -> CGFloat { eased((time - start) / max(length, 0.001)) }

/// Up and back down again, over a span.
func pulse(_ time: CGFloat, from start: CGFloat, for length: CGFloat) -> CGFloat {
    let t = (time - start) / length
    return t <= 0 || t >= 1 ? 0 : sin(t * .pi) * sin(t * .pi)
}

enum Route {
    /// A curve that passes through every point, walked at an even pace.
    static func through(_ points: [CGPoint], steps: Int) -> [CGPoint] {
        func at(_ index: Int) -> CGPoint { points[min(max(index, 0), points.count - 1)] }
        var fine: [CGPoint] = []
        for index in 0..<(points.count - 1) {
            let (a, b, c, d) = (at(index - 1), at(index), at(index + 1), at(index + 2))
            for step in 0..<24 {
                let t = CGFloat(step) / 24, t2 = t * t, t3 = t2 * t
                let bend = (c - a) * t, curve = (a * 2 - b * 5 + c * 4 - d) * t2, twist = (b * 3 - a - c * 3 + d) * t3
                fine.append((b * 2 + bend + curve + twist) * 0.5)
            }
        }
        fine.append(points[points.count - 1])
        return evenly(fine, steps: steps)
    }

    static func evenly(_ points: [CGPoint], steps: Int) -> [CGPoint] {
        var lengths: [CGFloat] = [0]
        for (a, b) in zip(points, points.dropFirst()) { lengths.append(lengths.last! + hypot(b.x - a.x, b.y - a.y)) }
        var segment = 0
        return (0...steps).map { step in
            let wanted = lengths.last! * CGFloat(step) / CGFloat(steps)
            while segment < points.count - 2, lengths[segment + 1] < wanted { segment += 1 }
            let span = lengths[segment + 1] - lengths[segment]
            return mix(points[segment], points[segment + 1], span > 0 ? min(1, (wanted - lengths[segment]) / span) : 0)
        }
    }

    /// The point part way along, from 0 to 1.
    static func point(_ points: [CGPoint], at progress: CGFloat) -> CGPoint {
        let place = min(max(progress, 0), 1) * CGFloat(points.count - 1), index = min(points.count - 2, Int(place))
        return mix(points[index], points[index + 1], place - CGFloat(index))
    }
}

/// Chance that comes out the same every time, for things that should stay as they were drawn.
struct SplitMix {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 }
    mutating func next(_ low: CGFloat, _ high: CGFloat) -> CGFloat {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return low + (high - low) * CGFloat((z ^ (z >> 31)) >> 11) / CGFloat(1 << 53)
    }
}
