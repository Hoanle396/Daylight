import CoreGraphics

/// Somewhere to stand: the top of an icon, or a spot beside them.
struct Perch: Equatable {
    var point: CGPoint
    var icon: Int?
}

/// What an icon feels when something lands on it or pushes it.
struct Tap {
    /// How hard, where 1 is a cat.
    enum Kind { case press(CGFloat), push(CGFloat) }
    var icon: Int
    var kind: Kind
    /// Seconds into the beat.
    var time: Double
}

/// One thing an animal does, start to finish.
struct Beat {
    var name: String
    var seconds: Double
    /// Frames a second it needs to look smooth.
    var rate: Float = 60
    var taps: [Tap] = []
    /// The move alone, before breathing and blinking are added.
    fileprivate var plain: (CGFloat) -> CritterPose
    fileprivate var clock: Double
    var pose: (CGFloat) -> CritterPose
}

/// Decides what an animal does next, and keeps each move starting where the last one ended.
struct CritterMind<Random: RandomNumberGenerator> {
    let species: Species
    let perches: [Perch]
    let tile: CGFloat
    private(set) var at: Int
    private(set) var facing: CGFloat = -1
    private var stance = Stance.sit
    private var look: CGFloat = 0
    private var clock = 0.0
    private var plan: [Move] = []
    private var random: Random

    enum Move: Equatable { case hop(Int), run(Int), walk(Int), pounce(Int), watch, wash, nap, stretch, bat(Int), treat, dig }

    init(species: Species, perches: [Perch], start: Int, tile: CGFloat, random: Random) {
        self.species = species
        self.perches = perches
        self.tile = tile
        self.random = random
        at = start
    }

    var perch: Perch { perches[at] }
    /// Sitting where it is, doing nothing.
    var resting: CritterPose { CritterPose(stance: species.carried(.sit), root: perch.point, facing: facing, look: 0.4) }

    /// Pass where the pointer is, along the Dock, to have the animal stay put and watch it.
    mutating func next(attention: CGFloat? = nil) -> Beat {
        if let attention {
            plan = []
            return watch(for: 1.2, toward: attention)
        }
        if plan.isEmpty { plan = think() }
        return perform(plan.removeFirst())
    }

    private mutating func think() -> [Move] {
        let sides = [at - 1, at + 1].filter(perches.indices.contains)
        guard let side = sides.randomElement(using: &random) else { return [.watch] }
        switch Int.random(in: 0..<100, using: &random) {
        case ..<46:
            // Off to somewhere else, usually toward the longer side.
            let direction = CGFloat.random(in: 0...1, using: &random) < CGFloat(at) / CGFloat(max(1, perches.count - 1)) ? -1 : 1, isWalking = species.kind != .squirrel && Int.random(in: 0..<10, using: &random) < 7
            let steps = isWalking ? Int.random(in: 1...4, using: &random) : Int.random(in: 2...6, using: &random), to = min(max(at + steps * direction, 0), perches.count - 1)
            // Down from the icons to the sill, or up again, takes a jump.
            guard to != at, perches[to].icon != nil, perch.icon != nil else { return [.hop(side), .watch] }
            return [isWalking ? .walk(to) : .run(to), .watch]
        case ..<52: return [.hop(side), .watch]
        case ..<60: return [.bat(side), .watch]
        case ..<72: return [.pounce(side), species.kind == .cat ? .wash : .watch]
        case ..<84: return [species.kind == .cat ? .wash : species.kind == .squirrel ? .treat : .dig]
        case ..<92: return [.nap, .stretch]
        default: return [.stretch, .watch]
        }
    }

    // MARK: Moves

    private mutating func perform(_ move: Move) -> Beat {
        switch move {
        case .hop(let to): hop(to: to, windUp: 0.42, settle: 0.50)
        case .walk(let to): walk(to: to)
        case .run(let to): run(to: to)
        case .pounce(let to): hop(to: to, windUp: 1.15, settle: 0.50, wiggles: true)
        case .watch: watch(for: .random(in: 2.6...5.2, using: &random), toward: nil)
        case .wash: wash()
        case .nap: nap()
        case .stretch: stretch()
        case .bat(let icon): bat(at: icon)
        case .treat: treat()
        case .dig: dig()
        }
    }

    /// Stops a move part way, so the next one starts from there.
    mutating func interrupt(_ beat: Beat, at time: Double) {
        let pose = beat.plain(CGFloat(time))
        (stance, look, facing) = (pose.stance, pose.look, pose.facing < 0 ? -1 : 1)
        clock = beat.clock + time
        plan = []
    }

    /// Finishes a move: things that never stop, like breathing, are added on top of it, by a
    /// clock that runs on from one move to the next.
    private mutating func beat(_ name: String, _ seconds: Double, rate: Float = 60, taps: [Tap] = [], _ move: @escaping (CGFloat) -> CritterPose) -> Beat {
        let start = clock, species = species, lastLook = look
        let plain = { (t: CGFloat) -> CritterPose in
            var pose = move(t)
            pose.look += lastLook * (1 - eased(t, from: 0, for: 0.3))
            return pose
        }
        let end = plain(CGFloat(seconds))
        (stance, look, facing) = (end.stance, end.look, end.facing < 0 ? -1 : 1)
        clock += seconds
        return Beat(name: name, seconds: seconds, rate: rate, taps: taps, plain: plain, clock: start) { t in
            var pose = plain(t)
            let now = start + Double(t), life = 1 - pose.airborne
            let sway = CGFloat(sin(now * 1.7) * 0.6 + sin(now * 2.9 + 1) * 0.4) * life, breath = CGFloat(sin(now * 2.2))
            pose.stance = species.carried(pose.stance, lifted: 0.92 - 0.55 * pose.airborne)
            pose.stance.tail.1 = pose.stance.tail.1 + CGPoint(x: 0.018 * sway, y: -0.012 * sway)
            pose.stance.tail.2 = pose.stance.tail.2 + CGPoint(x: 0.050 * sway, y: -0.036 * abs(sway))
            pose.stance.shoulder.y -= 0.006 * breath
            pose.stance.arch += 0.005 * breath
            // A blink every few seconds, never quite regular.
            let cycle = (now + 0.9 * sin(now * 0.23)).truncatingRemainder(dividingBy: 3.4)
            pose.eyes = min(pose.eyes, cycle < 0.18 ? CGFloat(abs(cycle - 0.09) / 0.09) : 1)
            return pose
        }
    }

    /// Where it looks when nothing in particular is going on: one thing for a while, then another.
    private static func glance(_ t: CGFloat) -> CGFloat {
        func pick(_ index: CGFloat) -> CGFloat { let x = sin(index * 12.9898 + 4.1) * 43758.5453; return (x - floor(x)) * 1.7 - 0.85 }
        let step = floor(t / 1.35), into = t / 1.35 - step
        return mix(pick(step), pick(step + 1), eased((into - 0.72) / 0.28))
    }

    private mutating func watch(for seconds: Double, toward pointer: CGFloat?) -> Beat {
        let from = stance, root = perch.point, before = facing, offset = CGFloat(clock)
        let after: CGFloat = pointer.map { abs($0 - root.x) < tile * 0.3 ? before : ($0 < root.x ? -1 : 1) } ?? before
        return beat("watch", seconds, rate: 60) { t in
            let arrive = eased(t, from: 0, for: 0.75)
            var pose = CritterPose(stance: from.blended(with: .sit, arrive), root: root, facing: mix(before, after, eased(t, from: 0, for: 0.55)))
            pose.look = (pointer == nil ? Self.glance(t + offset) : 0.8) * arrive
            pose.stance.headTilt += (0.10 * sin((t + offset) * 1.1) - (pointer == nil ? 0 : 0.10)) * arrive
            return pose
        }
    }

    /// The top of the icons at some place along them, for feet that are between two.
    private func ground(at x: CGFloat) -> CGFloat {
        let near = perches.indices.min { abs(perches[$0].point.x - x) < abs(perches[$1].point.x - x) } ?? at, a = perches[near].point
        let other = x < a.x ? near - 1 : near + 1
        guard perches.indices.contains(other), perches[other].icon != nil, perches[near].icon != nil else { return a.y }
        let b = perches[other].point
        return mix(a.y, b.y, eased((x - a.x) / (b.x - a.x)))
    }

    /// A walk that never slides: each paw stays put on the icon until its turn to move.
    private mutating func walk(to index: Int) -> Beat {
        let from = stance, a = perch.point, b = perches[index].point, before = facing, after: CGFloat = b.x < a.x ? -1 : 1
        let unit = tile * species.size, distance = abs(b.x - a.x) / unit, stride: CGFloat = 0.40, speed: CGFloat = 0.62 * CGFloat(species.pace)
        let up: CGFloat = 0.65, ramp: CGFloat = 0.55, cruise = max(0, distance / speed - ramp), seconds = up + ramp * 2 + cruise + 0.15
        let ground = self
        at = index
        /// How far it has come: speeding up, steady, slowing down.
        func travelled(_ t: CGFloat) -> CGFloat {
            let t = min(max(t - up, 0), ramp * 2 + cruise), top = distance / (ramp + cruise)
            if t < ramp { return top * t * t / (2 * ramp) }
            if t < ramp + cruise { return top * (t - ramp / 2) }
            let left = ramp * 2 + cruise - t
            return distance - top * left * left / (2 * ramp)
        }
        // Hind, fore, hind, fore, a quarter of a stride apart: the way cats walk.
        let phases: [CGFloat] = [0, 0.5, 0.25, 0.75], down: CGFloat = 0.64
        return beat("walk", Double(seconds)) { t in
            let gone = travelled(t), x = a.x + after * gone * unit, rise = eased(t, from: 0, for: up)
            var pose = CritterPose(stance: from.blended(with: .stand, rise), root: CGPoint(x: x, y: ground.ground(at: x)), facing: mix(before, after, eased(t, from: 0.05, for: 0.6)))
            let home = Stance.stand, homes = [home.hind.0, home.hind.1, home.fore.0, home.fore.1]
            var feet = [pose.stance.hind.0, pose.stance.hind.1, pose.stance.fore.0, pose.stance.fore.1], busy: CGFloat = 0
            for foot in 0..<4 {
                let cycle = gone / stride - phases[foot], count = floor(cycle), into = cycle - count
                /// Where the paw stands during one stride: under its joint halfway through.
                func planted(_ n: CGFloat) -> CGFloat { min(max((n + phases[foot] + down / 2) * stride, 0), distance) }
                let swing = eased((into - down) / (1 - down)), place = mix(planted(count), planted(count + 1), swing), lift = into > down ? sin((into - down) / (1 - down) * .pi) : 0
                let isMoving = planted(count) != planted(count + 1) ? lift : 0, worldX = a.x + after * (place + homes[foot].x) * unit
                let walking = CGPoint(x: homes[foot].x + place - gone, y: (ground.ground(at: worldX) - pose.root.y) / unit - 0.062 * isMoving)
                feet[foot] = mix(feet[foot], walking, eased(t, from: up * 0.55, for: up * 0.45))
                busy = max(busy, isMoving)
            }
            pose.stance.hind = (feet[0], feet[1])
            pose.stance.fore = (feet[2], feet[3])
            // Hips and shoulders take turns carrying the weight. The head stays level through it.
            let beat = gone / stride * 2 * .pi, going = eased(t, from: up * 0.8, for: 0.4) * (1 - eased(t, from: seconds - 0.6, for: 0.5))
            pose.stance.hip.y += 0.011 * cos(beat * 2) * going
            pose.stance.shoulder.y += (0.012 * cos(beat * 2 + 1.6) + 0.012) * going
            pose.stance.head.y -= 0.012 * cos(beat * 2 + 1.6) * going
            pose.stance.head.x += 0.020 * going
            pose.stance.tail.1.y += 0.020 * sin(beat + 0.6) * going
            pose.stance.tail.2.x += 0.040 * sin(beat) * going
            pose.look = 0.35 * going
            return pose
        }
    }

    /// Bounding along the tops of the icons, one leap flowing into the next.
    private mutating func run(to index: Int) -> Beat {
        let from = stance, start = perch.point, before = facing, after: CGFloat = perches[index].point.x < start.x ? -1 : 1, step = index < at ? -1 : 1
        let stops = Swift.stride(from: at, through: index, by: step).map { perches[$0] }, bound = CGFloat(0.36 / sqrt(species.pace)), wind: CGFloat = 0.40, land: CGFloat = 0.45
        let count = CGFloat(stops.count - 1), unit = tile
        at = index
        let taps = stops.enumerated().dropFirst().compactMap { index, stop in stop.icon.map { Tap(icon: $0, kind: .press(0.8), time: Double(wind + bound * CGFloat(index))) } }
        return beat("run", Double(wind + bound * count + land), taps: taps) { t in
            let turned = mix(before, after, eased(t, from: 0, for: 0.40))
            if t < wind { return CritterPose(stance: from.blended(with: .crouch, eased(t, from: 0, for: wind)), root: start, facing: turned) }
            let along = min((t - wind) / bound, count), hop = min(floor(along), count - 1), p = along - hop
            let a = stops[Int(hop)].point, b = stops[Int(hop) + 1].point
            if t < wind + bound * count {
                // Gathered, stretched out, reaching, gathered again.
                let out = eased(p, from: 0, for: 0.40), reaching = eased(p, from: 0.46, for: 0.30), gather = eased(p, from: 0.74, for: 0.26)
                // Legs take up the landing, so the body never stops dead or bounces.
                let arc = 0.5 - 0.5 * cos(p * 2 * .pi)
                var pose = CritterPose(stance: Stance.crouch.blended(with: .leap, out).blended(with: .reach, reaching).blended(with: .crouch, gather), root: CGPoint(x: mix(a.x, b.x, p), y: mix(a.y, b.y, p) - 0.30 * unit * arc), facing: turned)
                pose.tilt = after * -0.26 * cos(p * .pi) * min(1, arc * 2)
                pose.airborne = min(1, arc * 1.6)
                return pose
            }
            let q = t - wind - bound * count
            return CritterPose(stance: Stance.crouch.blended(with: .stand, eased(q, from: 0.06, for: land - 0.06)), root: b, facing: after)
        }
    }

    private mutating func hop(to index: Int, windUp: Double, settle: Double, wiggles: Bool = false) -> Beat {
        let from = stance, a = perch.point, b = perches[index].point, before = facing, after: CGFloat = b.x < a.x ? -1 : 1
        let unit = tile * species.size, distance = hypot(b.x - a.x, b.y - a.y) / tile
        let wind = CGFloat(windUp / species.pace), air = CGFloat((0.36 + 0.085 * Double(distance)) / sqrt(species.pace)), land = CGFloat(settle / species.pace)
        let height = tile * (0.26 + 0.14 * distance)
        at = index
        let taps = perches[index].icon.map { [Tap(icon: $0, kind: .press(1), time: Double(wind + air))] } ?? []
        let low = Stance.crouch.blended(with: .stand, 0.9)
        /// A paw that stays at a place on the Dock while the body moves over it.
        func hold(_ foot: CGPoint, at place: CGPoint, from root: CGPoint) -> CGPoint { CGPoint(x: foot.x + (place.x - root.x) / unit * after, y: foot.y + (place.y - root.y) / unit) }
        return beat(wiggles ? "pounce" : "hop", Double(wind + air + land), taps: taps) { t in
            let turn = mix(before, after, eased(t, from: 0, for: min(wind * 0.8, 0.45)))
            if t < wind {
                var pose = CritterPose(stance: from.blended(with: .crouch, eased(t, from: 0, for: wind * 0.85)), root: a, facing: turn)
                pose.look = 0.5 * eased(t, from: 0, for: wind)
                if wiggles {
                    let shake = sin(t * 25) * 0.014 * eased(t, from: 0.45, for: 0.25) * (1 - eased(t, from: wind - 0.15, for: 0.15))
                    pose.stance.hip.x += shake
                    pose.stance.tail.2.x += shake * 4
                }
                // Leaning back a little before going forward.
                pose.stance.hip.x -= 0.025 * pulse(t, from: wind * 0.35, for: wind * 0.95)
                return pose
            }
            if t < wind + air {
                let p = (t - wind) / air, rise = 4 * height * p * (1 - p)
                let opened = eased(p, from: 0, for: 0.40), gathered = eased(p, from: 0.50, for: 0.42)
                let root = CGPoint(x: mix(a.x, b.x, p), y: mix(a.y, b.y, p) - rise)
                var pose = CritterPose(stance: Stance.crouch.blended(with: .leap, opened).blended(with: .reach, gathered), root: root, facing: turn)
                // The hind paws push until the legs are straight. The front ones find the icon first.
                let push = 1 - eased(p, from: 0.08, for: 0.16), touch = eased(p, from: 0.78, for: 0.20), crouch = Stance.crouch, reach = Stance.reach
                pose.stance.hind = (mix(pose.stance.hind.0, hold(crouch.hind.0, at: a, from: root), push), mix(pose.stance.hind.1, hold(crouch.hind.1, at: a, from: root), push))
                pose.stance.fore = (mix(pose.stance.fore.0, hold(reach.fore.0, at: b, from: root), touch), mix(pose.stance.fore.1, hold(reach.fore.1, at: b, from: root), touch))
                pose.tilt = after * mix(-0.34, 0.20, eased(p)) * sin(min(1, p * 5) * .pi / 2)
                pose.airborne = min(1, sin(p * .pi) * 3)
                pose.look = 0.5
                return pose
            }
            let q = t - wind - air, hit = pulse(q, from: -0.05, for: min(land, 0.38))
            var pose = CritterPose(stance: Stance.reach.blended(with: .crouch, eased(q, from: 0, for: 0.16)).blended(with: low, eased(q, from: 0.12, for: max(land - 0.12, 0.03))), root: b, facing: after)
            pose.tilt = after * 0.20 * (1 - eased(q, from: 0, for: min(land, 0.16)))
            pose.stance.hip.y += 0.035 * hit
            pose.stance.shoulder.y += 0.040 * hit
            pose.look = 0.5 * (1 - eased(q, from: 0, for: land))
            return pose
        }
    }

    private mutating func wash() -> Beat {
        let from = stance, root = perch.point, face = facing, length: CGFloat = 4.2
        return beat("wash", Double(length)) { t in
            var pose = CritterPose(stance: from.blended(with: .sit, eased(t, from: 0, for: 0.7)), root: root, facing: face)
            let up = eased(t, from: 0.6, for: 0.6) * (1 - eased(t, from: length - 0.75, for: 0.65)), lick = sin(t * 8.2)
            pose.stance.fore.0 = mix(pose.stance.fore.0, CGPoint(x: 0.185, y: -0.395 - 0.028 * lick), up)
            pose.stance.headTilt = mix(pose.stance.headTilt, 0.34 + 0.08 * lick, up)
            pose.stance.head = pose.stance.head + CGPoint(x: 0.018, y: 0.030 + 0.012 * lick) * up
            pose.eyes = 1 - up
            pose.look = 0.30 * up
            return pose
        }
    }

    private mutating func nap() -> Beat {
        let from = stance, root = perch.point, face = facing, length = CGFloat.random(in: 8...13, using: &random)
        return beat("nap", Double(length), rate: 30) { t in
            let down = eased(t, from: 0, for: 0.9), asleep = eased(t, from: 0.9, for: 1.1) * (1 - eased(t, from: length - 0.7, for: 0.5))
            var pose = CritterPose(stance: from.blended(with: .loaf, down), root: root, facing: face)
            let breath = sin(t * 1.9) * asleep
            pose.stance.arch += 0.016 * breath
            pose.stance.head = pose.stance.head + CGPoint(x: 0.015, y: 0.035 + 0.006 * breath) * asleep
            pose.stance.headTilt += 0.10 * asleep
            pose.eyes = 1 - asleep
            return pose
        }
    }

    private mutating func stretch() -> Beat {
        let from = stance, root = perch.point, face = facing
        return beat("stretch", 2.3) { t in
            let out = eased(t, from: 0.35, for: 0.55), back = eased(t, from: 1.55, for: 0.6)
            var pose = CritterPose(stance: from.blended(with: .stand, eased(t, from: 0, for: 0.4)).blended(with: .stretch, out * (1 - back)), root: root, facing: face)
            let hold = out * (1 - back)
            pose.stance.hip.x += 0.006 * sin(t * 26) * hold
            pose.eyes = 1 - hold
            return pose
        }
    }

    /// Leans over and knocks at the next icon along.
    private mutating func bat(at index: Int) -> Beat {
        let from = stance, root = perch.point, before = facing, after: CGFloat = perches[index].point.x < root.x ? -1 : 1
        let swings: [CGFloat] = [0.75, 1.25, 1.65], lean = Stance.crouch.blended(with: .sit, 0.35)
        let taps = perches[index].icon.map { icon in swings.map { Tap(icon: icon, kind: .push(after), time: Double($0) + 0.14) } } ?? []
        return beat("bat", 2.6, rate: 60, taps: taps) { t in
            let over = eased(t, from: 0.15, for: 0.4) * (1 - eased(t, from: 2.05, for: 0.45))
            var pose = CritterPose(stance: from.blended(with: .sit, eased(t, from: 0, for: 0.3)).blended(with: lean, over), root: root, facing: mix(before, after, eased(t, from: 0, for: 0.45)))
            let swing = swings.map { pulse(t, from: $0, for: 0.30) }.reduce(0, +)
            pose.stance.fore.0 = mix(pose.stance.fore.0, CGPoint(x: 0.30 + 0.13 * swing, y: -0.21 + 0.17 * swing), over)
            pose.stance.shoulder.x += 0.05 * over + 0.02 * swing
            pose.stance.headTilt += 0.16 * over
            pose.look = 0.9 * over
            return pose
        }
    }

    private mutating func treat() -> Beat {
        let from = stance, root = perch.point, face = facing, length: CGFloat = 4.4
        return beat("treat", Double(length), rate: 60) { t in
            var pose = CritterPose(stance: from.blended(with: .sit, eased(t, from: 0, for: 0.35)), root: root, facing: face)
            let up = eased(t, from: 0.3, for: 0.3) * (1 - eased(t, from: length - 0.45, for: 0.35))
            // Bites come in bursts, with a look around between them.
            let biting = 0.5 + 0.5 * tanh(6 * sin(t * 2.3)), bite = sin(t * 24) * biting
            pose.stance.fore = (mix(pose.stance.fore.0, CGPoint(x: 0.165, y: -0.275), up), mix(pose.stance.fore.1, CGPoint(x: 0.160, y: -0.270), up))
            pose.stance.head = pose.stance.head + CGPoint(x: 0, y: 0.008 * bite) * up
            pose.look = (1 - biting) * 0.8 * up
            pose.holdsTreat = up
            return pose
        }
    }

    private mutating func dig() -> Beat {
        let from = stance, root = perch.point, face = facing, length: CGFloat = 3.0, icon = perch.icon
        let taps = icon.map { icon in stride(from: 0.6, to: 2.2, by: 0.5).enumerated().map { Tap(icon: icon, kind: .push($0.offset.isMultiple(of: 2) ? 0.5 : -0.5), time: $0.element) } } ?? []
        return beat("dig", Double(length), rate: 60, taps: taps) { t in
            let on = eased(t, from: 0.15, for: 0.3) * (1 - eased(t, from: length - 0.6, for: 0.4)), scratch = t * 21
            var pose = CritterPose(stance: from.blended(with: .stand, eased(t, from: 0, for: 0.3)).blended(with: .stretch, on * 0.62), root: root, facing: face)
            pose.stance.fore = (mix(pose.stance.fore.0, CGPoint(x: 0.19 + 0.06 * cos(scratch), y: -0.05 - 0.035 * sin(scratch)), on),
                                mix(pose.stance.fore.1, CGPoint(x: 0.22 - 0.06 * cos(scratch), y: -0.05 + 0.035 * sin(scratch)), on))
            pose.stance.hip.x += 0.008 * sin(scratch) * on
            pose.stance.headTilt += 0.22 * on
            pose.stance.tail.2.x += 0.05 * sin(t * 11) * on
            return pose
        }
    }
}
