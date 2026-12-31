import QuartzCore
import simd

/// Which icons already have someone on them.
final class Roost { var taken: Set<Int> = [] }

/// Something with wings. It goes from icon to icon, stays a while, and leaves in a hurry
/// when the pointer comes for the icon it is on.
final class Flyer: Resident {
    enum Kind { case bee, butterfly, bird(Fauna.Bird) }

    private struct Pose { var point: CGPoint; var tilt: CGFloat = 0; var facing: CGFloat = 1 }
    /// Either a flight or a rest.
    private struct Spell {
        var isFlight: Bool
        var begin: Double, seconds: Double
        /// Evenly spaced in time.
        var poses: [Pose]
        var taps: [Tap] = []

        func pose(at time: Double) -> Pose {
            let place = min(max((time - begin) / seconds, 0), 1) * Double(poses.count - 1), index = min(poses.count - 2, Int(place)), t = CGFloat(place) - CGFloat(index)
            let a = poses[index], b = poses[index + 1]
            return Pose(point: mix(a.point, b.point, t), tilt: mix(a.tilt, b.tilt, t), facing: mix(a.facing, b.facing, t))
        }
    }

    private let kind: Kind, roost: Roost
    private var at: Int
    private var spell: Spell?
    private var pose: Pose
    private var body: Spring, wingBeat = 0.0, folded: CGFloat = 1

    init(_ kind: Kind, geometry: DockGeometry, roost: Roost, start: Int, feel: @escaping (Tap) -> Void) {
        (self.kind, self.roost, at) = (kind, roost, start)
        pose = Pose(point: geometry.top(of: start), facing: start.isMultiple(of: 2) ? 1 : -1)
        body = Spring(CGPoint(x: pose.facing, y: 0), pace: 3.2, damping: 0.9)
        roost.taken.insert(start)
        super.init(geometry: geometry, feel: feel)
    }

    override func live(at time: Double, since elapsed: Double) -> Portrait? {
        if spell == nil || time - spell!.begin >= spell!.seconds {
            let due = spell.map { $0.begin + $0.seconds } ?? time, begin = time - due < 0.25 ? due : time
            spell = spell?.isFlight ?? true ? rest(from: begin) : fly(from: begin)
        }
        let now = spell!
        for tap in now.taps where tap.time <= time - now.begin { touch(tap) }
        spell!.taps.removeAll { $0.time <= time - now.begin }
        pose = now.pose(at: time)
        // Wings open as it leaves and fold once it is down. Turning and leaning take a moment.
        let into = time - now.begin, left = now.seconds - into
        folded += ((now.isFlight && left > 0.05 ? 0 : 1) - folded) * CGFloat(1 - exp(-elapsed * (now.isFlight ? 22 : 11)))
        let soft = body.pull(toward: CGPoint(x: pose.facing, y: pose.tilt), for: elapsed)
        wingBeat += elapsed * beats(gliding: now.isFlight && into > 0.5 && left > 0.6 && sin(time * 2.1) > 0.45)
        return portrait(Pose(point: pose.point, tilt: soft.y, facing: min(max(soft.x, -1.05), 1.05)), time: time, lifted: lift(on: now.isFlight ? nil : at, elapsed: elapsed), landing: now.isFlight ? eased((0.45 - left) / 0.4) : 1)
    }

    override func still() -> Portrait? {
        spell = nil
        folded = 1
        return portrait(Pose(point: geometry.top(of: at), facing: pose.facing < 0 ? -1 : 1), time: 0.9, lifted: .zero, landing: 1)
    }

    override func hoverChanged() {
        // Off at once, from wherever it had got to.
        if let spell, !spell.isFlight, hovered == at { self.spell = fly(from: CACurrentMediaTime()) }
    }

    /// Wing beats a second. A bird holds still now and then, and glides.
    private func beats(gliding: Bool) -> Double {
        switch kind {
        case .bee: 23
        case .butterfly: 4.6
        case .bird: gliding ? 0.6 : 7.5
        }
    }

    private func portrait(_ pose: Pose, time: Double, lifted: CGPoint, landing: CGFloat) -> Portrait {
        let tile = geometry.tile, beat = Float(sin(wingBeat * 2 * .pi)), rest = Float(eased(folded))
        var portrait: Portrait
        switch kind {
        case .bee:
            let flap = simd_mix(beat, -0.85 + 0.06 * Float(sin(time * 31)), rest)
            portrait = Portrait(Fauna.bee(flap: flap, legs: Float(1 - landing)), from: Self.view(facing: pose.facing, tilt: pose.tilt, above: 0.24, turnedOut: 0.45), root: pose.point + lifted,
                                unit: tile * 1.12, middle: CGPoint(x: 0, y: -0.15), half: CGSize(width: 0.26, height: 0.24))
            portrait.shadowWidth = 0.12
        case .butterfly:
            // At rest they open and close slowly. In the air they never open quite flat.
            let open = simd_mix(0.52 + 0.46 * beat, 0.42 + 0.40 * Float(sin(time * 1.7)), rest)
            portrait = Portrait(Fauna.butterfly(open: open), from: Self.view(facing: pose.facing, tilt: pose.tilt, above: simd_mix(0.78, 0.50, rest), turnedOut: 0.60), root: pose.point + lifted,
                                unit: tile * 1.45, middle: CGPoint(x: 0, y: -0.08), half: CGSize(width: 0.30, height: 0.30))
            portrait.shadowWidth = 0.12
        case .bird(let bird):
            portrait = Portrait(Fauna.bird(bird, flap: beat, rest: rest, tuck: Float(1 - landing)), from: Self.view(facing: pose.facing, tilt: pose.tilt, turnedOut: 0.42), root: pose.point + lifted,
                                unit: tile * 1.25, middle: CGPoint(x: -0.03, y: -0.20), half: CGSize(width: 0.36, height: 0.30))
            portrait.shadowWidth = 0.14
        }
        portrait.shadow = landing
        return portrait
    }

    // MARK: Going somewhere

    private func fly(from begin: Double) -> Spell {
        let tile = geometry.tile, reach: Int = if case .butterfly = kind { 4 } else { 8 }
        let choices = (max(0, at - reach)...min(geometry.count - 1, at + reach)).filter { !roost.taken.contains($0) && $0 != hovered }, to = choices.randomElement() ?? at
        roost.taken.remove(at)
        roost.taken.insert(to)
        at = to
        let start = pose.point, end = geometry.top(of: to), heading: CGFloat = end.x < start.x ? -1 : 1, distance = abs(end.x - start.x) / tile, ceiling = 0.60 * tile
        func up(_ base: CGPoint, _ dx: CGFloat, _ rise: CGFloat) -> CGPoint { CGPoint(x: base.x + dx * tile, y: max(ceiling, base.y - rise * tile)) }
        var stops = [start]
        let pace: (Double, Double), lean: CGFloat, weight: CGFloat
        switch kind {
        case .bee:
            (pace, lean, weight) = ((1.7, 0.34), 0.30, 0.35)
            stops += [up(start, 0.25 * heading, 0.55), up(mix(start, end, 0.35), 0, .random(in: 0.7...1.1))]
            if Bool.random() {
                // A loop on the way, for no reason.
                let center = up(mix(start, end, 0.5), 0, 0.75), size = 0.30 * tile
                for step in 0..<4 { stops.append(center + CGPoint(x: heading * sin(CGFloat(step) * .pi / 2) * size, y: cos(CGFloat(step) * .pi / 2) * size)) }
            }
            stops += [up(mix(start, end, 0.75), 0, .random(in: 0.35...0.9)), up(end, -0.10 * heading, 0.36)]
        case .butterfly:
            (pace, lean, weight) = ((3.0, 0.62), 0.22, 0.20)
            for t in [0.18, 0.38, 0.58, 0.78] as [CGFloat] { stops.append(up(mix(start, end, t), .random(in: -0.35...0.35), .random(in: 0.45...1.15))) }
            stops.append(up(end, 0.10, 0.30))
        case .bird:
            (pace, lean, weight) = ((1.15, 0.19), 0.60, 0.60)
            stops += [up(start, 0.40 * heading, 0.50), up(mix(start, end, 0.5), 0, .random(in: 0.80...1.10)), up(end, -0.50 * heading, 0.40)]
        }
        stops.append(end)
        let seconds = pace.0 + pace.1 * Double(distance), count = Int(seconds * 60), route = Route.through(stops, steps: 500)
        var poses: [Pose] = [], facing: CGFloat = pose.facing < 0 ? -1 : 1
        for step in 0...count {
            let p = CGFloat(step) / CGFloat(count), t = p * CGFloat(seconds), along = eased(p), airborne = min(1, sin(p * .pi) * 2.2)
            var point = Route.point(route, at: along)
            let ahead = Route.point(route, at: along + 0.012) - Route.point(route, at: along - 0.012), slope = atan2(ahead.y, abs(ahead.x) + 0.02 * tile)
            switch kind {
            case .bee: point = point + CGPoint(x: 0.02 * sin(t * 9), y: 0.026 * sin(t * 15)) * (tile * airborne)
            case .butterfly: point = point + CGPoint(x: 0.05 * sin(t * 4.3), y: 0.075 * sin(t * 2 * .pi * 2.3)) * (tile * airborne)
            case .bird: break
            }
            if abs(ahead.x) > 0.03 * tile, p < 0.92 { facing = ahead.x < 0 ? -1 : 1 }
            // Birds sit back on the air to land.
            let flare: CGFloat = if case .bird = kind { -0.45 * pulse(p, from: 0.78, for: 0.22) } else { 0 }
            poses.append(Pose(point: point, tilt: (min(max(slope, -0.9), 0.9) * lean * airborne + flare) * facing, facing: facing))
        }
        return Spell(isFlight: true, begin: begin, seconds: seconds, poses: poses, taps: [Tap(icon: to, kind: .press(weight), time: seconds - 0.03)])
    }

    private func rest(from begin: Double) -> Spell {
        let base = Pose(point: geometry.top(of: at), facing: pose.facing < 0 ? -1 : 1), tile = geometry.tile
        let seconds: Double = switch kind { case .bee: .random(in: 2.4...4.4); case .butterfly: .random(in: 4...9); case .bird: .random(in: 3...8) }
        let count = Int(seconds * 60), end = CGFloat(seconds)
        var poses: [Pose] = [], taps: [Tap] = []
        switch kind {
        case .bee:
            // Busy, even sitting down.
            for step in 0...count {
                let t = CGFloat(step) / 60, on = eased(t, from: 0.2, for: 0.5) * (1 - eased(t, from: end - 0.6, for: 0.5))
                poses.append(Pose(point: base.point + CGPoint(x: 0.09 * tile * sin(t * 2.4) * on, y: 0), tilt: 0.10 * sin(t * 4.9) * on, facing: base.facing))
            }
            taps = [Tap(icon: at, kind: .push(0.40), time: 0.9), Tap(icon: at, kind: .push(-0.40), time: 1.7)]
        case .butterfly:
            poses = [base, base]
        case .bird:
            var pecks: [CGFloat] = [], next = CGFloat.random(in: 0.7...1.2)
            for _ in 0..<Int.random(in: 1...3) { pecks.append(next); next += .random(in: 0.36...0.60) }
            // A hop to face the other way, if there is time.
            let turns = next + .random(in: 0.5...1.2), hops = turns < end - 0.8
            for step in 0...count {
                let t = CGFloat(step) / 60, peck = pecks.map { pulse(t, from: $0, for: 0.30) }.reduce(0, +), hop = hops ? pulse(t, from: turns, for: 0.30) : 0, side = hops && t > turns + 0.10 ? -base.facing : base.facing
                poses.append(Pose(point: base.point + CGPoint(x: 0, y: -0.12 * tile * hop), tilt: (0.70 * peck + 0.04 * sin(t * 1.9)) * side, facing: side))
            }
            taps = pecks.map { Tap(icon: at, kind: .press(0.20), time: Double($0) + 0.15) }
        }
        return Spell(isFlight: false, begin: begin, seconds: seconds, poses: poses, taps: taps)
    }
}
