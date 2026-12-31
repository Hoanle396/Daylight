import CoreGraphics
import simd

/// Builds a cat, a squirrel or a fox around a pose.
enum Quadruped {
    /// Measurements that make one animal different from another, in units.
    private struct Build {
        var chest: Float, waist: Float, hips: Float, width: Float
        var thigh: Float, shin: Float, foot: Float, upperArm: Float, foreArm: Float
        var legs: Float
        var coat: Coat, under: Coat, sock: Coat, tail: Coat, tailTip: Coat
        var tailRadius: (Float) -> Float
    }

    /// The colors of a cat: its coat, what is under it, and its face.
    private struct Fur { var coat: Coat, under: Coat, sock: Coat, tail: Coat, tailTip: Coat, mask: Coat, muzzle: Coat, ear: Coat, inner: UInt32, iris: UInt32, nose: UInt32 }

    private static func fur(_ coat: CatCoat) -> Fur {
        func hair(_ back: UInt32, _ belly: UInt32? = nil, _ pattern: Coat.Pattern = .plain, _ strength: Float = 1, _ length: Float = 0.010) -> Coat { Coat(back, belly, pattern, strength: strength, fur: length) }
        switch coat {
        case .calico:
            return Fur(coat: hair(0xFFF9F0, 0xFFFDF8, .calico, 0.30), under: hair(0xFFFCF6), sock: hair(0xFFFCF6), tail: hair(0xFFF6EA, 0xFFF9F0, .calico, 1.9, 0.015), tailTip: hair(0x3A2C26, nil, .plain, 1, 0.015),
                       mask: hair(0xFFF9F0, 0xFFFDF8), muzzle: hair(0xFFFDF8), ear: hair(0xDE8436), inner: 0xF6BBAC, iris: 0x8DB255, nose: 0xF08F8A)
        case .siamese:
            return Fur(coat: hair(0xE9D6BC, 0xFAF1E2), under: hair(0xF8EEDF), sock: hair(0x5A4034), tail: hair(0x6A4C3D, 0x7D5C4A, .plain, 1, 0.013), tailTip: hair(0x4A342B, nil, .plain, 1, 0.013),
                       mask: hair(0xD9C0A2, 0x8A6A55), muzzle: hair(0x5E4437), ear: hair(0x533A30), inner: 0x9A7567, iris: 0x4FA3E0, nose: 0x4A322A)
        case .snow:
            return Fur(coat: hair(0xFBF8F4, 0xFFFFFF, .plain, 1, 0.013), under: hair(0xFFFFFF, nil, .plain, 1, 0.014), sock: hair(0xFFFFFF), tail: hair(0xFAF6F1, 0xFFFFFF, .plain, 1, 0.022), tailTip: hair(0xFFFFFF, nil, .plain, 1, 0.022),
                       mask: hair(0xFCF9F5, 0xFFFFFF), muzzle: hair(0xFFFFFF), ear: hair(0xFBF6F1), inner: 0xF8BDB4, iris: 0x4FA8DE, nose: 0xF29C98)
        case .ginger:
            return Fur(coat: hair(0xD98238, 0xFFF1DE, .tabby, 0.62), under: hair(0xFFF8EE), sock: hair(0xFFF8EE), tail: hair(0xD47C33, 0xEBA967, .tabby, 0.68, 0.015), tailTip: hair(0xFFF3E4, nil, .plain, 1, 0.015),
                       mask: hair(0xD98238, 0xFFF1DE, .tabby, 0.62), muzzle: hair(0xFFFAF2), ear: hair(0xCF7830), inner: 0xF2B5A2, iris: 0x78A840, nose: 0xEE8E88)
        case .blue:
            return Fur(coat: hair(0x7C8798, 0x99A3B2, .plain, 1, 0.012), under: hair(0x98A2B1, nil, .plain, 1, 0.012), sock: hair(0x818C9D), tail: hair(0x768193, 0x8D98A8, .plain, 1, 0.016), tailTip: hair(0x6F7A8C, nil, .plain, 1, 0.016),
                       mask: hair(0x7C8798, 0x99A3B2), muzzle: hair(0x9CA6B4), ear: hair(0x6F7A8B), inner: 0xB59C9C, iris: 0xE59A2C, nose: 0x5E6674)
        case .tuxedo:
            return Fur(coat: hair(0x2E2A2C, 0x3A3538, .plain, 1, 0.010), under: hair(0xFFFDF9, nil, .plain, 1, 0.012), sock: hair(0xFFFDF9), tail: hair(0x2B2729, 0x363134, .plain, 1, 0.014), tailTip: hair(0x2B2729, nil, .plain, 1, 0.014),
                       mask: hair(0x2E2A2C, 0x3A3538), muzzle: hair(0xFFFDF9), ear: hair(0x2B2729), inner: 0xC98F8A, iris: 0xA8C832, nose: 0xE58E8A)
        }
    }

    private static func build(_ species: Species) -> Build {
        switch species.kind {
        case .cat:
            let fur = fur(species.coat)
            return Build(chest: 0.090, waist: 0.082, hips: 0.082, width: 0.046, thigh: 0.130, shin: 0.125, foot: 0.080, upperArm: 0.125, foreArm: 0.130, legs: 1.08,
                         coat: fur.coat, under: fur.under, sock: fur.sock, tail: fur.tail, tailTip: fur.tailTip, tailRadius: { 0.029 - 0.004 * $0 })
        case .squirrel:
            return Build(chest: 0.074, waist: 0.080, hips: 0.092, width: 0.042, thigh: 0.120, shin: 0.105, foot: 0.080, upperArm: 0.095, foreArm: 0.100, legs: 0.82,
                  coat: Coat(0x8C4B26, 0xF3E3CC, fur: 0.010), under: Coat(0xFAF1E2, fur: 0.010), sock: Coat(0x8A4B27, fur: 0.005),
                  tail: Coat(0x8F4C26, 0xB87440, fur: 0.034), tailTip: Coat(0xC08A58, fur: 0.038), tailRadius: { 0.030 + 0.050 * sin(min(1, $0 * 1.05) * .pi * 0.92) })
        case .fox:
            return Build(chest: 0.074, waist: 0.064, hips: 0.068, width: 0.040, thigh: 0.140, shin: 0.140, foot: 0.095, upperArm: 0.135, foreArm: 0.145, legs: 0.86,
                  coat: Coat(0xC79A66, 0xF6E9D4, fur: 0.012), under: Coat(0xFBF3E6, fur: 0.012), sock: Coat(0xEBD0A6, fur: 0.005),
                  tail: Coat(0xBE8F5A, 0xE2C194, fur: 0.024), tailTip: Coat(0x3B2A20, fur: 0.022), tailRadius: { 0.026 + 0.034 * sin(min(1, $0 * 1.02) * .pi * 0.95) })
        }
    }

    static func sculpture(_ species: Species, _ pose: CritterPose) -> Sculpture {
        let s = pose.stance, b = build(species)
        var body = Sculpture()
        func side(_ p: CGPoint, _ z: Float = 0) -> SIMD3<Float> { SIMD3(Float(p.x), Float(-p.y), z) }
        let hip = side(s.hip), chest = side(s.shoulder), arch = Float(s.arch)
        // Sitting folds the back into a curve and lets the belly settle.
        let upright = min(max((chest.y - hip.y - 0.06) / 0.14, 0), 1)
        let waist = simd_mix(hip, chest, SIMD3(repeating: 0.50)) + SIMD3(-0.030 * upright, arch - 0.004, 0)

        // Tail first, so the body closes over its root.
        let base = hip + SIMD3(-b.hips * 0.72, 0.020 * (1 - upright) - 0.030 * upright, 0), bends = [base, base + side(s.tail.0), base + side(s.tail.1), base + side(s.tail.2)]
        let count = 8, spine = (0...count).map { step -> SIMD3<Float> in
            let t = Float(step) / Float(count), u = 1 - t
            var point = bends[0] * (u * u * u) + bends[1] * (3 * u * u * t) + bends[2] * (3 * u * t * t) + bends[3] * (t * t * t)
            // Never through the ground.
            point.y = max(point.y, b.tailRadius(t) * 0.9)
            // Resting, it comes round toward the viewer.
            point.z += 0.10 * upright * t
            return point
        }
        body.chain(Array(spine[0...6]), b.tail, blend: 0.022) { b.tailRadius($0 * 0.75) }
        body.chain(Array(spine[6...8]), b.tailTip, blend: 0.030) { b.tailRadius(0.75 + $0 * 0.25) }

        body.limb(hip, b.hips, waist, b.waist, b.coat, blend: 0.05)
        body.limb(waist, b.waist, chest, b.chest, b.coat, blend: 0.05, phase: simd_distance(hip, waist))

        for (index, z) in [b.width, -b.width].enumerated() {
            // Hind leg: thigh forward, shin back, and a long foot off the ground at the heel.
            let toe = side(index == 0 ? s.hind.0 : s.hind.1, z * 1.12), joint = hip + SIMD3(0.012, -0.012, z)
            let folded = min(max((0.25 - hip.y) / 0.10, 0), 1), extended = min(max((toe.x - joint.x + 0.16) / -0.14, 0), 1)
            let heel = toe + simd_normalize(simd_mix(simd_mix(SIMD3(-0.42, 1, 0), SIMD3(-1, 0.20, 0), SIMD3(repeating: folded)), SIMD3(0.75, 0.75, 0), SIMD3(repeating: extended * (1 - folded)))) * b.foot
            var knee = middle(from: joint, to: heel, b.thigh, b.shin, elbow: false)
            knee.y = max(knee.y, 0.045)
            body.limb(joint, b.hips * 0.86, knee, 0.043 * b.legs, b.coat, blend: 0.045, phase: 0.02)
            body.limb(knee, 0.041 * b.legs, heel, 0.021 * b.legs, b.coat, blend: 0.018, phase: 0.10)
            body.limb(heel, 0.020 * b.legs, toe + SIMD3(0, 0.020, 0), 0.020 * b.legs, b.sock, blend: 0.014)
            body.limb(toe + SIMD3(0.004, 0.018, 0), 0.021 * b.legs, toe + SIMD3(0.032, 0.015, 0), 0.018 * b.legs, b.sock, blend: 0.012)
            // Foreleg: elbow back, against the ribs.
            let paw = side(index == 0 ? s.fore.0 : s.fore.1, z * 0.95), shoulder = chest + SIMD3(0.018, -0.018, z * 0.92)
            let wrist = paw + SIMD3(-0.004, 0.032, 0)
            var elbow = middle(from: shoulder, to: wrist, b.upperArm, b.foreArm, elbow: true)
            elbow.y = max(elbow.y, 0.034)
            body.limb(shoulder, 0.050 * b.legs, elbow, 0.031 * b.legs, b.coat, blend: 0.035, phase: 0.03)
            body.limb(elbow, 0.030 * b.legs, wrist, 0.020 * b.legs, b.coat, blend: 0.016, phase: 0.12)
            body.limb(wrist, 0.020 * b.legs, paw + SIMD3(0.026, 0.015, 0), 0.019 * b.legs, b.sock, blend: 0.012)
        }

        let skull = Joint.at(chest + side(s.head), yaw: -0.52 + 0.55 * Float(pose.look), pitch: Float(-s.headTilt) - 0.06, roll: 0)
        // Neck and bib.
        body.limb(chest + SIMD3(0.012, 0.030, 0), b.chest * 0.80, skull(-0.030, -0.018), species.kind == .cat ? 0.062 : 0.046, b.coat, blend: 0.045, phase: 0.05)
        body.limb(chest + SIMD3(0.052, -0.020, 0), b.chest * 0.52, skull(0.004, -0.050), 0.034, b.under, blend: 0.030)
        head(species, skull, b, eyes: Float(pose.eyes), into: &body)
        if pose.holdsTreat > 0.5 {
            let nut = skull(0.104, -0.046)
            body.blob(.at(nut, pitch: 0.4), SIMD3(0.024, 0.026, 0.024), Coat(0xB8793E, shine: 0.25), blend: 0)
            body.blob(.at(nut + SIMD3(0, 0.020, 0), pitch: 0.4), SIMD3(0.029, 0.013, 0.029), Coat(0x6E4526), blend: 0)
        }
        return body
    }

    private static func head(_ species: Species, _ skull: Joint, _ b: Build, eyes: Float, into body: inout Sculpture) {
        func ball(_ x: Float, _ y: Float, _ z: Float, _ r: SIMD3<Float>, _ coat: Coat, blend: Float = 0.02, yaw: Float = 0, pitch: Float = 0) {
            body.blob(skull.then(.at(SIMD3(x, y, z), yaw: yaw, pitch: pitch)), r, coat, blend: blend)
        }
        let dark = Coat(0x120C09, shine: 1.0), white = Coat(0xFBF8F2, fur: 0.005)
        switch species.kind {
        case .cat:
            let fur = fur(species.coat)
            // A young face: round, wide between the eyes, short in the muzzle.
            ball(0, 0.008, 0, SIMD3(0.088, 0.080, 0.088), fur.mask, blend: 0.03)
            if species.coat == .calico {
                // One side of the forehead ginger, the other black, with a white blaze between.
                ball(-0.004, 0.036, 0.050, SIMD3(0.066, 0.056, 0.042), Coat(0xDE8436, fur: 0.008), blend: 0.006)
                ball(-0.012, 0.038, -0.050, SIMD3(0.064, 0.054, 0.042), Coat(0x3A2C26, fur: 0.008), blend: 0.006)
            }
            for z in [-1, 1] as [Float] {
                ball(0.024, -0.024, z * 0.044, SIMD3(0.050, 0.040, 0.042), species.coat == .tuxedo ? fur.mask : fur.muzzle, blend: 0.028)
                let ear = skull.then(.at(SIMD3(-0.012, 0.092, z * 0.056), yaw: z * -0.45, pitch: 0.10, roll: z * 0.30))
                body.blob(ear, SIMD3(0.016, 0.048, 0.034), z > 0 || species.coat != .calico ? fur.ear : Coat(0x3A2C26, fur: 0.008), blend: 0.018)
                body.limb(ear(0, 0.020, 0), 0.016, ear(0, 0.056, z * 0.004), 0.005, z > 0 || species.coat != .calico ? fur.ear : Coat(0x3A2C26, fur: 0.008), blend: 0.010)
                body.blob(ear.then(.at(SIMD3(0.011, -0.002, 0))), SIMD3(0.010, 0.036, 0.021), Coat(fur.inner, fur: 0.004), blend: 0.004)
                ball(0.076, -0.030, z * 0.015, SIMD3(0.024, 0.019, 0.021), fur.muzzle, blend: 0.012)
                eye(at: SIMD3(0.0625, 0.016, z * 0.0415), 0.0190, iris: fur.iris, lid: fur.mask, z, eyes, skull, dark, into: &body)
            }
            ball(0.064, -0.048, 0, SIMD3(0.024, 0.014, 0.020), fur.muzzle, blend: 0.014)
            ball(0.060, 0.006, 0, SIMD3(0.036, 0.022, 0.012), species.coat == .blue ? fur.mask : fur.muzzle, blend: 0.014)
            ball(0.0985, -0.016, 0, SIMD3(0.007, 0.0065, 0.010), Coat(fur.nose, shine: 0.35), blend: 0.003)
        case .squirrel:
            ball(0, 0, 0, SIMD3(0.070, 0.054, 0.052), b.coat, blend: 0.03)
            for z in [-1, 1] as [Float] {
                ball(0.026, -0.020, z * 0.024, SIMD3(0.036, 0.025, 0.026), b.under, blend: 0.022)
                body.limb(skull(-0.022, 0.036, z * 0.030), 0.018, skull(-0.034, 0.080, z * 0.036), 0.005, Coat(0x7C4020, fur: 0.012), blend: 0.012)
                eye(at: SIMD3(0.030, 0.012, z * 0.041), 0.0150, iris: 0x1C120C, lid: b.under, z, eyes, skull, dark, into: &body)
            }
            ball(0.062, -0.010, 0, SIMD3(0.030, 0.022, 0.022), b.coat, blend: 0.020)
            ball(0.060, -0.024, 0, SIMD3(0.024, 0.014, 0.017), white, blend: 0.012)
            ball(0.092, -0.008, 0, SIMD3(0.006, 0.006, 0.007), Coat(0x3A2420, shine: 0.4), blend: 0.002)
        case .fox:
            ball(0, 0, 0, SIMD3(0.060, 0.052, 0.056), b.coat, blend: 0.03)
            for z in [-1, 1] as [Float] {
                ball(0.020, -0.018, z * 0.032, SIMD3(0.040, 0.026, 0.026), b.under, blend: 0.022)
                // Ears as long as the head, thin, and open to the front.
                let ear = skull.then(.at(SIMD3(-0.022, 0.098, z * 0.058), yaw: z * -0.35, pitch: 0.16, roll: z * 0.40))
                body.blob(ear, SIMD3(0.014, 0.076, 0.034), Coat(0xD3A067, fur: 0.006), blend: 0.016)
                body.blob(ear.then(.at(SIMD3(0.010, -0.004, 0))), SIMD3(0.008, 0.060, 0.022), Coat(0xF3D9C6, fur: 0.004), blend: 0.004)
                eye(at: SIMD3(0.044, 0.010, z * 0.030), 0.0145, iris: 0x2A1810, lid: b.coat, z, eyes, skull, dark, into: &body)
            }
            body.limb(skull(0.036, -0.012), 0.026, skull(0.098, -0.022), 0.011, b.coat, blend: 0.018)
            body.limb(skull(0.034, -0.026), 0.022, skull(0.090, -0.030), 0.009, white, blend: 0.010)
            ball(0.110, -0.018, 0, SIMD3(0.008, 0.007, 0.008), Coat(0x1C1310, shine: 0.7), blend: 0.002)
        }
    }

    /// An eye, its pupil, and a lid that comes down over both.
    private static func eye(at place: SIMD3<Float>, _ radius: Float, iris: UInt32, lid: Coat, _ z: Float, _ open: Float, _ skull: Joint, _ dark: Coat, into body: inout Sculpture) {
        let out = simd_normalize(SIMD3<Float>(0.80, 0.02, z * 0.60))
        if open > 0.25 {
            body.blob(.at(skull(place)), SIMD3(repeating: radius * 1.13), Coat(0x3A2417), blend: 0)
            body.blob(.at(skull(place + out * radius * 0.16)), SIMD3(repeating: radius), Coat(iris, shine: 0.9), blend: 0)
            body.blob(.at(skull(place + out * radius * 0.62)), SIMD3(repeating: radius * 0.62), dark, blend: 0)
        } else {
            body.blob(.at(skull(place)), SIMD3(repeating: radius * 1.10), lid, blend: 0.006)
            body.limb(skull(place + out * radius * 0.92 + SIMD3(0.006, -0.002, -z * 0.008)), 0.0036, skull(place + out * radius * 0.86 + SIMD3(-0.008, 0.000, z * 0.010)), 0.0030, Coat(0x3A2A22), blend: 0)
        }
    }
}
