import CoreGraphics

/// Something that is pulled toward where it should be, and has weight of its own.
struct Spring {
    private(set) var value: CGPoint
    private var speed = CGPoint.zero
    /// How quickly it answers, in swings a second, and how soon it settles. Below 1 it overshoots a little.
    let pace: CGFloat, damping: CGFloat

    init(_ value: CGPoint, pace: CGFloat, damping: CGFloat) { (self.value, self.pace, self.damping) = (value, pace, damping) }

    mutating func pull(toward goal: CGPoint, for elapsed: Double) -> CGPoint {
        let stiffness = pow(2 * .pi * pace, 2), drag = 4 * .pi * pace * damping
        // Small steps, so that a late frame can't shake it apart.
        var left = min(elapsed, 0.1)
        while left > 0 {
            let step = CGFloat(min(left, 0.004))
            speed = speed + ((goal - value) * stiffness - speed * drag) * step
            value = value + speed * step
            left -= 0.004
        }
        return value
    }
}

/// Gives a pose the weight it lacks: the body answers quickly, the head a little later, and
/// the tail trails behind and swings on. Paws are left alone, since they belong to the ground.
struct Softness {
    private var hip, shoulder, head, turn, look: Spring
    private var tail: [Spring]
    private var lastRoot: CGPoint

    init(_ pose: CritterPose) {
        let s = pose.stance
        hip = Spring(s.hip, pace: 5.5, damping: 0.85)
        shoulder = Spring(s.shoulder, pace: 5.5, damping: 0.85)
        head = Spring(s.head, pace: 4.2, damping: 0.80)
        turn = Spring(CGPoint(x: pose.facing, y: pose.tilt), pace: 4.0, damping: 0.95)
        look = Spring(CGPoint(x: pose.look, y: s.headTilt), pace: 2.6, damping: 0.90)
        tail = [Spring(s.tail.0, pace: 3.4, damping: 0.70), Spring(s.tail.1, pace: 2.2, damping: 0.52), Spring(s.tail.2, pace: 1.5, damping: 0.42)]
        lastRoot = pose.root
    }

    mutating func soften(_ pose: CritterPose, unit: CGFloat, for elapsed: Double) -> CritterPose {
        var soft = pose
        // Moving the whole animal leaves the end of its tail behind.
        let moved = (pose.root - lastRoot) * (1 / unit), dragged = CGPoint(x: moved.x * (pose.facing < 0 ? -1 : 1), y: moved.y)
        lastRoot = pose.root
        soft.stance.hip = hip.pull(toward: pose.stance.hip, for: elapsed)
        soft.stance.shoulder = shoulder.pull(toward: pose.stance.shoulder, for: elapsed)
        soft.stance.head = head.pull(toward: pose.stance.head, for: elapsed)
        let turned = turn.pull(toward: CGPoint(x: pose.facing, y: pose.tilt), for: elapsed), looked = look.pull(toward: CGPoint(x: pose.look, y: pose.stance.headTilt), for: elapsed)
        (soft.facing, soft.tilt) = (min(max(turned.x, -1.05), 1.05), turned.y)
        (soft.look, soft.stance.headTilt) = (looked.x, looked.y)
        let drags: [CGFloat] = [0.2, 0.8, 1.6], goals = [pose.stance.tail.0, pose.stance.tail.1, pose.stance.tail.2]
        let ends = tail.indices.map { index in tail[index].pull(toward: goals[index] - dragged * (drags[index] * 5), for: elapsed) }
        soft.stance.tail = (ends[0], ends[1], ends[2])
        return soft
    }
}
