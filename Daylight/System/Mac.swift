import AppKit
import CryptoKit

nonisolated enum MacProblem: Error, Equatable {
    case automationDenied
    case other(String)
}

/// The part of the macOS Dock that Daylight changes to make room for its own.
nonisolated struct SystemDock: Codable, Equatable, Sendable {
    enum Edge: String, Codable, Sendable { case left, bottom, right }
    var edge: Edge
    var hides: Bool

    /// Hidden at the side. It still appears if you push the pointer against that edge,
    /// so the macOS Dock is never out of reach.
    static let outOfTheWay = SystemDock(edge: .left, hides: true)
}

/// How a Mac looked at one moment, with enough detail to put it back.
nonisolated struct Snapshot: Codable, Sendable {
    var dock: SystemDock
    var appearance: Appearance
    var switchesAppearanceAutomatically: Bool
    var showsDesktopItems: Bool
}

/// A wallpaper as macOS had it, with its placement.
nonisolated struct Picture: Codable, Equatable, Sendable {
    var url: URL
    var scaling: UInt?
    var allowsClipping: Bool?
    var fill: [Double]?

    /// The same for the same picture, every time.
    var key: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let digest = SHA256.hash(data: (try? encoder.encode(self)) ?? Data(url.path.utf8))
        return digest.prefix(6).map { String(format: "%02x", $0) }.joined()
    }
}

/// Reads and changes the system settings a theme touches.
enum Mac {
    private static let dockDomain = "com.apple.dock" as CFString
    private static let windowDomain = "com.apple.WindowManager" as CFString

    // MARK: Reading

    static var dock: SystemDock {
        CFPreferencesAppSynchronize(dockDomain)
        return SystemDock { CFPreferencesCopyAppValue($0 as CFString, dockDomain) }
    }

    static var appearance: Appearance {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        return global("AppleInterfaceStyle") as? String == "Dark" ? .dark : .light
    }

    static var showsDesktopItems: Bool {
        CFPreferencesAppSynchronize(windowDomain)
        return !(CFPreferencesCopyAppValue("StandardHideDesktopIcons" as CFString, windowDomain) as? Bool ?? false)
    }

    static func snapshot() -> Snapshot {
        Snapshot(dock: dock, appearance: appearance, switchesAppearanceAutomatically: global("AppleInterfaceStyleSwitchesAutomatically") as? Bool ?? false,
                 showsDesktopItems: showsDesktopItems)
    }

    private static func picture(on screen: NSScreen) -> Picture? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        let options = NSWorkspace.shared.desktopImageOptions(for: screen) ?? [:]
        let fill = (options[.fillColor] as? NSColor)?.usingColorSpace(.sRGB)
        return Picture(url: url, scaling: (options[.imageScaling] as? NSNumber)?.uintValue, allowsClipping: options[.allowClipping] as? Bool,
                       fill: fill.map { [$0.redComponent, $0.greenComponent, $0.blueComponent].map(Double.init) })
    }

    // MARK: Changing

    static func apply(_ look: Look) async throws {
        try await run(script(dock: .outOfTheWay, from: dock, appearance: look.appearance, from: appearance))
        setDesktopItems(shown: look.showsDesktopItems)
    }

    static func restore(_ snapshot: Snapshot) async throws {
        try await run(script(dock: snapshot.dock, from: dock, appearance: snapshot.appearance, from: appearance))
        if snapshot.switchesAppearanceAutomatically {
            CFPreferencesSetValue("AppleInterfaceStyleSwitchesAutomatically" as CFString, kCFBooleanTrue, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
            CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        }
        setDesktopItems(shown: snapshot.showsDesktopItems)
    }

    // Every Space has its own wallpaper, and an app can only reach the Space that is showing.
    // So each picture Daylight puts up carries, in its name, the key of the one it replaced.
    // Whichever Space comes up later, its own picture can be found again.

    /// The pictures on the current Space that aren't Daylight's own, by key.
    static func picturesToKeep(folder: URL) -> [String: Picture] {
        let pictures = NSScreen.screens.compactMap(picture(on:)).filter { WallpaperFile.replacedKey(in: $0.url, folder: folder) == nil }
        return Dictionary(pictures.map { ($0.key, $0) }) { first, _ in first }
    }

    static func putUp(_ wallpaper: Wallpaper, folder: URL) async throws {
        for screen in NSScreen.screens {
            guard let old = picture(on: screen) else { continue }
            let key = WallpaperFile.replacedKey(in: old.url, folder: folder) ?? old.key
            let url = try await WallpaperFile.url(for: wallpaper, pixels: screen.pixels, replacing: key, in: folder)
            guard old.url != url else { continue }
            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [
                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: true,
            ])
        }
    }

    /// Puts back whatever Daylight replaced on the current Space.
    static func takeDown(_ kept: [String: Picture], folder: URL) throws {
        for screen in NSScreen.screens {
            guard let shown = NSWorkspace.shared.desktopImageURL(for: screen), let key = WallpaperFile.replacedKey(in: shown, folder: folder),
                  let picture = kept[key] else { continue }
            var options: [NSWorkspace.DesktopImageOptionKey: Any] = [:]
            options[.imageScaling] = picture.scaling
            options[.allowClipping] = picture.allowsClipping
            if let fill = picture.fill, fill.count == 3 { options[.fillColor] = NSColor(srgbRed: fill[0], green: fill[1], blue: fill[2], alpha: 1) }
            try NSWorkspace.shared.setDesktopImageURL(picture.url, for: screen, options: options)
        }
    }

    static func setDock(_ new: SystemDock) async throws {
        try await run(script(dock: new, from: dock, appearance: appearance, from: appearance))
    }

    /// The script for the settings that differ, or nil if none do.
    static func script(dock: SystemDock, from oldDock: SystemDock, appearance: Appearance, from oldAppearance: Appearance) -> String? {
        var lines: [String] = []
        if appearance != oldAppearance { lines.append("tell appearance preferences to set dark mode to \(appearance == .dark)") }
        if dock.hides != oldDock.hides { lines.append("tell dock preferences to set autohide to \(dock.hides)") }
        if dock.edge != oldDock.edge { lines.append("tell dock preferences to set screen edge to \(dock.edge.rawValue)") }
        return lines.isEmpty ? nil : "tell application \"System Events\"\n\(lines.joined(separator: "\n"))\nend tell"
    }

    private static func run(_ source: String?) async throws {
        guard let source else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.addsToRecentItems = false
        _ = try await NSWorkspace.shared.openApplication(at: URL(filePath: "/System/Library/CoreServices/System Events.app"), configuration: configuration)
        switch await askToControlSystemEvents() {
        case noErr: break
        case OSStatus(errAEEventNotPermitted): throw MacProblem.automationDenied
        case let status: throw MacProblem.other("macOS didn’t let Daylight reach the Dock settings (error \(status)).")
        }
        var failure: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&failure)
        if let failure { throw MacProblem.other(failure[NSAppleScript.errorMessage] as? String ?? "The Dock settings couldn’t be changed.") }
    }

    /// Blocks until the person answers the permission prompt, so it stays off the main thread.
    private static func askToControlSystemEvents() async -> OSStatus {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let target = NSAppleEventDescriptor(bundleIdentifier: "com.apple.systemevents")
                continuation.resume(returning: AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, true))
            }
        }
    }

    private static func setDesktopItems(shown: Bool) {
        guard shown != showsDesktopItems else { return }
        CFPreferencesSetAppValue("StandardHideDesktopIcons" as CFString, !shown as CFBoolean, windowDomain)
        CFPreferencesAppSynchronize(windowDomain)
    }

    private static func global(_ key: String) -> Any? {
        CFPreferencesCopyValue(key as CFString, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
}

nonisolated extension SystemDock {
    /// Reads the Dock's own settings, with the values macOS uses when one has never been set.
    init(setting: (String) -> Any?) {
        self.init(edge: (setting("orientation") as? String).flatMap(Edge.init) ?? .bottom, hides: (setting("autohide") as? NSNumber)?.boolValue ?? false)
    }
}

extension NSScreen {
    var pixels: CGSize { CGSize(width: frame.width * backingScaleFactor, height: frame.height * backingScaleFactor) }
}
