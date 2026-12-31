import CoreGraphics
import Foundation
import ImageIO

/// The scenes that ship with Daylight. They were modelled and rendered for it, by the
/// programs in the Scenes folder.
nonisolated enum WallpaperArt: String, Codable, CaseIterable, Sendable {
    case windowlight, shallows, ridgeline, citrus, canopy, dune

    /// The shape of the pictures. Screens of other shapes see the middle of them.
    static let aspect: CGFloat = 1.6

    /// Whether part of the scene stands in front of the clock.
    var hasForeground: Bool { self == .ridgeline || self == .dune }

    func render(width: Int, height: Int) -> CGImage? {
        guard let picture = Self.load(rawValue, covering: width, height), let context = Self.canvas(width, height, opaque: true) else { return nil }
        context.draw(picture, in: Self.frame(covering: width, height))
        return context.makeImage()
    }

    /// Only the part that stands in front of the clock, on a clear background.
    func renderForeground(width: Int, height: Int) -> CGImage? {
        guard hasForeground, let picture = render(width: width, height: height), let mask = Self.load("\(rawValue)-mask", covering: width, height),
              let context = Self.canvas(width, height, opaque: false),
              // White lets the scene through and black hides it, once it is a plain grey picture.
              let grey = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        grey.interpolationQuality = .high
        grey.draw(mask, in: Self.frame(covering: width, height))
        guard let cut = grey.makeImage() else { return nil }
        let all = CGRect(x: 0, y: 0, width: width, height: height)
        context.clip(to: all, mask: cut)
        context.draw(picture, in: all)
        return context.makeImage()
    }

    /// Where a place in the picture, from 0 to 1 and from the top left, comes out on a screen.
    static func place(_ x: CGFloat, _ y: CGFloat, on size: CGSize) -> CGPoint {
        let frame = frame(covering: size)
        return CGPoint(x: frame.minX + x * frame.width, y: frame.minY + y * frame.height)
    }

    private static func frame(covering width: Int, _ height: Int) -> CGRect { frame(covering: CGSize(width: width, height: height)) }

    private static func frame(covering size: CGSize) -> CGRect {
        let whole = size.width / size.height > aspect ? CGSize(width: size.width, height: size.width / aspect) : CGSize(width: size.height * aspect, height: size.height)
        return CGRect(x: (size.width - whole.width) / 2, y: (size.height - whole.height) / 2, width: whole.width, height: whole.height)
    }

    /// No larger than it is needed, which for a thumbnail saves nearly all the work.
    private static func load(_ name: String, covering width: Int, _ height: Int) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "heic"), let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let frame = frame(covering: width, height)
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: max(frame.width, frame.height).rounded(.up),
        ] as CFDictionary)
    }

    private static func canvas(_ width: Int, _ height: Int, opaque: Bool) -> CGContext? {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: (opaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue)
        context?.interpolationQuality = .high
        return context
    }
}
