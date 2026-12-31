import AppKit
import Observation

/// The themes, the edits in progress, and the look that is on the Mac.
@Observable
final class Library {
    var selection: Theme.ID? = Theme.builtIns[0].id { didSet { if selection != oldValue { rememberSoon() } } }
    var problem: MacProblem?
    private(set) var saved: [Theme]
    /// The look on this Mac now, or nil when the Mac looks the way it did before Daylight.
    private(set) var applied: Look?
    /// How the Mac looked before Daylight first changed it. Kept until it is restored.
    private(set) var original: Snapshot?
    private(set) var isApplying = false
    private(set) var dock = DockContents.current()
    /// The apps shown on the desktop, whichever theme is on.
    private(set) var desktopApps: [URL]
    private var edits: [Theme.ID: Look] = [:] { didSet { if edits != oldValue { rememberSoon() } } }
    /// Where the window was left, to open it the same way next time.
    private struct Session: Codable { var selection: Theme.ID?; var edits: [Theme.ID: Look] }
    @ObservationIgnored private var remembering: Task<Void, Never>?
    /// Every wallpaper Daylight has replaced, on any Space.
    @ObservationIgnored private var pictures: [String: Picture]
    @ObservationIgnored private var spaceChange: Task<Void, Never>?
    @ObservationIgnored private let folder: URL
    @ObservationIgnored private lazy var overlay = Overlay(library: self)

    init(folder: URL = .applicationSupportDirectory.appending(path: "Daylight")) {
        self.folder = folder
        saved = Self.load([Theme].self, from: folder.appending(path: "themes.json")) ?? []
        applied = Self.load(Look.self, from: folder.appending(path: "applied.json"))
        original = Self.load(Snapshot.self, from: folder.appending(path: "original.json"))
        pictures = Self.load([String: Picture].self, from: folder.appending(path: "pictures.json")) ?? [:]
        // To start with, the first few apps in the Dock after Finder.
        desktopApps = Self.load([URL].self, from: folder.appending(path: "apps.json"))
            ?? DockContents.current().items.filter { $0.kind == .app }.dropFirst().prefix(5).map(\.url)
        if let session = Self.load(Session.self, from: folder.appending(path: "session.json")) {
            (selection, edits) = (session.selection, session.edits)
        } else if let applied {
            // Nothing to go by but what is on the Mac, so the window opens showing that.
            let themes = Theme.builtIns + saved
            if let theme = themes.first(where: { $0.look == applied }) ?? themes.first(where: { $0.look.wallpaper == applied.wallpaper }) {
                selection = theme.id
                if theme.look != applied { edits[theme.id] = applied }
            }
        }
    }

    /// Sliders change many times a second, so this waits for a pause.
    private func rememberSoon() {
        remembering?.cancel()
        remembering = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { self?.remember() }
        }
    }

    /// Keeps edits that haven't been applied or saved as a theme, so quitting never loses them.
    func remember() {
        remembering?.cancel()
        do { try write(Session(selection: selection, edits: edits), to: "session.json") } catch { problem = .other("Your changes couldn’t be kept for next time. \(error.localizedDescription)") }
    }

    var selected: Theme { (Theme.builtIns + saved).first { $0.id == selection } ?? Theme.builtIns[0] }

    /// The selected theme with any unsaved edits on top.
    var look: Look {
        get { edits[selected.id] ?? selected.look }
        set { edits[selected.id] = newValue == selected.look ? nil : newValue }
    }

    var isEdited: Bool { edits[selected.id] != nil }
    var selectionIsSaved: Bool { saved.contains { $0.id == selected.id } }

    func discardEdits() { edits[selected.id] = nil }
    func refreshDock() { dock = .current() }

    var desktopItems: [DockContents.Item] {
        desktopApps.filter { FileManager.default.fileExists(atPath: $0.path) }.map { .init(kind: .app, url: $0) }
    }

    func setDesktopApps(_ apps: [URL]) {
        do {
            try write(apps, to: "apps.json")
            desktopApps = apps
        } catch {
            problem = .other("Your desktop apps couldn’t be saved. \(error.localizedDescription)")
        }
    }

    // MARK: Saving

    func saveEdits() {
        guard let index = saved.firstIndex(where: { $0.id == selected.id }) else { return }
        var themes = saved
        themes[index].look = look
        if store(themes) { edits[themes[index].id] = nil }
    }

    func saveAsNew(named name: String) {
        let theme = Theme(id: UUID().uuidString, name: name, look: look)
        guard store(saved + [theme]) else { return }
        discardEdits()
        selection = theme.id
    }

    func rename(_ id: Theme.ID, to name: String) {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        var themes = saved
        themes[index].name = name
        store(themes)
    }

    func delete(_ id: Theme.ID) {
        guard store(saved.filter { $0.id != id }) else { return }
        edits[id] = nil
        if selection == id { selection = Theme.builtIns[0].id }
    }

    /// Copies a picked image next to the themes, so a theme keeps working if the original moves.
    func useImage(at url: URL) {
        do {
            let images = folder.appending(path: "Images")
            try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
            let copy = images.appending(path: UUID().uuidString).appendingPathExtension(url.pathExtension)
            try FileManager.default.copyItem(at: url, to: copy)
            look.wallpaper = .file(copy)
        } catch {
            problem = .other("That image couldn’t be used. \(error.localizedDescription)")
        }
    }

    // MARK: On the Mac

    func apply() async {
        let look = look
        await change {
            let isFirstChange = self.original == nil
            try self.keepOriginal(Mac.snapshot())
            do {
                // This is the step that can be refused, so it goes first: a no leaves the Mac untouched.
                try await Mac.apply(look)
            } catch MacProblem.automationDenied where isFirstChange {
                // Nothing changed, so there is nothing to go back to yet.
                try self.remove("original.json")
                self.original = nil
                throw MacProblem.automationDenied
            }
            try self.write(look, to: "applied.json")
            self.applied = look
            // The scene covers the desktop first, so the wallpaper changes out of sight.
            await self.overlay.show(look)
            try await self.putUpWallpaper(look.wallpaper)
        }
    }

    /// Keeps the wallpaper right on every Space as it comes up: the theme's while one is on,
    /// and the Space's own once the original look is back.
    func spaceChanged() {
        spaceChange?.cancel()
        spaceChange = Task {
            // Let the new Space settle, or macOS still answers for the last one.
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, !isApplying else { return }
            do {
                if let applied, overlay.isShowing { try await putUpWallpaper(applied.wallpaper) }
                else if applied == nil, !pictures.isEmpty { try Mac.takeDown(pictures, folder: wallpapers) }
            } catch { problem = .other(error.localizedDescription) }
        }
    }

    private var wallpapers: URL { folder.appending(path: "Wallpapers") }

    private func putUpWallpaper(_ wallpaper: Wallpaper) async throws {
        let found = Mac.picturesToKeep(folder: wallpapers).filter { pictures[$0.key] == nil }
        if !found.isEmpty {
            // On disk before anything is replaced, so no picture can be lost.
            let all = pictures.merging(found) { old, _ in old }
            try write(all, to: "pictures.json")
            pictures = all
        }
        try await Mac.putUp(wallpaper, folder: wallpapers)
    }

    /// Puts back everything Daylight changed: Dock, wallpaper, appearance and desktop items.
    func restoreOriginal() async {
        guard let original else { return }
        await change {
            try await Mac.restore(original)
            try Mac.takeDown(self.pictures, folder: self.wallpapers)
            self.overlay.hide()
            try self.remove("applied.json")
            self.applied = nil
            try self.remove("original.json")
            self.original = nil
        }
    }

    /// Brings Daylight's Dock back when the app opens with a theme still applied.
    func resume() async {
        guard let applied else { return }
        await change {
            try await Mac.setDock(.outOfTheWay)
            await self.overlay.show(applied)
            try await self.putUpWallpaper(applied.wallpaper)
        }
    }

    /// Gives the macOS Dock back before the app quits, so there is always a Dock.
    func suspend() async {
        guard let original, overlay.isShowing else { return }
        overlay.hide()
        try? await Mac.setDock(original.dock)
    }

    /// Records the look to go back to. Once there is one, later calls leave it alone.
    func keepOriginal(_ snapshot: @autoclosure () -> Snapshot) throws {
        guard original == nil else { return }
        let snapshot = snapshot()
        try write(snapshot, to: "original.json")
        original = snapshot
    }

    private func change(_ work: () async throws -> Void) async {
        guard !isApplying else { return }
        isApplying = true
        defer { isApplying = false }
        do { try await work() } catch let error as MacProblem { problem = error } catch { problem = .other(error.localizedDescription) }
    }

    // MARK: Files

    @discardableResult private func store(_ themes: [Theme]) -> Bool {
        do {
            try write(themes, to: "themes.json")
            saved = themes
            return true
        } catch {
            problem = .other("Your themes couldn’t be saved. \(error.localizedDescription)")
            return false
        }
    }

    private func write(_ value: some Encodable, to name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: folder.appending(path: name), options: .atomic)
    }

    private func remove(_ name: String) throws {
        let url = folder.appending(path: name)
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }

    private static func load<Value: Decodable>(_ type: Value.Type, from url: URL) -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let value = try? JSONDecoder().decode(type, from: data) { return value }
        // Set an unreadable file aside, so the next save doesn't write over it.
        let aside = url.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: aside)
        return nil
    }
}
