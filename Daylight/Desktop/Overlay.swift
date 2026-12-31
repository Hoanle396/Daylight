import AppKit
import SwiftUI

/// What the overlay's windows show. The pointer is kept out of it, so moving the mouse
/// only redraws something when what it points at changes.
@Observable
final class OverlayState {
    var look: Look?
    var hoveredDock: Int?
    var hoveredApp: Int?
    var isRevealed = true
}

/// The windows Daylight puts on the Mac: the scene behind everything, the apps on it, and the Dock.
final class Overlay {
    let state = OverlayState()
    private unowned let library: Library
    private(set) var windows: [NSWindow] = []
    private(set) var dockWindow: NSWindow?
    private(set) var appsWindow: NSWindow?
    private var fullScreen: FullScreenWatcher?
    private var monitors: [Any] = []
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    var isShowing: Bool { state.look != nil }

    init(library: Library) { self.library = library }

    /// Draws the whole look first and only then changes over, so nothing half finished is ever on screen.
    func show(_ look: Look) async {
        for screen in NSScreen.screens { await WallpaperPicture.prepare(look.wallpaper, pixels: screen.pixels) }
        await IconStore.shared.prepare(library.dock.items)
        await IconStore.shared.prepare(library.desktopItems)
        if let main = NSScreen.screens.first { await Scenery.shared.prepare(LiveDock.geometry(look: look, items: library.dock.items, width: main.frame.width), scale: main.backingScaleFactor) }
        if windows.isEmpty {
            // Before the windows open, so they open finished.
            state.look = look
            build()
            observe()
        } else {
            withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .easeInOut(duration: 0.45)) { state.look = look }
        }
        for window in windows { window.appearance = NSAppearance(named: look.appearance == .dark ? .darkAqua : .aqua) }
        state.isRevealed = !stepsAside
        pointerMoved()
    }

    func hide() {
        state.look = nil
        close()
        fullScreen?.stop()
        fullScreen = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        observers.forEach { $0.removeObserver($1) }
        observers = []
    }

    private func close() {
        for window in windows {
            // Closing a window doesn't stop its animations. Taking its content away does.
            window.contentView = nil
            window.close()
        }
        windows = []
        dockWindow = nil
        appsWindow = nil
    }

    private func build() {
        close()
        guard let main = NSScreen.screens.first else { return }
        let icons = Int(CGWindowLevelForKey(.desktopIconWindow))
        windows = NSScreen.screens.map { screen in
            // Just under the desktop's own icons.
            window(on: screen.frame, level: icons - 1, content: LiveScene(size: screen.frame.size, pixels: screen.pixels, showsClock: screen == main))
        }
        let apps = window(on: main.frame, level: icons + 1, content: LiveApps(size: main.frame.size))
        let height = Look.dockSizes.upperBound * 3.2
        let dock = window(on: NSRect(x: main.frame.minX, y: main.frame.minY, width: main.frame.width, height: height),
                          level: Int(CGWindowLevelForKey(.dockWindow)), content: LiveDock(width: main.frame.width))
        if let content = dock.contentView {
            let drops = DockDropView(content: content)
            drops.target = { [weak self] in
                guard let self else { return nil }
                self.pointerMoved()
                return self.state.hoveredDock.flatMap { self.library.dock.items.indices.contains($0) ? self.library.dock.items[$0] : nil }
            }
            dock.contentView = drops
        }
        windows += [apps, dock]
        appsWindow = apps
        dockWindow = dock
        windows.forEach { $0.orderFrontRegardless() }
    }

    private func window(on frame: NSRect, level: Int, content: some View) -> NSWindow {
        let window = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.level = NSWindow.Level(level)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        // Clicks fall through to whatever is underneath, except on an icon.
        window.ignoresMouseEvents = true
        window.acceptsMouseMovedEvents = true
        let host = ClickThroughHost(rootView: AnyView(content.environment(library).environment(state)))
        host.sizingOptions = []
        window.contentView = host
        window.setFrame(frame, display: true)
        return window
    }

    /// Whether the Dock stays out of sight until the pointer goes looking for it.
    private var stepsAside: Bool { state.look?.hidesDock == true || fullScreen?.isFullScreen == true }

    private func observe() {
        fullScreen = FullScreenWatcher { [weak self] in
            guard let self else { return }
            self.state.isRevealed = !self.stepsAside
            self.pointerMoved()
        }
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] _ in self?.pointerMoved() }) { monitors.append(monitor) }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in self?.pointerMoved(); return event }) { monitors.append(monitor) }
        func on(_ center: NotificationCenter, _ name: Notification.Name, _ work: @escaping @MainActor () -> Void) {
            observers.append((center, center.addObserver(forName: name, object: nil, queue: .main) { _ in MainActor.assumeIsolated(work) }))
        }
        on(.default, NSApplication.didChangeScreenParametersNotification) { [weak self] in
            guard let self, let look = self.state.look else { return }
            Task {
                for screen in NSScreen.screens { await WallpaperPicture.prepare(look.wallpaper, pixels: screen.pixels) }
                if self.isShowing { self.build() }
            }
        }
        on(NSWorkspace.shared.notificationCenter, NSWorkspace.didLaunchApplicationNotification) { [weak self] in self?.library.refreshDock() }
        on(NSWorkspace.shared.notificationCenter, NSWorkspace.didTerminateApplicationNotification) { [weak self] in self?.library.refreshDock() }
    }

    private func pointerMoved() {
        guard let look = state.look, let main = NSScreen.screens.first else { return }
        let pointer = NSEvent.mouseLocation
        let geometry = LiveDock.geometry(look: look, items: library.dock.items, width: main.frame.width)
        let left = main.frame.midX - geometry.size.width / 2
        let inDock = CGPoint(x: pointer.x - left, y: geometry.size.height - (pointer.y - main.frame.minY))
        let isAlongDock = (0...geometry.size.width).contains(inDock.x) && pointer.y >= main.frame.minY - 1

        if stepsAside {
            let reach = state.isRevealed ? geometry.restHeight + 12 : 3
            set(\.isRevealed, isAlongDock && pointer.y - main.frame.minY <= reach)
        }
        let dockIndex = isAlongDock && state.isRevealed ? geometry.index(at: inDock) : nil
        set(\.hoveredDock, dockIndex)
        dockWindow?.ignoresMouseEvents = dockIndex == nil

        let onScreen = CGPoint(x: pointer.x - main.frame.minX, y: main.frame.maxY - pointer.y)
        let appIndex = dockIndex == nil && look.showsApps
            ? DesktopApps.index(at: onScreen, count: library.desktopItems.count, wallpaper: look.wallpaper, size: main.frame.size) : nil
        set(\.hoveredApp, appIndex)
        appsWindow?.ignoresMouseEvents = appIndex == nil
    }

    private func set<Value: Equatable>(_ key: ReferenceWritableKeyPath<OverlayState, Value>, _ value: Value) {
        if state[keyPath: key] != value { state[keyPath: key] = value }
    }
}

/// Takes the first click even though Daylight isn't the active app, as a Dock must.
private final class ClickThroughHost: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Shows the current look, and fades from one to the next.
private struct Fading<Content: View>: View {
    @Environment(OverlayState.self) private var state
    @ViewBuilder let content: (Look) -> Content

    var body: some View {
        ZStack {
            if let look = state.look { content(look).id(look).transition(.opacity) }
        }
    }
}

private struct LiveScene: View {
    let size: CGSize
    let pixels: CGSize
    let showsClock: Bool

    var body: some View {
        Fading { DesktopScene(look: $0, size: size, pixels: pixels, scale: 1, showsClock: showsClock) }
    }
}

private struct LiveApps: View {
    let size: CGSize
    @Environment(Library.self) private var library
    @Environment(OverlayState.self) private var state

    var body: some View {
        Fading { look in
            if look.showsApps {
                DesktopApps(look: look, items: library.desktopItems, size: size, scale: 1, hovered: state.hoveredApp, actions: DockActions())
                    .task(id: library.desktopApps) { await IconStore.shared.prepare(library.desktopItems) }
            }
        }
    }
}

struct LiveDock: View {
    let width: CGFloat
    @Environment(Library.self) private var library
    @Environment(OverlayState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSavingPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    static func geometry(look: Look, items: [DockContents.Item], width: CGFloat) -> DockGeometry {
        DockGeometry(style: look.dock, count: items.count, split: items.firstIndex { $0.kind != .app }, size: look.dockSize, room: width - 40)
    }

    var body: some View {
        let items = library.dock.items
        Fading { look in
            let geometry = Self.geometry(look: look, items: items, width: width)
            ThemedDock(geometry: geometry, items: items, look: look, hovered: state.hoveredDock, isMoving: state.isRevealed && !isSavingPower, actions: DockActions())
                .offset(y: state.isRevealed ? 0 : geometry.size.height)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .task(id: items.map(\.id)) { await IconStore.shared.prepare(items) }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: state.isRevealed)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in
            isSavingPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }
}
