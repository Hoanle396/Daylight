// Renders the landscapes that ship with Daylight.
//   swiftc -O render.swift -o render && ./render <scene> <width> <height> <samples> <output.png> [mask]
import CoreGraphics
import Foundation
import ImageIO
import Metal

let arguments = CommandLine.arguments
let names = ["ridgeline", "shallows", "dune", "canopy", "citrus", "windowlight"]
guard arguments.count > 5, let scene = names.firstIndex(of: arguments[1]), let width = Int(arguments[2]), let height = Int(arguments[3]), let samples = Int(arguments[4]) else { fatalError("scene width height samples output [mask]") }
struct View { var size, tile: SIMD2<Float>; var scene, samples, mask, sample: Int32 }

let device = MTLCreateSystemDefaultDevice()!, queue = device.makeCommandQueue()!
let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let source = try ["Outdoors", "Closeups", "Picture"].map { try String(contentsOf: folder.appendingPathComponent("\($0).metal"), encoding: .utf8) }.joined()
let library: any MTLLibrary
do { library = try device.makeLibrary(source: source, options: nil) } catch {
    print("\(error)".split(separator: "\n").filter { $0.contains("error:") }.prefix(12).joined(separator: "\n")); exit(1)
}
let description = MTLRenderPipelineDescriptor()
description.vertexFunction = library.makeFunction(name: "corner")
description.fragmentFunction = library.makeFunction(name: "landscape")
description.colorAttachments[0].pixelFormat = .rgba16Unorm
let pipeline = try device.makeRenderPipelineState(descriptor: description)
var picture = [UInt8](repeating: 255, count: width * height * 4)
// In small pieces and one sample at a time, with a breath between them, so that the graphics
// processor is never held up for long and the screen keeps moving.
let side = 64, texture: any MTLTexture = {
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Unorm, width: side, height: side, mipmapped: false)
    d.usage = .renderTarget; d.storageMode = .shared
    return device.makeTexture(descriptor: d)!
}()
let begun = Date(), passes = samples * samples
var slowest = 0.0, slowestAt = ""
for y in stride(from: 0, to: height, by: side) { for x in stride(from: 0, to: width, by: side) {
    var sum = [Float](repeating: 0, count: side * side * 4), piece = [UInt16](repeating: 0, count: side * side * 4)
    for sample in 0..<passes {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture; pass.colorAttachments[0].loadAction = .dontCare; pass.colorAttachments[0].storeAction = .store
        var view = View(size: SIMD2(Float(width), Float(height)), tile: SIMD2(Float(x), Float(y)), scene: Int32(scene), samples: Int32(samples), mask: arguments.count > 6 ? 1 : 0, sample: Int32(sample))
        let commands = queue.makeCommandBuffer()!, encoder = commands.makeRenderCommandEncoder(descriptor: pass)!
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&view, length: MemoryLayout<View>.stride, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding(); commands.commit(); commands.waitUntilCompleted()
        // Stop at the first sign of trouble. Pressing on would only disturb whatever else is drawing.
        if let error = commands.error { fatalError("piece \(x),\(y): \(error)") }
        let took = commands.gpuEndTime - commands.gpuStartTime
        if took > slowest { slowest = took; slowestAt = "\(x),\(y)" }
        if took > 0.02 { usleep(4000) }
        piece.withUnsafeMutableBytes { texture.getBytes($0.baseAddress!, bytesPerRow: side * 8, from: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0) }
        for i in sum.indices { sum[i] += Float(piece[i]) }
    }
    for row in 0..<min(side, height - y) { for column in 0..<min(side, width - x) {
        // A trace of noise, so wide gradients don't show bands.
        let from = (row * side + column) * 4, to = ((y + row) * width + x + column) * 4, noise = Float.random(in: -0.5...0.5)
        for c in 0..<3 { picture[to + c] = UInt8(min(255, max(0, (sum[from + c] / Float(passes) / 257 + noise).rounded()))) }
    } }
} }
let context = CGContext(data: &picture, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: arguments[5]) as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
CGImageDestinationFinalize(destination)
print(arguments[1], String(format: "%.1fs, slowest piece %.0f ms at %@", Date().timeIntervalSince(begun), slowest * 1000, slowestAt))
