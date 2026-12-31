import QuartzCore

/// An animal let loose on the icons.
final class Climber: Resident {
    /// The perch it is on, so that a Dock that has changed can put it back there.
    var place: Int { mind.at }
    private let species: Species
    private var mind: CritterMind<SystemRandomNumberGenerator>
    private var now: (beat: Beat, begin: Double, taps: [Tap])?
    private var riding: Int?
    private var softness: Softness?

    init(_ species: Species, geometry: DockGeometry, start: Int?, feel: @escaping (Tap) -> Void) {
        self.species = species
        var perches = (0..<geometry.count).map { Perch(point: geometry.top(of: $0), icon: $0) }
        // On the sill there is also a place to sit beside the icons.
        if geometry.style == .sill { perches.append(Perch(point: CGPoint(x: geometry.size.width - 0.95 * geometry.tile, y: geometry.size.height - 0.50 * geometry.tile), icon: nil)) }
        mind = CritterMind(species: species, perches: perches, start: min(start ?? perches.count * 2 / 3, perches.count - 1), tile: geometry.tile, random: SystemRandomNumberGenerator())
        riding = mind.perch.icon
        super.init(geometry: geometry, feel: feel)
    }

    override var rate: Float { now?.beat.rate ?? 60 }

    override func live(at time: Double, since elapsed: Double) -> Portrait? {
        if now == nil || time - now!.begin >= now!.beat.seconds {
            // From where the last move ended, unless the Mac has been asleep since.
            let due = now.map { $0.begin + $0.beat.seconds } ?? time, begin = time - due < 0.25 ? due : time
            riding = mind.perch.icon
            let beat = mind.next(attention: attention)
            now = (beat, begin, beat.taps)
        }
        let (beat, begin, taps) = now!, moment = time - begin
        for tap in taps where tap.time <= moment { touch(tap) }
        now!.taps.removeAll { $0.time <= moment }
        let pose = beat.pose(CGFloat(moment))
        // In the air it lets go of one icon and gets ready for the next.
        if pose.airborne > 0.5 { riding = mind.perch.icon }
        if softness == nil { softness = Softness(pose) }
        return portrait(softness!.soften(pose, unit: geometry.tile * species.size, for: elapsed), lifted: lift(on: riding, elapsed: elapsed))
    }

    override func still() -> Portrait? {
        (now, softness) = (nil, nil)
        return portrait(mind.resting, lifted: .zero)
    }

    private func portrait(_ pose: CritterPose, lifted: CGPoint) -> Portrait {
        var portrait = Portrait(Quadruped.sculpture(species, pose), from: Self.view(facing: pose.facing, tilt: pose.tilt), root: pose.root + lifted,
                                unit: geometry.tile * species.size, middle: CGPoint(x: 0, y: -0.36), half: CGSize(width: 0.76, height: 0.50))
        portrait.shadow = 1 - pose.airborne
        portrait.shadowWidth = 0.27
        return portrait
    }

    /// Where the pointer is, when that is close enough to be worth watching.
    private var attention: CGFloat? {
        guard let hovered, abs(geometry.slot(hovered).center.x - mind.perch.point.x) < 5 * geometry.tile else { return nil }
        return geometry.slot(hovered).center.x
    }

    override func hoverChanged() {
        // Only something idle is worth interrupting. A nap goes on, whatever moves underneath.
        guard attention != nil, let now, now.beat.name == "watch" || now.beat.name == "stretch" else { return }
        let moment = CACurrentMediaTime() - now.begin
        guard moment > 0.45, moment < now.beat.seconds - 0.2 else { return }
        mind.interrupt(now.beat, at: moment)
        self.now = nil
    }
}
