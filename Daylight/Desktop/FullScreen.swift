import AppKit

/// Turns a stream of readings into a steady answer.
///
/// While the screen slides from one Space to another, a full screen window can drop out
/// of the readings for a moment. So full screen is believed at once, and its end only
/// when nothing has contradicted it for a while.
struct FullScreenGate {
    /// Long enough to outlast a slide between Spaces.
    static let settling = 0.6
    /// Without a change of Space, something covering the screen has probably just blinked.
    static let settlingInPlace = 1.5

    private(set) var isFullScreen = false
    private var clearSince: Double?
    private var spaceChangedAt = -Double.infinity

    /// macOS says so once the slide is over, or at its start when a click caused it.
    mutating func spaceChanged(at time: Double) { spaceChangedAt = time }

    mutating func read(isCovered: Bool, at time: Double) {
        guard !isCovered else {
            isFullScreen = true
            clearSince = nil
            return
        }
        guard isFullScreen else { return }
        let since = clearSince ?? time
        clearSince = since
        // Only the change of Space that goes with this departure counts, not the one that led here.
        guard time - since >= (spaceChangedAt > since - 1 ? Self.settling : Self.settlingInPlace) else { return }
        self = FullScreenGate()
    }
}

/// Notices when an app takes over the main display, so the Dock can step aside.
final class FullScreenWatcher {
    var isFullScreen: Bool { gate.isFullScreen }
    private var gate = FullScreenGate()
    private let changed: () -> Void
    private var observation: NSKeyValueObservation?
    private var observers: [NSObjectProtocol] = []
    private var readings: Task<Void, Never>?

    init(changed: @escaping () -> Void) {
        self.changed = changed
        observation = NSApp.observe(\.currentSystemPresentationOptions) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.watch() }
        }
        let center = NSWorkspace.shared.notificationCenter
        observers = [
            center.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.gate.spaceChanged(at: ProcessInfo.processInfo.systemUptime); self?.watch() }
            },
            center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.watch() }
            },
        ]
        watch()
    }

    func stop() {
        readings?.cancel()
        observation = nil
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
    }

    /// Reads often for a short while after anything happens. After that it rests, unless the
    /// screen is taken: nothing announces the start of a swipe back, so it keeps half an eye open.
    private func watch() {
        readings?.cancel()
        readings = Task { [weak self] in
            for reading in 0... {
                guard let self, !Task.isCancelled else { return }
                let before = self.isFullScreen
                self.gate.read(isCovered: self.isCovered(), at: ProcessInfo.processInfo.systemUptime)
                if self.isFullScreen != before { self.changed() }
                guard reading < 25 || self.isFullScreen else { return }
                try? await Task.sleep(for: .milliseconds(reading < 25 ? 80 : 250))
            }
        }
    }

    private func isCovered() -> Bool {
        guard let screen = NSScreen.screens.first else { return false }
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let own = ProcessInfo.processInfo.processIdentifier
        let windows = info.compactMap { window -> CGRect? in
            guard window[kCGWindowLayer as String] as? Int == 0, window[kCGWindowOwnerPID as String] as? Int32 != own,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary else { return nil }
            return CGRect(dictionaryRepresentation: bounds)
        }
        return Self.isFullScreen(windows: windows, screen: screen.frame.size, notch: screen.safeAreaInsets.top,
                                 dockIsAskedToHide: !NSApp.currentSystemPresentationOptions.isDisjoint(with: [.fullScreen, .hideDock, .autoHideDock]), before: isFullScreen)
    }

    /// Windows are measured from the top left of the main display. While Spaces slide, their
    /// windows really do move across it, so one that is more than halfway in counts.
    static func isFullScreen(windows: [CGRect], screen: CGSize, notch: CGFloat, dockIsAskedToHide: Bool, before: Bool) -> Bool {
        let covering = windows.filter { $0.width >= screen.width && abs($0.minX) < screen.width / 2 && $0.minY <= notch && $0.maxY >= screen.height }
        guard !covering.isEmpty else { return false }
        // Only full screen reaches over the menu bar.
        if covering.contains(where: { $0.minY <= 0 }) { return true }
        // Beside a camera housing, a full screen window and a zoomed one are the same size.
        // The active app tells them apart, and its answer holds while another display is in use.
        return dockIsAskedToHide || before
    }
}
