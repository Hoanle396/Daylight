import simd

/// One soft shape. The layout matches `Shape` in LivingShader.txt.
nonisolated struct SoftShape {
    var a: SIMD4<Float>
    var b: SIMD4<Float>
    var back: SIMD4<Float>
    var belly: SIMD4<Float>
    var look: SIMD4<Float>
    var u = SIMD4<Float>(1, 0, 0, 0)
    var v = SIMD4<Float>(0, 1, 0, 0)
}

/// What something is covered in.
nonisolated struct Coat {
    enum Pattern: Float { case plain, tabby, monarch, clownfish, tang, bee, feathers, calico, wood, citrus, leaf, balloon }
    var back: SIMD3<Float>
    var belly: SIMD3<Float>
    var pattern = Pattern.plain
    var strength: Float = 1
    /// Length of the hairs, in units.
    var fur: Float = 0
    var shine: Float = 0
    var clear: Float = 0

    init(_ back: UInt32, _ belly: UInt32? = nil, _ pattern: Pattern = .plain, strength: Float = 1, fur: Float = 0, shine: Float = 0, clear: Float = 0) {
        // Light adds up properly only in linear color.
        func linear(_ hex: UInt32) -> SIMD3<Float> {
            let c = SIMD3<Float>(Float(hex >> 16 & 0xFF), Float(hex >> 8 & 0xFF), Float(hex & 0xFF)) / 255
            return SIMD3(pow(c.x, 2.2), pow(c.y, 2.2), pow(c.z, 2.2))
        }
        self.back = linear(back)
        self.belly = linear(belly ?? back)
        (self.pattern, self.strength, self.fur, self.shine, self.clear) = (pattern, strength, fur, shine, clear)
    }
}

/// A turn and a move. x is forward, y up, z toward whoever is looking.
nonisolated struct Joint {
    var turn = simd_quatf(angle: 0, axis: SIMD3(0, 1, 0))
    var place = SIMD3<Float>.zero

    func callAsFunction(_ p: SIMD3<Float>) -> SIMD3<Float> { turn.act(p) + place }
    func callAsFunction(_ x: Float, _ y: Float, _ z: Float = 0) -> SIMD3<Float> { self(SIMD3(x, y, z)) }
    func then(_ inner: Joint) -> Joint { Joint(turn: turn * inner.turn, place: self(inner.place)) }
    static func at(_ place: SIMD3<Float>, yaw: Float = 0, pitch: Float = 0, roll: Float = 0) -> Joint {
        Joint(turn: simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: pitch, axis: SIMD3(0, 0, 1)) * simd_quatf(angle: roll, axis: SIMD3(1, 0, 0)), place: place)
    }
}

/// An animal, as the shapes that make it up.
nonisolated struct Sculpture {
    private(set) var shapes: [SoftShape] = []

    mutating func limb(_ a: SIMD3<Float>, _ ra: Float, _ b: SIMD3<Float>, _ rb: Float, _ coat: Coat, blend: Float = 0.03, phase: Float = 0) {
        shapes.append(SoftShape(a: SIMD4(a, ra), b: SIMD4(b, rb), back: SIMD4(coat.back, 0), belly: SIMD4(coat.belly, blend), look: SIMD4(coat.pattern.rawValue, coat.shine, coat.fur, coat.strength),
                                u: SIMD4(1, 0, 0, phase), v: SIMD4(0, 1, 0, coat.clear)))
    }

    /// `joint` gives its center and which way its radii point.
    mutating func blob(_ joint: Joint, _ radii: SIMD3<Float>, _ coat: Coat, blend: Float = 0.03) {
        shapes.append(SoftShape(a: SIMD4(joint.place, 0), b: SIMD4(radii, 0), back: SIMD4(coat.back, 1), belly: SIMD4(coat.belly, blend), look: SIMD4(coat.pattern.rawValue, coat.shine, coat.fur, coat.strength),
                                u: SIMD4(joint.turn.act(SIMD3(1, 0, 0)), 0), v: SIMD4(joint.turn.act(SIMD3(0, 1, 0)), coat.clear)))
    }

    /// `half` is half its size along each side of `joint`.
    mutating func box(_ joint: Joint, _ half: SIMD3<Float>, round: Float, _ coat: Coat, blend: Float = 0) {
        add(joint, SIMD4(half, round), kind: 2, coat, blend: blend)
    }

    /// Stands along the y of `joint`, wide at the bottom, `top` wide above, cut flat at both ends.
    mutating func cone(_ joint: Joint, bottom: Float, top: Float, half: Float, round: Float, _ coat: Coat, blend: Float = 0, phase: Float = 0) {
        add(joint, SIMD4(bottom, top, half, round), kind: 3, coat, blend: blend, phase: phase)
    }

    private mutating func add(_ joint: Joint, _ size: SIMD4<Float>, kind: Float, _ coat: Coat, blend: Float, phase: Float = 0) {
        shapes.append(SoftShape(a: SIMD4(joint.place, 0), b: size, back: SIMD4(coat.back, kind), belly: SIMD4(coat.belly, blend), look: SIMD4(coat.pattern.rawValue, coat.shine, coat.fur, coat.strength),
                                u: SIMD4(joint.turn.act(SIMD3(1, 0, 0)), phase), v: SIMD4(joint.turn.act(SIMD3(0, 1, 0)), coat.clear)))
    }

    /// Limbs along a line of points, their thickness given from 0 at the start to 1.
    mutating func chain(_ points: [SIMD3<Float>], _ coat: Coat, blend: Float = 0.02, radius: (Float) -> Float) {
        var length: Float = 0
        for index in 0..<(points.count - 1) {
            let t = Float(index) / Float(points.count - 1), next = Float(index + 1) / Float(points.count - 1)
            limb(points[index], radius(t), points[index + 1], radius(next), coat, blend: blend, phase: length)
            length += simd_distance(points[index], points[index + 1])
        }
    }

    /// Everything, seen after turning the whole animal.
    func seen(from view: Joint) -> [SoftShape] {
        shapes.map { shape in
            var shape = shape
            func move(_ p: SIMD4<Float>) -> SIMD4<Float> { SIMD4(view(SIMD3(p.x, p.y, p.z)), p.w) }
            func spin(_ p: SIMD4<Float>) -> SIMD4<Float> { SIMD4(view.turn.act(SIMD3(p.x, p.y, p.z)), p.w) }
            shape.a = move(shape.a)
            if shape.back.w < 0.5 { shape.b = move(shape.b) } else { shape.u = spin(shape.u); shape.v = spin(shape.v) }
            return shape
        }
    }
}

/// Bends a two-part limb to reach a point. A joint only ever folds one way, whichever way
/// the limb is pointing: hanging down, an `elbow` goes back and a knee goes forward.
nonisolated func middle(from a: SIMD3<Float>, to b: SIMD3<Float>, _ first: Float, _ second: Float, elbow: Bool) -> SIMD3<Float> {
    let reach = b - a, length = min(max(simd_length(reach), abs(first - second) + 0.001), first + second - 0.0005), along = simd_normalize(reach)
    let cosine = (first * first + length * length - second * second) / (2 * first * length)
    let side = simd_normalize(SIMD3(along.y, -along.x, 0)) * (elbow ? 1 : -1)
    return a + along * (first * cosine) + side * (first * max(0, 1 - cosine * cosine).squareRoot())
}
