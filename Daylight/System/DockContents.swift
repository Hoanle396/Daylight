import AppKit
import Observation

/// What is in this Mac's Dock: the same apps and folders, in the same order.
struct DockContents: Equatable {
    struct Item: Identifiable, Hashable {
        enum Kind { case app, folder, trash }
        var kind: Kind
        var url: URL
        var isRunning = false
        var id: String { url.path }
        var name: String {
            kind == .trash ? String(localized: "Trash") : FileManager.default.displayName(atPath: url.path).replacing(/\.app$/, with: "")
        }
    }
    var items: [Item]

    static func current() -> DockContents {
        func urls(_ key: String) -> [URL] {
            let tiles = CFPreferencesCopyAppValue(key as CFString, "com.apple.dock" as CFString) as? [[String: Any]] ?? []
            return tiles.compactMap { tile in
                let file = (tile["tile-data"] as? [String: Any])?["file-data"] as? [String: Any]
                guard let string = file?["_CFURLString"] as? String, let url = URL(string: string) else { return nil }
                let place = url.isFileURL ? url : URL(filePath: string)
                return FileManager.default.fileExists(atPath: place.path) ? place : nil
            }
        }
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.bundleURL)
        let runningPaths = Set(running.map(\.path))
        var seen: Set<String> = []
        let apps = ([URL(filePath: "/System/Library/CoreServices/Finder.app")] + urls("persistent-apps") + running).filter { seen.insert($0.path).inserted }
        return DockContents(
            items: apps.map { Item(kind: .app, url: $0, isRunning: runningPaths.contains($0.path)) }
                + urls("persistent-others").map { Item(kind: .folder, url: $0) }
                + [Item(kind: .trash, url: .homeDirectory.appending(path: ".Trash"))])
    }
}

/// An app's icon in its own colors, and as a cream drawing with nothing behind it.
struct DockIcon {
    var original: CGImage
    var drawing: CGImage
}

/// Every icon drawn so far. Views read it directly, so an icon that is ready shows at once.
@Observable
final class IconStore {
    static let shared = IconStore()
    private var icons: [String: DockIcon] = [:]

    func icon(for item: DockContents.Item) -> DockIcon? { icons[item.id] }

    func prepare(_ items: [DockContents.Item]) async {
        let missing = items.filter { $0.kind == .app && icons[$0.id] == nil }.map(\.id)
        guard !missing.isEmpty else { return }
        async let originals = IconSheet.draw(missing, style: "RegularLight")
        // In this style macOS reduces every icon to light artwork on a plain dark tile.
        async let plain = IconSheet.draw(missing, style: "ClearDark")
        let (color, clear) = await (originals, plain)
        icons.merge(await IconSheet.drawings(from: clear).compactMapValues { $0 }.reduce(into: [:]) { result, pair in
            if let original = color[pair.key] { result[pair.key] = DockIcon(original: original, drawing: pair.value) }
        }) { $1 }
    }
}

/// Draws app icons in a system icon style other than the current one.
///
/// macOS settles on one icon style per process, the first time an icon is drawn. So
/// Daylight runs a second copy of itself with the wanted style set, which draws the
/// icons side by side into one image and exits.
nonisolated enum IconSheet {
    private static let flag = "--draw-icons"
    private static let side = 256

    @concurrent static func draw(_ paths: [String], style: String) async -> [String: CGImage] {
        guard let executable = Bundle.main.executableURL else { return [:] }
        let process = Process(), output = Pipe()
        process.executableURL = executable
        process.arguments = ["-AppleIconAppearanceTheme", style, flag] + paths
        process.standardOutput = output
        do { try process.run() } catch { return [:] }
        guard let data = try? output.fileHandleForReading.readToEnd(), let source = CGImageSourceCreateWithData(data as CFData, nil),
              let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return [:] }
        // The artwork fills the middle 80% of an icon's canvas. The rest is margin.
        let margin = (Double(side) * 0.098).rounded(), art = Double(side) - margin * 2
        return Dictionary(uniqueKeysWithValues: paths.enumerated().compactMap { index, path in
            sheet.cropping(to: CGRect(x: Double(index * side) + margin, y: margin, width: art, height: art)).map { (path, $0) }
        })
    }

    @concurrent static func drawings(from icons: [String: CGImage]) async -> [String: CGImage?] { icons.mapValues(drawing) }

    /// Lifts the artwork off its tile: what stands out from the background becomes cream, the rest clear.
    /// A few apps come with a white tile and dark artwork, so it goes by contrast, not by brightness.
    static func drawing(of icon: CGImage) -> CGImage? {
        let width = icon.width, height = icon.height
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(icon, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let pixels = context.data?.bindMemory(to: UInt8.self, capacity: width * height * 4) else { return nil }
        func light(_ x: Int, _ y: Int) -> Double {
            let i = (y * width + x) * 4
            return (0.30 * Double(pixels[i]) + 0.59 * Double(pixels[i + 1]) + 0.11 * Double(pixels[i + 2])) / 255
        }
        // The background is whatever is most common just inside the edge.
        let inset = width / 14
        var edge: [Double] = []
        for step in stride(from: width / 4, to: width * 3 / 4, by: 2) {
            edge += [light(step, inset), light(step, height - 1 - inset), light(inset, step), light(width - 1 - inset, step)]
        }
        let background = edge.sorted()[edge.count / 2], isDark = background < 0.6
        func contrast(_ value: Double) -> Double { max(0, isDark ? value - background : background - value) }
        var levels: [Double] = []
        for y in stride(from: inset, to: height - inset, by: 3) { for x in stride(from: inset, to: width - inset, by: 3) { levels.append(contrast(light(x, y))) } }
        levels.sort()
        // The strongest few percent are full cream. The floor drops the tile's own shading.
        let full = max(0.12, levels[levels.count * 97 / 100]), floor = min(0.07, full * 0.3)
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4, alpha = Double(pixels[i + 3]) / 255
                let strength = min(1, max(0, (contrast(light(x, y)) - floor) / (full - floor))) * alpha
                pixels[i] = UInt8(255 * strength); pixels[i + 1] = UInt8(250 * strength); pixels[i + 2] = UInt8(240 * strength); pixels[i + 3] = UInt8(255 * strength)
            }
        }
        return context.makeImage()
    }

    /// The second copy's whole job. Returns false in a normal launch.
    @MainActor static func drawIfAsked() -> Bool {
        guard let start = CommandLine.arguments.firstIndex(of: flag) else { return false }
        let paths = CommandLine.arguments[(start + 1)...]
        guard !paths.isEmpty, let context = CGContext(
            data: nil, width: side * paths.count, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return true }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            for (index, path) in paths.enumerated() {
                NSWorkspace.shared.icon(forFile: path).draw(in: NSRect(x: index * side, y: 0, width: side, height: side))
            }
        }
        if let image = context.makeImage(), let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) {
            FileHandle.standardOutput.write(png)
        }
        return true
    }
}
