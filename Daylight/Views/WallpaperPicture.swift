import SwiftUI

/// A picture of a wallpaper. One that has been drawn before shows at once.
struct WallpaperPicture: View {
    nonisolated struct Request: Hashable, Sendable {
        var wallpaper: Wallpaper
        var foregroundOnly = false
        /// In pixels.
        var width: Int
        var height: Int
    }

    let request: Request
    let size: CGSize
    @State private var loaded: (request: Request, image: CGImage)?

    init(wallpaper: Wallpaper, size: CGSize, pixels: CGSize, foregroundOnly: Bool = false) {
        request = Request(wallpaper: wallpaper, foregroundOnly: foregroundOnly, width: Int(pixels.width), height: Int(pixels.height))
        self.size = size
    }

    var body: some View {
        let image = loaded?.request == request ? loaded?.image : Self.cache.object(forKey: Key(request))
        ZStack {
            if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() }
            else if !request.foregroundOnly { Rectangle().fill(.quaternary) }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .task(id: request) {
            let image = await Self.image(for: request)
            if !Task.isCancelled { loaded = image.map { (request, $0) } }
        }
    }

    // MARK: Drawing ahead

    nonisolated private final class Key: NSObject {
        let request: Request
        init(_ request: Request) { self.request = request }
        override var hash: Int { request.hashValue }
        override func isEqual(_ other: Any?) -> Bool { (other as? Key)?.request == request }
    }

    private static let cache: NSCache<Key, CGImage> = {
        let cache = NSCache<Key, CGImage>()
        cache.totalCostLimit = 160 << 20
        return cache
    }()

    @discardableResult static func image(for request: Request) async -> CGImage? {
        if let image = cache.object(forKey: Key(request)) { return image }
        guard let image = await WallpaperFile.picture(of: request.wallpaper, foregroundOnly: request.foregroundOnly, size: CGSize(width: request.width, height: request.height))
        else { return nil }
        cache.setObject(image, forKey: Key(request), cost: image.bytesPerRow * image.height)
        return image
    }

    /// Draws everything a scene needs, so it can appear in one piece.
    static func prepare(_ wallpaper: Wallpaper, pixels: CGSize) async {
        await image(for: Request(wallpaper: wallpaper, width: Int(pixels.width), height: Int(pixels.height)))
        if case .art(let art) = wallpaper, art.hasForeground {
            await image(for: Request(wallpaper: wallpaper, foregroundOnly: true, width: Int(pixels.width), height: Int(pixels.height)))
        }
    }
}
