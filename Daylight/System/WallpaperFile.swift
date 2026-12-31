import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Wallpapers on disk, and pictures of them for the interface.
nonisolated enum WallpaperFile {
    /// Raise this when the artwork changes, so old renders aren't reused.
    private static let version = 3

    /// A file for the desktop, named after the picture it takes the place of.
    @concurrent static func url(for wallpaper: Wallpaper, pixels: CGSize, replacing key: String, in folder: URL) async throws -> URL {
        let base = try original(for: wallpaper, pixels: pixels, in: folder)
        let url = folder.appending(path: "\(base.deletingPathExtension().lastPathComponent)~\(key).\(base.pathExtension)")
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // A second name for the same file, so it takes no more room.
            do { try FileManager.default.linkItem(at: base, to: url) } catch { try FileManager.default.copyItem(at: base, to: url) }
        }
        return url
    }

    /// The key in the name of a picture Daylight put up, or nil for any other picture.
    static func replacedKey(in url: URL, folder: URL) -> String? {
        guard url.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path else { return nil }
        let parts = url.deletingPathExtension().lastPathComponent.split(separator: "~")
        return parts.count == 2 ? String(parts[1]) : nil
    }

    private static func original(for wallpaper: Wallpaper, pixels: CGSize, in folder: URL) throws -> URL {
        switch wallpaper {
        case .file(let url):
            guard FileManager.default.fileExists(atPath: url.path) else {
                throw MacProblem.other("The wallpaper image “\(url.lastPathComponent)” is no longer there. Choose another one.")
            }
            return url
        case .art(let art):
            let url = folder.appending(path: "\(art.rawValue)-\(Int(pixels.width))x\(Int(pixels.height))-v\(version).jpg")
            if FileManager.default.fileExists(atPath: url.path) { return url }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let data = NSMutableData()
            guard let image = art.render(width: Int(pixels.width), height: Int(pixels.height)),
                  let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
            else { throw MacProblem.other("The wallpaper couldn’t be drawn.") }
            CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
            guard CGImageDestinationFinalize(destination) else { throw MacProblem.other("The wallpaper couldn’t be drawn.") }
            try data.write(to: url, options: .atomic)
            return url
        }
    }

    @concurrent static func picture(of wallpaper: Wallpaper, foregroundOnly: Bool, size: CGSize) async -> CGImage? {
        let width = Int(size.width), height = Int(size.height)
        switch wallpaper {
        case .art(let art): return foregroundOnly ? art.renderForeground(width: width, height: height) : art.render(width: width, height: height)
        case .file(let url):
            guard !foregroundOnly, let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            return CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: max(width, height),
            ] as CFDictionary)
        }
    }
}
