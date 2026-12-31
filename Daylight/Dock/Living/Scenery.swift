import SwiftUI
import simd

/// Pictures of what each Dock stands on, drawn once as solid things and then kept.
@Observable
final class Scenery {
    static let shared = Scenery()

    struct Request: Hashable {
        var style: DockStyle, layer: DockGround.Layer, count: Int, split: Int
        /// In pixels, so that the same Dock at two sizes gets two pictures.
        var tile: Int, fine: Int
    }

    private var pictures: [Request: CGImage] = [:]
    private var order: [Request] = []
    private(set) var slices: [CGImage?] = [nil, nil, nil, nil]

    static func request(_ geometry: DockGeometry, _ layer: DockGround.Layer, scale: CGFloat) -> Request {
        let fine = max(2, scale)
        return Request(style: geometry.style, layer: layer, count: geometry.count, split: geometry.split, tile: Int((geometry.tile * fine * 8).rounded()), fine: Int(fine))
    }

    func picture(_ request: Request) -> CGImage? { pictures[request] }

    /// Draws a Dock's ground, unless it has been already.
    func prepare(_ geometry: DockGeometry, scale: CGFloat) async {
        if geometry.style == .slices, slices[0] == nil { await cutSlices() }
        for layer in [DockGround.Layer.back, .front] {
            let request = Self.request(geometry, layer, scale: scale)
            guard pictures[request] == nil, let image = await draw(geometry, layer, fine: CGFloat(request.fine)) else { continue }
            pictures[request] = image
            order.append(request)
            // The last few are enough: the Dock, its preview at two sizes, and the small ones to choose from.
            if order.count > 28 { pictures[order.removeFirst()] = nil }
        }
    }

    private func draw(_ geometry: DockGeometry, _ layer: DockGround.Layer, fine: CGFloat) async -> CGImage? {
        guard let renderer = LivingRenderer.shared else { return nil }
        switch (geometry.style, layer) {
        case (.sill, .back): return await renderer.picture(of: [sill(geometry)], size: geometry.size, fine: fine)
        case (.vine, .back): return await renderer.picture(of: [vine(geometry)], size: geometry.size, fine: fine)
        case (.ridge, _), (.crest, .back): return await renderer.picture(land: hills(geometry, layer), tile: geometry.tile, size: geometry.size, fine: fine)
        default: return nil
        }
    }

    /// The whole Dock as one sculpture, measured in icons from its bottom left.
    private func whole(_ sculpture: Sculpture, _ geometry: DockGeometry, above: Float) -> Portrait {
        let size = geometry.size, tile = geometry.tile, half = CGSize(width: size.width / tile / 2, height: size.height / tile / 2)
        return Portrait(sculpture, from: Joint(turn: simd_quatf(angle: above, axis: SIMD3(1, 0, 0))), root: CGPoint(x: 0, y: size.height), unit: tile, middle: CGPoint(x: half.width, y: -half.height), half: half)
    }

    // MARK: Windowlight

    private func sill(_ geometry: DockGeometry) -> Portrait {
        var body = Sculpture()
        let width = Float(geometry.size.width / geometry.tile), above: Float = 0.27, top = 0.515 / cos(above)
        let wood = Coat(0xEBCFA2, 0xCFA873, .wood, shine: 0.10)
        body.box(.at(SIMD3(width / 2, top - 0.135, 0)), SIMD3(width / 2 - 0.06, 0.135, 0.40), round: 0.035, wood)
        // A terracotta pot, and an aloe that likes the sun.
        let pot = SIMD3<Float>(0.98, top, -0.02), clay = Coat(0xC8693F, 0xA9522E), rim = Coat(0xD5774B, 0xB25C36)
        body.cone(.at(pot + SIMD3(0, 0.20, 0)), bottom: 0.185, top: 0.250, half: 0.200, round: 0.020, clay)
        body.cone(.at(pot + SIMD3(0, 0.420, 0)), bottom: 0.285, top: 0.290, half: 0.055, round: 0.020, rim)
        body.cone(.at(pot + SIMD3(0, 0.468, 0)), bottom: 0.245, top: 0.245, half: 0.012, round: 0.004, Coat(0x4A3021))
        for index in 0..<13 {
            let t = Float(index) / 13, turn = Float(index) * 2.4, ring: Float = index < 5 ? 0 : 1, lean = 0.20 + 0.62 * ring + 0.10 * sin(turn * 3), length = 0.66 - 0.16 * ring + 0.06 * cos(turn * 2)
            let out = SIMD3<Float>(cos(turn), 0, sin(turn) * 0.8), root = pot + SIMD3(0, 0.46, 0) + out * 0.045
            let points = (0...4).map { step -> SIMD3<Float> in
                let s = Float(step) / 4
                return root + out * (lean * length * s * (0.55 + 0.65 * s)) + SIMD3(0, length * s * (1 - 0.28 * lean * s), 0)
            }
            body.chain(points, Coat(index.isMultiple(of: 2) ? 0x6F9A58 : 0x82AC67, 0x5A8348, shine: 0.18), blend: 0.004) { 0.062 * (1 - $0 * 0.86) * (1 - 0.15 * t) }
        }
        return whole(body, geometry, above: above)
    }

    // MARK: Canopy

    private func vine(_ geometry: DockGeometry) -> Portrait {
        var body = Sculpture(), random = SplitMix(9)
        let tile = geometry.tile, width = Float(geometry.size.width / tile)
        func stem(_ x: Float) -> SIMD3<Float> { SIMD3(x, Float((geometry.size.height - geometry.ground(at: CGFloat(x) * tile)) / tile), -0.16 + 0.05 * sin(x * 2.1)) }
        func pick(_ low: CGFloat, _ high: CGFloat) -> Float { Float(random.next(low, high)) }
        let bark = Coat(0x7A9A4A, 0x4F6B2C), greens: [(UInt32, UInt32)] = [(0x5EA23A, 0x3E7A28), (0x7DBB4A, 0x568F30), (0x4A8C34, 0x336A24), (0x9CCB5C, 0x6FA03C)]
        var points: [SIMD3<Float>] = [], x: Float = 0.42
        while x < width - 0.42 { points.append(stem(x)); x += 0.36 }
        body.chain(points, bark, blend: 0.010) { _ in 0.050 }
        for end in [points.first!, points.last!] {
            // Tendrils that have found nothing to hold yet.
            let side: Float = end.x < width / 2 ? -1 : 1
            let curl = (0...14).map { step -> SIMD3<Float> in let t = Float(step) / 14, turn = t * 6.6, r = 0.19 * (1 - 0.78 * t); return end + SIMD3(side * (0.10 + sin(turn) * r), 0.19 - cos(turn) * r, 0.02 * t) }
            body.chain([end] + curl, Coat(0x8DB552, 0x64893A), blend: 0.004) { 0.034 * (1 - 0.72 * $0) }
        }
        let count = Int(width / 0.52)
        for index in 0..<count {
            let root = stem(0.55 + (Float(index) + pick(0.1, 0.9)) * (width - 1.1) / Float(count)), up: Float = index.isMultiple(of: 2) ? 1 : -1, (light, dark) = greens[Int(random.next(0, 3.99))]
            let length = pick(0.24, 0.34), tilt = up * pick(0.75, 1.40), joint = Joint.at(root, yaw: pick(-0.5, 0.5), pitch: tilt, roll: pick(-0.7, 0.7))
            body.limb(root, 0.018, joint(0.10, 0), 0.012, bark, blend: 0.010)
            body.blob(joint.then(.at(SIMD3(0.08 + length, 0, 0), pitch: 0.06)), SIMD3(length, length * 0.44, 0.022), Coat(light, dark, .leaf, shine: 0.22), blend: 0.006)
        }
        // A few flowers, so that not everything is green.
        for index in 0..<max(1, Int(width / 5)) {
            let root = stem((Float(index) + pick(0.35, 0.65)) * width / Float(max(1, Int(width / 5)))) + SIMD3(0, 0.30, 0.02), face = Joint.at(root, yaw: pick(-0.5, 0.2), pitch: pick(-0.3, 0.3), roll: -0.35)
            body.limb(root + SIMD3(0, -0.30, -0.05), 0.014, root, 0.012, bark, blend: 0.004)
            for petal in 0..<5 {
                let turn = Float(petal) / 5 * 2 * .pi, spin = Joint(turn: simd_quatf(angle: turn, axis: SIMD3(0, 0, 1)))
                body.blob(face.then(spin).then(.at(SIMD3(0.075, 0, 0.012), yaw: -0.35)), SIMD3(0.072, 0.050, 0.014), Coat(0xF9A9BE, 0xE87E9C, shine: 0.10), blend: 0.004)
            }
            body.blob(face.then(.at(SIMD3(0, 0, 0.028))), SIMD3(0.030, 0.030, 0.022), Coat(0xF6C944, 0xD99A1E), blend: 0.004)
        }
        return whole(body, geometry, above: 0.12)
    }

    // MARK: Ridgeline and Dune

    private func hills(_ geometry: DockGeometry, _ layer: DockGround.Layer) -> Landscape {
        let tile = geometry.tile, width = geometry.size.width / tile, points = 600, isSand = geometry.style == .crest, tilt: Float = isSand ? 0.36 : 0.40
        /// A range that is seen to reach `top`, however far back it stands.
        func range(_ depth: Float, _ top: (CGFloat) -> CGFloat) -> [Float] {
            (0..<points).map { max(0, (Float(top(CGFloat($0) / CGFloat(points - 1) * width)) - depth * sin(tilt)) / cos(tilt)) }
        }
        func ground(_ x: CGFloat) -> CGFloat { (geometry.size.height - geometry.ground(at: x * tile)) / tile }
        func rise(_ x: CGFloat, over length: CGFloat) -> CGFloat { let t = min(1, max(0, min(x, width - x) / length)); return t * (2 - t) }
        if isSand {
            return Landscape(isSand: true, crests: [range(0) { ground($0) + 0.05 }, range(1.15) { (geometry.size.height - DockGround.farDune(at: $0 * tile, geometry)) / tile }], tilt: tilt, seed: 2)
        }
        if layer == .front { return Landscape(isSand: false, crests: [range(0) { rise($0, over: 1.9) * (0.68 + 0.07 * sin($0 / 1.9) + 0.05 * sin($0 / 0.77 + 1)) }], tilt: tilt, seed: 4) }
        return Landscape(isSand: false, crests: [
            range(0) { rise($0, over: 3.4) * (1.02 + 0.24 * sin($0 / 1.7 + 2.2) + 0.12 * sin($0 / 0.63)) },
            range(1.15) { rise($0, over: 3.4) * (1.62 + 0.30 * sin($0 / 2.3 + 0.6) + 0.17 * sin($0 / 0.81 + 1)) },
        ], tilt: tilt, seed: 9)
    }

    // MARK: Citrus

    private func cutSlices() async {
        guard let renderer = LivingRenderer.shared else { return }
        let kinds: [(rind: UInt32, pulp: UInt32)] = [(0xF58A1C, 0xF99A2E), (0xF6C21C, 0xF9DC52), (0xF2785E, 0xF4695E), (0x86AE26, 0xBBD94A)]
        for (index, kind) in kinds.enumerated() {
            var fruit = Sculpture()
            fruit.cone(Joint(turn: simd_quatf(angle: .pi / 2, axis: SIMD3(1, 0, 0))), bottom: 0.49, top: 0.49, half: 0.085, round: 0.055, Coat(kind.rind, kind.pulp, .citrus, shine: 0.75), phase: Float(index) * 0.7)
            let portrait = Portrait(fruit, from: Joint(), root: CGPoint(x: 80, y: 80), unit: 160, middle: .zero, half: CGSize(width: 0.5, height: 0.5))
            slices[index] = await renderer.picture(of: [portrait], size: CGSize(width: 160, height: 160), fine: 2)
        }
    }
}
