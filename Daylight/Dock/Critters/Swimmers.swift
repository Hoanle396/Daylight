import CoreGraphics
import simd

/// A fish going about its day in the strip of sea along the Dock.
final class Swimmer: Resident {
    private let kind: Fauna.Fish
    private let size: CGFloat
    private var place: CGPoint, speed = CGPoint.zero, goal: CGPoint
    private var hurry: CGFloat = 1, patience = 0.0, sweep: Float
    private var turn: Spring

    init(_ kind: Fauna.Fish, size: CGFloat, start: CGFloat, geometry: DockGeometry, feel: @escaping (Tap) -> Void) {
        (self.kind, self.size) = (kind, size)
        place = CGPoint(x: geometry.size.width * start, y: geometry.size.height - 0.27 * geometry.tile)
        goal = place
        sweep = Float(start) * 20
        turn = Spring(CGPoint(x: start < 0.5 ? 1 : -1, y: 0), pace: 0.9, damping: 1)
        super.init(geometry: geometry, feel: feel)
    }

    override func live(at time: Double, since elapsed: Double) -> Portrait? {
        let tile = geometry.tile, step = CGFloat(min(elapsed, 0.1))
        patience -= elapsed
        if patience < 0 || abs(goal.x - place.x) < 0.3 * tile {
            // Mostly it ambles. Now and then something catches its eye.
            hurry = Int.random(in: 0..<5) == 0 ? .random(in: 2.4...3.4) : .random(in: 0.7...1.2)
            let far = tile * .random(in: 2...9) * (Bool.random() ? 1 : -1), edge = 1.5 * tile
            var x = place.x + far
            if x < edge || x > geometry.size.width - edge { x = place.x - far }
            goal = CGPoint(x: min(max(x, edge), geometry.size.width - edge), y: geometry.size.height - tile * .random(in: 0.17...0.36))
            patience = .random(in: 5...12)
        }
        let way = goal - place, length = max(hypot(way.x, way.y), 1), wanted = way * (0.42 * tile * hurry / length)
        speed = speed + (wanted - speed) * min(1, step * 1.5)
        place = place + speed * step
        sweep += Float(step) * (4.5 + 9 * Float(abs(speed.x) / tile))
        let facing = turn.pull(toward: CGPoint(x: goal.x < place.x ? -1 : 1, y: min(max(speed.y / (0.5 * tile), -0.5), 0.5)), for: elapsed)
        return portrait(facing: facing.x, tilt: facing.y * 0.5, bend: Float((goal.x < place.x ? -1 : 1) - facing.x) * -0.35)
    }

    override func still() -> Portrait? { portrait(facing: turn.value.x, tilt: 0, bend: 0) }

    private func portrait(facing: CGFloat, tilt: CGFloat, bend: Float) -> Portrait {
        Portrait(Fauna.fish(kind, sweep: sweep, bend: bend), from: Self.view(facing: min(max(facing, -1), 1), tilt: tilt * (facing < 0 ? -1 : 1), above: 0.14, turnedOut: 0.30), root: place,
                 unit: geometry.tile * size, middle: CGPoint(x: 0, y: 0), half: CGSize(width: 0.33, height: 0.17))
    }
}

/// A dolphin that leaves the water, clears the icons, and goes back in. Its body is laid
/// along the path it is on, so it bends the way it is going.
final class Dolphin: Resident {
    /// Where the surface is, in icon sizes above the bottom of the screen.
    static let waterline: CGFloat = 0.64
    private struct Leap {
        var begin: Double, seconds: Double
        /// Evenly spaced, from under water to under water.
        var points: [CGPoint]
        var heading: CGFloat
        /// Its length as a part of the whole path.
        var body: CGFloat
        var splashes: [(progress: CGFloat, point: CGPoint)]
    }

    private let size: CGFloat, delay: Double
    private let splash: (CGPoint, CGFloat) -> Void
    private let pod: Pod
    private var leap: Leap?

    /// Dolphins that jump together share where they are going.
    final class Pod { fileprivate var next = 0.0; fileprivate var start: CGFloat = 0, length: CGFloat = 0, heading: CGFloat = 1; fileprivate var count = 0 }

    init(size: CGFloat, delay: Double, pod: Pod, geometry: DockGeometry, splash: @escaping (CGPoint, CGFloat) -> Void, feel: @escaping (Tap) -> Void) {
        (self.size, self.delay, self.pod, self.splash) = (size, delay, pod, splash)
        super.init(geometry: geometry, feel: feel)
    }

    override func live(at time: Double, since elapsed: Double) -> Portrait? {
        if leap == nil {
            if delay == 0 { lead(at: time) }
            guard pod.count > 0, time < pod.next + delay + 0.5 else { return nil }
            leap = plan(begin: pod.next + delay)
        }
        guard let now = leap, time >= now.begin else { return nil }
        let progress = CGFloat((time - now.begin) / now.seconds)
        for mark in now.splashes where mark.progress <= progress { splash(mark.point, size); rock(near: mark.point) }
        leap!.splashes.removeAll { $0.progress <= progress }
        guard progress < 1 else { leap = nil; return nil }
        return portrait(now, progress)
    }

    private func lead(at time: Double) {
        guard time > pod.next + 3 else { return }
        let tile = geometry.tile, width = geometry.size.width
        pod.next = time + (pod.count == 0 ? .random(in: 0.8...1.8) : .random(in: 2...8))
        pod.count += 1
        pod.heading = Bool.random() ? 1 : -1
        pod.length = min(tile * .random(in: 3.8...5.6), width - 3 * tile)
        let left = CGFloat.random(in: (1.4 * tile)...max(1.5 * tile, width - 1.4 * tile - pod.length))
        pod.start = pod.heading > 0 ? left : left + pod.length
    }

    private func plan(begin: Double) -> Leap {
        let tile = geometry.tile, water = geometry.size.height - Self.waterline * tile, isYoung = delay > 0, heading = pod.heading
        let start = pod.start - heading * (isYoung ? 0.5 * tile : 0), length = pod.length * (isYoung ? 0.86 : 1), height = tile * (isYoung ? 1.55 : 1.80), depth = 0.40 * tile
        var raw: [CGPoint] = []
        for step in -26...126 { let p = CGFloat(step) / 100; raw.append(CGPoint(x: start + heading * length * p, y: water + depth - (height + depth) * sin(p * .pi))) }
        let points = Route.evenly(raw, steps: 500)
        var total: CGFloat = 0
        for (a, b) in zip(points, points.dropFirst()) { total += hypot(b.x - a.x, b.y - a.y) }
        let body = min(0.45, size * tile / total), above = points.indices.filter { points[$0].y < water }
        /// When the nose gets to a point on the path.
        func when(_ index: Int) -> CGFloat { min(1, max(0, (CGFloat(index) / 500 - body) / (1 - body))) }
        let marks = [above.first ?? 0, above.last ?? 500].map { (progress: when($0), point: CGPoint(x: points[$0].x, y: water)) }
        return Leap(begin: begin, seconds: 1.45 + 0.10 * Double(length / tile), points: points, heading: heading, body: body, splashes: marks)
    }

    private func rock(near point: CGPoint) {
        for icon in 0..<geometry.count {
            let away = (geometry.slot(icon).center.x - point.x) / geometry.tile
            if abs(away) < 0.7 { touch(Tap(icon: icon, kind: .press(1.0), time: 0)) } else if abs(away) < 1.9 { touch(Tap(icon: icon, kind: .push(away < 0 ? -0.45 : 0.45), time: 0)) }
        }
    }

    private func portrait(_ leap: Leap, _ progress: CGFloat) -> Portrait {
        let unit = geometry.tile * size, nose = mix(leap.body, 1, progress), center = Route.point(leap.points, at: nose - leap.body / 2)
        let spine = (0...12).map { step -> SIMD2<Float> in
            let point = Route.point(leap.points, at: nose - CGFloat(step) / 12 * leap.body)
            return SIMD2(Float((point.x - center.x) / unit), Float((center.y - point.y) / unit))
        }
        let view = Joint(turn: simd_quatf(angle: 0.10, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: leap.heading > 0 ? -0.20 : 0.20, axis: SIMD3(0, 1, 0)))
        var portrait = Portrait(Fauna.dolphin(spine: spine, up: Float(leap.heading), kick: 0.03 * Float(sin(progress * 17))), from: view, root: center, unit: unit, middle: .zero, half: CGSize(width: 0.62, height: 0.62))
        portrait.water = (center.y - (geometry.size.height - Self.waterline * geometry.tile)) / unit
        return portrait
    }
}
