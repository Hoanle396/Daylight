import AppKit

/// What dropping files on something in the Dock would do.
enum DockDrop: Equatable {
    case trash
    case eject
    case open(app: URL)
    case move(folder: URL)
    case copy(folder: URL)

    /// Nil when the item has no use for these files.
    init?(_ files: [URL], on item: DockContents.Item, wantsCopy: Bool, canOpen: @MainActor (URL, URL) -> Bool = DockDrop.canOpen) {
        guard !files.isEmpty else { return nil }
        switch item.kind {
        case .trash:
            let disks = files.filter { (try? $0.resourceValues(forKeys: [.isVolumeKey]))?.isVolume == true }
            // Files and disks together would mean two different things at once.
            if disks.isEmpty { self = .trash } else if disks.count == files.count { self = .eject } else { return nil }
        case .app:
            guard files.allSatisfy({ canOpen($0, item.url) }) else { return nil }
            self = .open(app: item.url)
        case .folder:
            // Already there, or a folder into itself.
            guard files.allSatisfy({ $0.deletingLastPathComponent().standardizedFileURL != item.url.standardizedFileURL && !(item.url.path + "/").hasPrefix($0.path + "/") }) else { return nil }
            let isSameDisk = files.allSatisfy { Self.disk(of: $0) == Self.disk(of: item.url) }
            self = wantsCopy || !isSameDisk ? .copy(folder: item.url) : .move(folder: item.url)
        }
    }

    static func canOpen(_ file: URL, with app: URL) -> Bool {
        NSWorkspace.shared.urlsForApplications(toOpen: file).contains { $0.standardizedFileURL == app.standardizedFileURL }
    }

    private static func disk(of url: URL) -> String? { (try? url.resourceValues(forKeys: [.volumeUUIDStringKey]))?.volumeUUIDString }

    /// How it is shown at the pointer. Daylight does the work itself, so it never answers
    /// "delete", which would ask the app the files came from to remove them too.
    func operation(allowed: NSDragOperation) -> NSDragOperation {
        let wanted: [NSDragOperation] = switch self {
        case .copy: [.copy]
        case .move: [.move, .generic]
        case .trash, .eject, .open: [.generic, .move, .copy, .link]
        }
        return wanted.first(where: allowed.contains) ?? []
    }

    func perform(_ files: [URL]) async throws {
        switch self {
        case .trash:
            try await NSWorkspace.shared.recycle(files)
            NSSound(contentsOfFile: "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/dock/drag to trash.aif", byReference: true)?.play()
        case .eject:
            for disk in files { try NSWorkspace.shared.unmountAndEjectDevice(at: disk) }
        case .open(let app):
            _ = try await NSWorkspace.shared.open(files, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
        case .move(let folder):
            // Both of these refuse to replace a file that is already there.
            for file in files { try FileManager.default.moveItem(at: file, to: folder.appending(path: file.lastPathComponent)) }
        case .copy(let folder):
            for file in files { try FileManager.default.copyItem(at: file, to: folder.appending(path: file.lastPathComponent)) }
        }
    }
}

/// Sits behind the Dock and takes the files dropped on it.
final class DockDropView: NSView {
    /// The item under the pointer.
    var target: () -> DockContents.Item? = { nil }
    /// Kept for as long as the same files are over the same item, since asking what an app can open takes a moment.
    private var decision: (item: String, wantsCopy: Bool, drop: DockDrop?)?

    init(content: NSView) {
        super.init(frame: content.frame)
        content.autoresizingMask = [.width, .height]
        addSubview(content)
        registerForDraggedTypes([.fileURL])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private func files(_ info: NSDraggingInfo) -> [URL] {
        info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }

    private func drop(for info: NSDraggingInfo) -> DockDrop? {
        guard let item = target() else { decision = nil; return nil }
        // Holding Option leaves copying as the only thing allowed.
        let wantsCopy = info.draggingSourceOperationMask == .copy
        if let decision, decision.item == item.id, decision.wantsCopy == wantsCopy { return decision.drop }
        let drop = DockDrop(files(info), on: item, wantsCopy: wantsCopy)
        decision = (item.id, wantsCopy, drop)
        return drop
    }

    override func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation {
        decision = nil
        return draggingUpdated(info)
    }

    override func draggingUpdated(_ info: NSDraggingInfo) -> NSDragOperation {
        drop(for: info)?.operation(allowed: info.draggingSourceOperationMask) ?? []
    }

    override func draggingExited(_ info: NSDraggingInfo?) { decision = nil }

    override func performDragOperation(_ info: NSDraggingInfo) -> Bool {
        guard let drop = drop(for: info) else { return false }
        let files = files(info)
        decision = nil
        Task {
            do { try await drop.perform(files) } catch {
                let alert = NSAlert(error: error)
                NSApp.activate()
                alert.runModal()
            }
        }
        return true
    }
}
