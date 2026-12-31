import Foundation
import simd

/// Everything on the Dock that isn't a cat, a squirrel or a fox.
nonisolated enum Fauna {
    enum Fish: CaseIterable { case clownfish, tang }
    enum Bird: CaseIterable { case robin, bluebird, goldfinch }

    private static func p(_ x: Float, _ y: Float, _ z: Float = 0) -> SIMD3<Float> { SIMD3(x, y, z) }
    private static let eye = Coat(0x0D0A08, shine: 1.0)

    // MARK: In the water

    /// Nose at +x. `sweep` is where its tail is in its beat, `bend` how hard it is turning.
    static func fish(_ kind: Fish, sweep: Float, bend: Float) -> Sculpture {
        var body = Sculpture()
        let wag = sin(sweep) * 0.34 + bend * 0.5, lag = sin(sweep - 0.9) * 0.55 + bend * 0.7
        let skin: Coat, fin: Coat, tailFin: Coat, tall: Float
        switch kind {
        case .clownfish: (skin, fin, tailFin, tall) = (Coat(0xF26A14, 0xFF8F2E, .clownfish, shine: 0.30), Coat(0xE8620F, 0xFF9A3C, shine: 0.15, clear: 0.06), Coat(0xF07A1E, 0xFFA54A, shine: 0.15, clear: 0.10), 0.088)
        case .tang: (skin, fin, tailFin, tall) = (Coat(0x1746C8, 0x2F6BEA, .tang, shine: 0.32), Coat(0x0E2A8C, 0x1E4FCC, shine: 0.15, clear: 0.05), Coat(0xF7CE1C, 0xFFE05A, shine: 0.15, clear: 0.05), 0.104)
        }
        let rear = Joint.at(p(-0.115, 0), yaw: wag), end = rear.then(.at(p(-0.105, 0), yaw: lag - wag))
        body.blob(.at(p(0.005, 0)), SIMD3(0.185, tall, 0.052), skin, blend: 0.02)
        body.limb(rear(0.03, 0), 0.040, rear(-0.090, 0), 0.020, kind == .tang ? Coat(0x1440B4, shine: 0.3) : Coat(0xF0660F, 0xFF8F2E, shine: 0.3), blend: 0.035)
        for side in [-1, 1] as [Float] { body.blob(end.then(.at(p(-0.050, side * 0.030), pitch: side * -0.42)), SIMD3(0.068, 0.034, 0.008), tailFin, blend: 0.014) }
        body.blob(.at(p(-0.010, tall * 0.92), yaw: wag * 0.2, pitch: -0.10), SIMD3(0.105, 0.044, 0.008), fin, blend: 0.012)
        body.blob(.at(p(-0.050, -tall * 0.88), yaw: wag * 0.2, pitch: 0.22), SIMD3(0.062, 0.038, 0.008), fin, blend: 0.012)
        let flutter = 0.5 + 0.35 * sin(sweep * 1.3)
        for z in [-1, 1] as [Float] {
            body.blob(Joint.at(p(0.050, -0.022, z * 0.046), yaw: z * (0.5 + flutter * 0.5), pitch: -0.35).then(.at(p(-0.036, 0))), SIMD3(0.044, 0.026, 0.007), fin, blend: 0.006)
            body.blob(.at(p(0.122, 0.022, z * 0.034)), SIMD3(repeating: 0.0155), kind == .clownfish ? Coat(0xF7A03C, shine: 0.6) : Coat(0xE9ECF5, shine: 0.6), blend: 0)
            body.blob(.at(p(0.126, 0.023, z * 0.040)), SIMD3(repeating: 0.0115), eye, blend: 0)
        }
        return body
    }

    /// `spine` runs from the tip of the beak to the tail, in the plane of the leap. `up` is which side its back is on.
    static func dolphin(spine: [SIMD2<Float>], up: Float, kick: Float) -> Sculpture {
        var body = Sculpture()
        let skin = Coat(0x55707F, 0xEAF1F2, shine: 0.55), dark = Coat(0x465F6D, 0x5E7886, shine: 0.5)
        func at(_ t: Float) -> SIMD3<Float> {
            let place = min(max(t, 0), 1) * Float(spine.count - 1), index = min(spine.count - 2, Int(place)), q = simd_mix(spine[index], spine[index + 1], SIMD2(repeating: place - Float(index)))
            return p(q.x, q.y)
        }
        /// Looking along the body at a point on it: x toward the beak, y toward its back.
        func joint(_ t: Float, _ dx: Float = 0, _ dy: Float = 0, _ dz: Float = 0, yaw: Float = 0, pitch: Float = 0, roll: Float = 0) -> Joint {
            let ahead = simd_normalize(at(t - 0.05) - at(t + 0.05) + p(1e-5, 0)), back = p(-ahead.y, ahead.x) * up
            let frame = simd_quatf(simd_float3x3(ahead, back, simd_cross(ahead, back)))
            return Joint(turn: frame, place: at(t)).then(.at(p(dx, dy, dz), yaw: yaw, pitch: pitch, roll: roll))
        }
        func girth(_ t: Float) -> Float { t < 0.16 ? simd_mix(0.050, 0.082, t / 0.16) : t < 0.42 ? simd_mix(0.082, 0.112, (t - 0.16) / 0.26) : simd_mix(0.112, 0.018, pow((t - 0.42) / 0.58, 0.85)) }
        let marks: [Float] = [0.10, 0.17, 0.25, 0.34, 0.43, 0.53, 0.63, 0.73, 0.83, 0.92, 0.985]
        for (a, b) in zip(marks, marks.dropFirst()) { body.limb(joint(a)(p(0, 0)), girth(a), joint(b)(p(0, 0)), girth(b), skin, blend: 0.010) }
        body.limb(joint(0.085)(p(0, -0.012)), 0.032, joint(0.0)(p(0, -0.016)), 0.015, skin, blend: 0.026)
        // Dorsal fin, swept back.
        body.limb(joint(0.46)(p(0, girth(0.46) * 0.7)), 0.044, joint(0.56)(p(0, girth(0.52) + 0.092)), 0.007, dark, blend: 0.030)
        for z in [-1, 1] as [Float] {
            body.blob(joint(0.29, -0.040, -0.075, z * 0.082, yaw: z * -0.35, pitch: 0.75, roll: z * 0.5), SIMD3(0.080, 0.026, 0.013), dark, blend: 0.022)
            body.blob(joint(0.985, -0.030, kick * 0.6, z * 0.052, yaw: z * 0.62, pitch: -kick * 6), SIMD3(0.034, 0.012, 0.072), dark, blend: 0.022)
            body.blob(joint(0.125, 0, 0.004, z * 0.060), SIMD3(repeating: 0.0105), eye, blend: 0)
        }
        return body
    }

    // MARK: In the air

    /// `flap` is -1 with wings down, 1 with wings up. `rest` folds them.
    static func bird(_ kind: Bird, flap: Float, rest: Float, tuck: Float) -> Sculpture {
        var body = Sculpture()
        let back: Coat, chest: Coat, wing: Coat, tail: Coat, bill: Coat
        switch kind {
        case .robin: (back, chest, wing, tail, bill) = (Coat(0x7E6A50, 0xE9E2D4, fur: 0.008), Coat(0xE0661F, 0xE97A34, fur: 0.008), Coat(0x6E5B44, 0xB7A78E, .feathers, fur: 0.004), Coat(0x5F4D39, 0x8F7C64, .feathers), Coat(0x3A3129, shine: 0.4))
        case .bluebird: (back, chest, wing, tail, bill) = (Coat(0x2D62C4, 0xE8EDF6, fur: 0.008), Coat(0xD9803F, 0xE79A5C, fur: 0.008), Coat(0x2352B4, 0x6F93DB, .feathers, fur: 0.004), Coat(0x1E479E, 0x5C82CF, .feathers), Coat(0x2B2A30, shine: 0.4))
        case .goldfinch: (back, chest, wing, tail, bill) = (Coat(0xEDBE1C, 0xFFF3C4, fur: 0.008), Coat(0xF6CC2E, 0xFFE68A, fur: 0.008), Coat(0x2A2522, 0x6B6258, .feathers, fur: 0.004), Coat(0x24201D, 0x6B6258, .feathers), Coat(0xE8A06A, shine: 0.4))
        }
        let head = p(0.105, 0.285)
        body.limb(p(-0.105, 0.150), 0.044, p(0.010, 0.170), 0.084, back, blend: 0.03)
        body.limb(p(0.010, 0.168), 0.084, p(0.078, 0.215), 0.070, back, blend: 0.03)
        body.blob(.at(p(0.066, 0.180), pitch: 0.7), SIMD3(0.074, 0.062, 0.066), chest, blend: 0.024)
        body.blob(.at(head), SIMD3(0.064, 0.060, 0.058), back, blend: 0.03)
        if kind == .robin { body.blob(.at(head + p(0.026, -0.022)), SIMD3(0.046, 0.044, 0.050), chest, blend: 0.012) }
        if kind == .goldfinch { body.blob(.at(head + p(0.018, 0.040), pitch: -0.4), SIMD3(0.040, 0.024, 0.036), Coat(0x221D1A, fur: 0.006), blend: 0.010) }
        body.limb(head + p(0.050, -0.004), 0.015, head + p(0.104, -0.012), 0.003, bill, blend: 0.004)
        body.blob(.at(p(-0.215, 0.135 + 0.018 * (1 - rest)), pitch: 0.20 * rest), SIMD3(0.105, 0.012, 0.034), tail, blend: 0.020)
        for z in [-1, 1] as [Float] {
            body.blob(.at(head + p(0.030, 0.010, z * 0.047)), SIMD3(repeating: 0.0115), eye, blend: 0)
            // Folded along the body, or out to the side and beating.
            let folded = Joint.at(p(-0.050, 0.178, z * 0.074), yaw: z * 0.10, pitch: 0.24)
            let lift = flap * 0.95 + 0.12, root = p(0.015, 0.215, z * 0.055), out = simd_normalize(p(-0.16, sin(lift), z * cos(lift)))
            let open = Joint(turn: simd_quatf(simd_float3x3(simd_normalize(simd_cross(simd_cross(out, p(1, 0)), out)), simd_normalize(simd_cross(out, p(1, 0))) * -z, simd_cross(simd_normalize(simd_cross(simd_cross(out, p(1, 0)), out)), simd_normalize(simd_cross(out, p(1, 0))) * -z))), place: root + out * 0.115)
            body.blob(Joint(turn: simd_slerp(open.turn, folded.turn, rest), place: simd_mix(open.place, folded.place, SIMD3(repeating: rest))), simd_mix(SIMD3(0.066, 0.011, 0.140), SIMD3(0.128, 0.046, 0.016), SIMD3(repeating: rest)), wing, blend: 0.012)
            // Legs, drawn up in flight.
            let foot = simd_mix(p(0.020, 0.004, z * 0.028), p(-0.050, 0.092, z * 0.026), SIMD3(repeating: tuck)), leg = Coat(0x5A4636, shine: 0.2)
            body.limb(p(0.004, 0.096, z * 0.028), 0.0085, foot, 0.0065, leg, blend: 0.006)
            body.limb(foot, 0.0062, foot + p(0.032, 0, z * 0.006), 0.004, leg, blend: 0.004)
        }
        return body
    }

    /// `open` is 0 with wings together over its back, 1 with them flat.
    static func butterfly(open: Float) -> Sculpture {
        var body = Sculpture()
        let dark = Coat(0x1C1613, fur: 0.006), wing = Coat(0xF0760F, 0xE8871F, .monarch)
        body.limb(p(-0.115, 0.050), 0.011, p(-0.020, 0.062), 0.016, dark, blend: 0.012)
        body.limb(p(-0.020, 0.062), 0.019, p(0.030, 0.066), 0.019, dark, blend: 0.012)
        body.blob(.at(p(0.058, 0.070)), SIMD3(0.018, 0.016, 0.018), dark, blend: 0.008)
        let lift = (1 - open) * 1.42 - 0.05
        for z in [-1, 1] as [Float] {
            body.limb(p(0.066, 0.078, z * 0.007), 0.0028, p(0.128, 0.128, z * 0.040), 0.0040, dark, blend: 0)
            let hinge = Joint(turn: simd_quatf(angle: -z * lift, axis: p(1, 0)), place: p(0.008, 0.072))
            body.blob(hinge.then(.at(p(0.045, 0, z * 0.122), yaw: z * -0.95, roll: .pi / 2)), SIMD3(0.142, 0.082, 0.0085), wing, blend: 0.003)
            body.blob(hinge.then(.at(p(-0.055, -0.004, z * 0.090), yaw: z * -2.25, roll: .pi / 2)), SIMD3(0.104, 0.080, 0.0085), wing, blend: 0.003)
        }
        return body
    }

    static func bee(flap: Float, legs: Float) -> Sculpture {
        var body = Sculpture()
        let fuzz = Coat(0xC98A22, 0xE7BC62, fur: 0.018), dark = Coat(0x20150C, shine: 0.35)
        body.blob(.at(p(-0.098, 0.105), pitch: 0.20), SIMD3(0.098, 0.062, 0.060), Coat(0xE29A1E, 0xF3C35A, .bee, fur: 0.006, shine: 0.15), blend: 0.012)
        body.blob(.at(p(0.022, 0.130)), SIMD3(0.060, 0.056, 0.056), fuzz, blend: 0.014)
        body.blob(.at(p(0.092, 0.122)), SIMD3(0.034, 0.040, 0.042), Coat(0x33230F, 0x4A3418, fur: 0.008), blend: 0.010)
        for z in [-1, 1] as [Float] {
            body.blob(.at(p(0.102, 0.126, z * 0.030)), SIMD3(0.018, 0.026, 0.014), dark, blend: 0)
            body.limb(p(0.114, 0.150, z * 0.012), 0.0045, p(0.166, 0.172, z * 0.030), 0.004, dark, blend: 0)
            let hips: [Float] = [0.050, 0.018, -0.016]
            for (index, x) in hips.enumerated() {
                let reach = Float(index) * -0.018 + 0.016, knee = p(x + reach, 0.052 + 0.012 * legs, z * 0.076)
                body.limb(p(x, 0.096, z * 0.036), 0.0075, knee, 0.0065, dark, blend: 0.003)
                body.limb(knee, 0.0065, p(x + reach * 1.6, 0.004 + 0.045 * legs, z * 0.070), 0.0045, dark, blend: 0.003)
            }
            let glass = Coat(0xDDEBF2, 0xDDEBF2, shine: 0.8, clear: 0.52)
            for (dx, length, sweep) in [(0.020, 0.125, 0.55), (-0.012, 0.090, 0.95)] as [(Float, Float, Float)] {
                let hinge = Joint(turn: simd_quatf(angle: -z * (0.55 + 0.55 * flap), axis: p(1, 0)), place: p(dx, 0.176, z * 0.018))
                body.blob(hinge.then(.at(p(-length * sin(sweep), 0, z * length * cos(sweep)), yaw: z * (sweep - .pi / 2), roll: .pi / 2)), SIMD3(length, 0.040, 0.0075), glass, blend: 0)
            }
        }
        return body
    }

    // MARK: On the sand

    /// `stride` is how far through a step it is, as an angle. Camels move both legs on one side together.
    static func camel(stride: Float, rug: UInt32, isYoung: Bool) -> Sculpture {
        var body = Sculpture()
        let coat = Coat(0xB58A58, 0xD9B98C, fur: 0.010), wool = Coat(0x9C7345, 0xB58A58, fur: 0.020), dark = Coat(0x4A3524, shine: 0.1)
        let bob = 0.010 * cos(2 * stride), hip = p(-0.205, 0.500 + bob), chest = p(0.150, 0.485 + bob)
        body.limb(hip, 0.092, p(-0.02, 0.500 + bob), 0.118, coat, blend: 0.06)
        body.limb(p(-0.02, 0.500 + bob), 0.118, chest, 0.104, coat, blend: 0.06)
        body.limb(p(-0.045, 0.590 + bob), 0.085, p(-0.050, 0.690 + bob), 0.040, wool, blend: 0.06)
        // Down, then up: the neck of a camel.
        let sway = 0.018 * sin(2 * stride + 0.6), poll = p(0.420 + sway, 0.735 + bob)
        let curve = [p(0.180, 0.500 + bob), p(0.285, 0.475 + bob), p(0.360, 0.560 + bob), p(0.392 + sway * 0.7, 0.660 + bob), poll]
        body.chain(curve, coat, blend: 0.030) { 0.068 - 0.030 * $0 }
        body.chain([p(0.250, 0.430 + bob), p(0.345, 0.500 + bob)], wool, blend: 0.03) { _ in 0.034 }
        let head = Joint.at(poll + p(0.020, 0.012), yaw: -0.25, pitch: -0.16)
        body.blob(head, SIMD3(0.058, 0.042, 0.038), coat, blend: 0.02)
        body.limb(head(0.030, -0.006), 0.032, head(0.112, -0.022), 0.025, coat, blend: 0.02)
        body.blob(head.then(.at(p(0.128, -0.026))), SIMD3(0.018, 0.018, 0.020), Coat(0x8A6A48), blend: 0.010)
        for z in [-1, 1] as [Float] {
            body.limb(head(-0.030, 0.034, z * 0.026), 0.013, head(-0.050, 0.066, z * 0.036), 0.007, coat, blend: 0.006)
            body.blob(head.then(.at(p(0.018, 0.014, z * 0.034))), SIMD3(repeating: 0.0105), eye, blend: 0)
            let phase = stride + (z > 0 ? 0 : .pi)
            for (root, isHind) in [(hip, true), (chest, false)] {
                // Planted and sliding back for most of the step, then swung quickly forward.
                let turn = phase + (isHind ? -0.45 : 0), swing = max(0, sin(turn)), place = -cos(turn) * 0.105
                let foot = p(root.x + (isHind ? -0.015 : 0.010) + place, 0.022 + 0.055 * swing, z * 0.062), joint = root + p(0, -0.040, z * 0.060)
                let knee = middle(from: joint, to: foot, 0.235, 0.250, elbow: isHind)
                body.limb(joint, isHind ? 0.066 : 0.056, knee, 0.029, coat, blend: 0.035)
                body.limb(knee, 0.028, foot, 0.019, coat, blend: 0.012)
                body.blob(.at(foot + p(0.010, -0.006)), SIMD3(0.036, 0.017, 0.028), dark, blend: 0.010)
            }
        }
        body.limb(hip + p(-0.080, 0.030), 0.012, hip + p(-0.110 - 0.02 * sin(2 * stride), -0.120), 0.010, wool, blend: 0.012)
        if !isYoung {
            // A saddle rug, with a load on either side.
            body.blob(.at(p(-0.030, 0.570 + bob)), SIMD3(0.135, 0.105, 0.128), Coat(rug, fur: 0.004), blend: 0.006)
            for z in [-1, 1] as [Float] { body.blob(.at(p(0.010, 0.480 + bob + 0.006 * sin(2 * stride), z * 0.125)), SIMD3(0.082, 0.066, 0.036), Coat(0x8B4A32, 0x6E3826, fur: 0.004), blend: 0.012) }
        }
        return body
    }

    // MARK: Aloft

    /// A hot air balloon, its basket at zero. `turn` is how far it has spun.
    static func balloon(turn: Float) -> Sculpture {
        var body = Sculpture()
        let spin = simd_quatf(angle: turn, axis: p(0, 1)), cloth = Coat(0xD9502F, 0xF0A23A, .balloon, shine: 0.16)
        func joint(_ y: Float) -> Joint { Joint(turn: spin, place: p(0, y)) }
        body.blob(joint(0.72), SIMD3(0.300, 0.310, 0.300), cloth, blend: 0.02)
        body.cone(joint(0.475), bottom: 0.075, top: 0.262, half: 0.150, round: 0.010, cloth, blend: 0.05)
        body.cone(joint(0.318), bottom: 0.078, top: 0.080, half: 0.016, round: 0.004, Coat(0x8E3A22))
        body.box(Joint(turn: spin, place: p(0, 0.065)), SIMD3(0.070, 0.058, 0.070), round: 0.018, Coat(0xB98148, 0x8A5A30, fur: 0.003))
        body.box(Joint(turn: spin, place: p(0, 0.125)), SIMD3(0.078, 0.012, 0.078), round: 0.010, Coat(0x7A4B28))
        for (x, z) in [(-1, -1), (-1, 1), (1, -1), (1, 1)] as [(Float, Float)] { body.limb(spin.act(p(x * 0.064, 0.125, z * 0.064)), 0.0045, spin.act(p(x * 0.052, 0.310, z * 0.052)), 0.0045, Coat(0x5A4030), blend: 0) }
        return body
    }
}
