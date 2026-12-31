import Metal
import QuartzCore
import simd

/// One animal, ready to be drawn.
struct Portrait {
    var shapes: [SoftShape]
    /// Where its own zero is, in Dock points.
    var root: CGPoint
    /// Points in one of its units.
    var unit: CGFloat
    /// The room it needs around its zero, in units, with up negative.
    var middle: CGPoint, half: CGSize
    var shadow: CGFloat = 0, shadowWidth: CGFloat = 0.3
    /// How far up the surface of the water is, for something that goes in and out of it.
    var water: CGFloat?

    init(_ sculpture: Sculpture, from view: Joint, root: CGPoint, unit: CGFloat, middle: CGPoint, half: CGSize) {
        shapes = sculpture.seen(from: view)
        (self.root, self.unit, self.middle, self.half) = (root, unit, middle, half)
    }
}

/// Ranges of hills, one behind another, to be drawn as solid ground.
struct Landscape {
    var isSand: Bool
    /// The tops of each range, evenly spaced from one end to the other, nearest range first. In icon sizes.
    var crests: [[Float]]
    /// How far down it is seen from.
    var tilt: Float
    var seed: Float
}

/// Draws solid things with Metal: the animals of one Dock together, and what they live on.
final class LivingRenderer {
    /// Nil on a Mac that can't, where the Dock simply has no animals.
    static let shared = LivingRenderer()

    /// The layout matches `Scene` in LivingShader.txt.
    private struct Scene { var frame, light, warm, sky, ground, place: SIMD4<Float> }

    let device: any MTLDevice
    private let queue: any MTLCommandQueue
    private let skin: any MTLRenderPipelineState, land: any MTLRenderPipelineState, sea: any MTLRenderPipelineState
    /// The layouts match `Land` and `Sea` in LivingShader.txt.
    private struct Land { var size, kind, light: SIMD4<Float> }
    private struct Sea { var size, when: SIMD4<Float> }

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let source = Bundle.main.url(forResource: "LivingShader", withExtension: "txt").flatMap({ try? String(contentsOf: $0, encoding: .utf8) }),
              let library = try? device.makeLibrary(source: source, options: nil) else { return nil }
        func pipeline(_ fragment: String) -> (any MTLRenderPipelineState)? {
            let description = MTLRenderPipelineDescriptor()
            description.vertexFunction = library.makeFunction(name: "livingCorner")
            description.fragmentFunction = library.makeFunction(name: fragment)
            let target = description.colorAttachments[0]!
            target.pixelFormat = .bgra8Unorm
            target.isBlendingEnabled = true
            target.sourceRGBBlendFactor = .one
            target.sourceAlphaBlendFactor = .one
            target.destinationRGBBlendFactor = .oneMinusSourceAlpha
            target.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: description)
        }
        guard let skin = pipeline("livingSkin"), let land = pipeline("livingLand"), let sea = pipeline("livingSea") else { return nil }
        (self.device, self.queue, self.skin, self.land, self.sea) = (device, queue, skin, land, sea)
    }

    /// `water` is how high the sea stands, in icon sizes, where there is one, and the time by its waves.
    func draw(_ portraits: [Portrait], on canvas: CAMetalLayer, water: (level: CGFloat, tile: CGFloat, time: Double)? = nil) {
        guard let drawable = canvas.nextDrawable(), let commands = queue.makeCommandBuffer(), let encoder = commands.makeRenderCommandEncoder(descriptor: Self.pass(onto: drawable.texture)) else { return }
        let size = CGSize(width: canvas.drawableSize.width / canvas.contentsScale, height: canvas.drawableSize.height / canvas.contentsScale)
        if let water { draw(water, size: size, with: encoder) }
        draw(portraits, fine: canvas.contentsScale, with: encoder)
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }

    /// A picture of things that don't move. `size` is in points.
    func picture(of portraits: [Portrait] = [], land landscape: Landscape? = nil, tile: CGFloat = 1, size: CGSize, fine: CGFloat) async -> CGImage? {
        let width = Int((size.width * fine).rounded()), height = Int((size.height * fine).rounded())
        let description = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        description.usage = .renderTarget
        description.storageMode = .shared
        guard width > 0, height > 0, let texture = device.makeTexture(descriptor: description), let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: Self.pass(onto: texture)) else { return nil }
        if let landscape { draw(landscape, tile: tile, size: size, with: encoder) }
        draw(portraits, fine: fine, with: encoder)
        encoder.endEncoding()
        await withCheckedContinuation { done in
            commands.addCompletedHandler { @Sendable _ in done.resume() }
            commands.commit()
        }
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), let pixels = context.data else { return nil }
        texture.getBytes(pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return context.makeImage()
    }

    private static func pass(onto texture: any MTLTexture) -> MTLRenderPassDescriptor {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.colorAttachments[0].storeAction = .store
        return pass
    }

    /// Sets up a drawing that covers everything, measured in icon sizes from the bottom left.
    private func cover(_ size: CGSize, tile: CGFloat, with encoder: any MTLRenderCommandEncoder) {
        let half = SIMD2(Float(size.width / tile / 2), Float(size.height / tile / 2))
        var scene = Scene(frame: SIMD4(half.x, half.y, half.x, half.y), light: .zero, warm: .zero, sky: .zero, ground: .zero, place: .zero)
        encoder.setVertexBytes(&scene, length: MemoryLayout<Scene>.stride, index: 1)
        encoder.setFragmentBytes(&scene, length: MemoryLayout<Scene>.stride, index: 1)
    }

    private func draw(_ landscape: Landscape, tile: CGFloat, size: CGSize, with encoder: any MTLRenderCommandEncoder) {
        let points = landscape.crests.first?.count ?? 0, crests = landscape.crests.flatMap(\.self)
        guard points > 1, let buffer = device.makeBuffer(bytes: crests, length: MemoryLayout<Float>.stride * crests.count) else { return }
        encoder.setRenderPipelineState(land)
        cover(size, tile: tile, with: encoder)
        var land = Land(size: SIMD4(Float(size.width / tile), Float(size.height / tile), landscape.tilt, Float(landscape.crests.count)), kind: SIMD4(landscape.isSand ? 1 : 0, Float(points), 0, landscape.seed),
                        light: landscape.isSand ? SIMD4(-0.80, 0.42, 0.34, 0) : SIMD4(-0.66, 0.52, 0.50, 0))
        encoder.setFragmentBytes(&land, length: MemoryLayout<Land>.stride, index: 2)
        encoder.setFragmentBuffer(buffer, offset: 0, index: 3)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
    }

    private func draw(_ water: (level: CGFloat, tile: CGFloat, time: Double), size: CGSize, with encoder: any MTLRenderCommandEncoder) {
        encoder.setRenderPipelineState(sea)
        cover(size, tile: water.tile, with: encoder)
        // Small enough numbers to stay exact, however long the Mac has been on.
        var sea = Sea(size: SIMD4(Float(size.width / water.tile), Float(size.height / water.tile), Float(water.level), 0), when: SIMD4(Float(water.time.truncatingRemainder(dividingBy: 7200)), 0, 0, 0))
        encoder.setFragmentBytes(&sea, length: MemoryLayout<Sea>.stride, index: 2)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
    }

    private func draw(_ portraits: [Portrait], fine: CGFloat, with encoder: any MTLRenderCommandEncoder) {
        let all = portraits.flatMap(\.shapes), stride = MemoryLayout<SoftShape>.stride
        guard !all.isEmpty, let buffer = device.makeBuffer(bytes: all, length: stride * all.count) else { return }
        encoder.setRenderPipelineState(skin)
        var first = 0
        for portrait in portraits {
            let half = CGSize(width: portrait.half.width * portrait.unit, height: portrait.half.height * portrait.unit)
            let center = CGPoint(x: portrait.root.x + portrait.middle.x * portrait.unit, y: portrait.root.y + portrait.middle.y * portrait.unit)
            encoder.setViewport(MTLViewport(originX: (center.x - half.width) * fine, originY: (center.y - half.height) * fine, width: half.width * 2 * fine, height: half.height * 2 * fine, znear: 0, zfar: 1))
            // Sun from the upper left, as in every scene.
            var scene = Scene(
                frame: SIMD4(Float(portrait.middle.x), Float(-portrait.middle.y), Float(portrait.half.width), Float(portrait.half.height)),
                light: SIMD4(-0.50, 0.75, 0.55, 2.1), warm: SIMD4(1, 0.93, 0.80, 0), sky: SIMD4(0.62, 0.66, 0.74, Float(portrait.shapes.count)),
                ground: SIMD4(0.34, 0.28, 0.23, Float(1 / (portrait.unit * fine))),
                place: SIMD4(Float(portrait.shadow), Float(portrait.shadowWidth), Float(portrait.water ?? 0), portrait.water == nil ? 0 : 1))
            encoder.setVertexBytes(&scene, length: MemoryLayout<Scene>.stride, index: 1)
            encoder.setFragmentBytes(&scene, length: MemoryLayout<Scene>.stride, index: 1)
            encoder.setFragmentBuffer(buffer, offset: first * stride, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            first += portrait.shapes.count
        }
    }
}
