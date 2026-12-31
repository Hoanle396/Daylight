import CoreGraphics

/// How a four-legged animal holds itself, seen from the side. Lengths are in its own
/// units, with its feet at zero and up negative. Any two can be blended.
struct Stance {
    var hip: CGPoint
    var shoulder: CGPoint
    /// From the shoulder.
    var head: CGPoint
    /// Positive looks down.
    var headTilt: CGFloat = 0
    /// Near and far.
    var hind: (CGPoint, CGPoint)
    var fore: (CGPoint, CGPoint)
    /// Three points from where the tail starts to its tip.
    var tail: (CGPoint, CGPoint, CGPoint)
    var arch: CGFloat = 0.01

    static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static let stand = Stance(hip: p(-0.19, -0.285), shoulder: p(0.15, -0.285), head: p(0.115, -0.105), hind: (p(-0.23, 0), p(-0.17, 0)), fore: (p(0.14, 0), p(0.19, 0)),
                              tail: (p(-0.12, 0.00), p(-0.22, -0.08), p(-0.24, -0.25)))
    static let crouch = Stance(hip: p(-0.20, -0.215), shoulder: p(0.13, -0.175), head: p(0.135, -0.035), hind: (p(-0.19, 0), p(-0.13, 0)), fore: (p(0.16, 0), p(0.21, 0)),
                               tail: (p(-0.12, 0.08), p(-0.24, 0.12), p(-0.36, 0.08)))
    static let sit = Stance(hip: p(-0.105, -0.125), shoulder: p(0.050, -0.325), head: p(0.060, -0.130), hind: (p(0.030, 0), p(-0.005, 0)), fore: (p(0.090, 0), p(0.065, 0)),
                            tail: (p(-0.12, 0.07), p(-0.20, 0.10), p(-0.28, 0.04)))
    static let loaf = Stance(hip: p(-0.145, -0.115), shoulder: p(0.095, -0.120), head: p(0.110, -0.055), headTilt: 0.10, hind: (p(-0.03, 0), p(0.00, 0)), fore: (p(0.16, 0), p(0.18, 0)),
                             tail: (p(-0.10, 0.07), p(-0.06, 0.09), p(0.08, 0.090)), arch: 0.02)
    static let leap = Stance(hip: p(-0.22, -0.28), shoulder: p(0.18, -0.31), head: p(0.140, -0.065), hind: (p(-0.46, -0.13), p(-0.42, -0.09)), fore: (p(0.43, -0.25), p(0.38, -0.18)),
                             tail: (p(-0.13, 0.00), p(-0.26, 0.02), p(-0.39, -0.03)), arch: -0.005)
    static let reach = Stance(hip: p(-0.18, -0.33), shoulder: p(0.15, -0.245), head: p(0.130, -0.065), hind: (p(-0.26, -0.10), p(-0.21, -0.07)), fore: (p(0.24, 0), p(0.29, -0.01)),
                              tail: (p(-0.12, -0.06), p(-0.22, -0.15), p(-0.27, -0.28)))
    static let stretch = Stance(hip: p(-0.15, -0.315), shoulder: p(0.14, -0.145), head: p(0.130, -0.015), headTilt: -0.15, hind: (p(-0.20, 0), p(-0.14, 0)), fore: (p(0.35, 0), p(0.31, 0)),
                                tail: (p(-0.08, -0.12), p(-0.12, -0.25), p(-0.05, -0.36)), arch: -0.02)

    func blended(with b: Stance, _ t: CGFloat) -> Stance {
        func pair(_ a: (CGPoint, CGPoint), _ b: (CGPoint, CGPoint)) -> (CGPoint, CGPoint) { (mix(a.0, b.0, t), mix(a.1, b.1, t)) }
        return Stance(hip: mix(hip, b.hip, t), shoulder: mix(shoulder, b.shoulder, t), head: mix(head, b.head, t), headTilt: mix(headTilt, b.headTilt, t),
                      hind: pair(hind, b.hind), fore: pair(fore, b.fore), tail: (mix(tail.0, b.tail.0, t), mix(tail.1, b.tail.1, t), mix(tail.2, b.tail.2, t)), arch: mix(arch, b.arch, t))
    }
}

/// An animal at one instant.
struct CritterPose {
    var stance: Stance
    /// Where its feet are, in Dock points.
    var root: CGPoint
    /// 1 is right, -1 left. Between the two it is turning.
    var facing: CGFloat
    /// Nose up is negative when it faces right.
    var tilt: CGFloat = 0
    /// Where the head is turned, -1 to 1. Positive is further ahead.
    var look: CGFloat = 0
    /// 1 is wide open.
    var eyes: CGFloat = 1
    /// Fades the shadow under its feet as it leaves the ground.
    var airborne: CGFloat = 0
    var holdsTreat: CGFloat = 0
}

/// What the cat looks like. The rest of it is the same cat.
enum CatCoat: String, CaseIterable {
    case calico, siamese, snow, ginger, blue, tuxedo

    /// Where the choice is kept. It is the same cat in every theme.
    static let key = "catCoat"

    var title: String {
        switch self {
        case .calico: "Calico"
        case .siamese: "Siamese"
        case .snow: "Snow White"
        case .ginger: "Ginger"
        case .blue: "Blue Grey"
        case .tuxedo: "Tuxedo"
        }
    }
}

struct Species: Equatable {
    enum Kind { case cat, squirrel, fox }
    let kind: Kind
    var coat = CatCoat.calico
    /// Points per unit, in icon sizes.
    let size: CGFloat
    /// Above 1 is livelier.
    let pace: Double

    static let cat = Species(kind: .cat, size: 1.62, pace: 1)
    static let squirrel = Species(kind: .squirrel, size: 1.42, pace: 1.35)
    static let fox = Species(kind: .fox, size: 1.50, pace: 1.12)

    /// The same stance, the way this animal would hold it.
    func carried(_ stance: Stance, lifted: CGFloat = 0.92) -> Stance {
        guard kind == .squirrel else { return stance }
        var own = stance
        // The tail goes up over the back, whatever else is going on.
        own.tail = (mix(stance.tail.0, CGPoint(x: -0.17, y: 0.00), lifted), mix(stance.tail.1, CGPoint(x: -0.17, y: -0.33), lifted), mix(stance.tail.2, CGPoint(x: -0.29, y: -0.37), lifted))
        // Sitting, it is hunched and round, with its hands held to its chest.
        let upright = eased((stance.hip.y - stance.shoulder.y - 0.06) / 0.14)
        own.shoulder = own.shoulder + CGPoint(x: 0.005, y: 0.085) * upright
        own.head = own.head + CGPoint(x: 0.004, y: 0.018) * upright
        func hand(_ foot: CGPoint, _ x: CGFloat) -> CGPoint { mix(foot, CGPoint(x: x, y: min(foot.y, -0.150)), upright) }
        own.fore = (hand(own.fore.0, max(own.fore.0.x, 0.115)), hand(own.fore.1, max(own.fore.1.x, 0.108)))
        return own
    }
}
