import SwiftUI

@main
enum Launch {
    static func main() {
        if IconSheet.drawIfAsked() { return }
        // Tests run inside the app, and must leave the Mac alone.
        if ProcessInfo.processInfo.environment["XCTestSessionIdentifier"] != nil { TestHost.main() } else { DaylightApp.main() }
    }
}

private struct TestHost: App {
    var body: some Scene { Settings { EmptyView() } }
}

struct DaylightApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @AppStorage("closeUp") private var closeUp = false

    var body: some Scene {
        let library = delegate.library
        Window("Daylight", id: "main") {
            ContentView(closeUp: $closeUp)
                .environment(library)
        }
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1240, height: 760)
        .commands {
            SidebarCommands()
            InspectorCommands()
            CommandGroup(before: .sidebar) {
                Picker("Preview", selection: $closeUp) {
                    Text("Show Screen").tag(false).keyboardShortcut("1")
                    Text("Show Dock").tag(true).keyboardShortcut("2")
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            ThemeCommands(library: library)
        }

        Settings { SettingsView() }

        // Always a way back, even with the window closed and the macOS Dock out of the way.
        MenuBarExtra("Daylight", systemImage: "sun.horizon.fill", isInserted: .constant(library.applied != nil)) {
            StatusMenu(library: library)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let library = Library()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(spaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        // At login only the Dock should come up, not the window as well.
        if LoginItem.openedThisLaunch { Self.closeWindows() }
        Task { await library.resume() }
    }

    /// Puts the app's own windows away. The Dock and the desktop aren't among them.
    static func closeWindows() { NSApp.windows.filter(\.canBecomeMain).forEach { $0.close() } }

    @objc private func spaceChanged() { library.spaceChanged() }

    /// With a theme on, the app is the Dock, so it stays when its window closes.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { library.applied == nil }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        library.remember()
        guard library.applied != nil else { return .terminateNow }
        Task {
            await library.suspend()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

private struct StatusMenu: View {
    let library: Library
    @Environment(\.openWindow) private var openWindow
    @AppStorage(CatCoat.key) private var cat = CatCoat.calico

    var body: some View {
        Button("Open Daylight") {
            openWindow(id: "main")
            NSApp.activate()
        }
        if library.applied?.dock == .sill { CatPicker(cat: $cat) }
        Toggle("Open with macOS", isOn: Binding { LoginItem.shared.isOn } set: { LoginItem.shared.set($0) })
        Button("Restore Original Look") { Task { await library.restoreOriginal() } }
            .disabled(library.isApplying)
        Divider()
        Button("Quit Daylight") { NSApp.terminate(nil) }
    }
}

private struct SettingsView: View {
    var body: some View {
        Form { LoginToggle() }
            .formStyle(.grouped)
            .frame(width: 420)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Opens Daylight with the Mac, so its Dock is always there.
struct LoginToggle: View {
    var body: some View {
        let item = LoginItem.shared
        Toggle(isOn: Binding { item.isOn } set: { item.set($0) }) {
            Text("Open with macOS")
            Text(item.advice ?? "Your Dock and desktop come back by themselves when you turn on your Mac.")
        }
        .onAppear { item.refresh() }
    }
}

private struct ThemeCommands: Commands {
    let library: Library
    @FocusedValue(\.themeActions) private var actions

    var body: some Commands {
        CommandGroup(replacing: .saveItem) {
            Button("Choose Wallpaper…") { actions?.chooseWallpaper() }
                .keyboardShortcut("o")
                .disabled(actions == nil)
            Divider()
            Button("Close") { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut("w")
            Button("Save Changes") { library.saveEdits() }
                .keyboardShortcut("s")
                .disabled(!library.isEdited || !library.selectionIsSaved)
            Button("Save as New Theme…") { actions?.saveAsNew() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(actions == nil)
        }
        CommandGroup(replacing: .appTermination) {
            if library.applied == nil {
                Button("Quit Daylight") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            } else {
                // With a theme on, the app is the Dock, and a habit of the fingers shouldn't take it away.
                Button("Close Window and Keep Dock") { AppDelegate.closeWindows() }
                    .keyboardShortcut("q")
                Button("Quit Daylight") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: [.command, .option])
            }
        }
        CommandMenu("Theme") {
            Button("Apply to This Mac") { Task { await library.apply() } }
                .keyboardShortcut(.return)
                .disabled(library.isApplying || library.look == library.applied)
            Button("Discard Changes") { library.discardEdits() }
                .disabled(!library.isEdited)
            Divider()
            Button("Restore Original Look") { Task { await library.restoreOriginal() } }
                .disabled(library.isApplying || library.original == nil)
        }
    }
}

/// Things the menu bar asks the window to present.
struct ThemeActions {
    var chooseWallpaper: () -> Void
    var saveAsNew: () -> Void
}

extension FocusedValues {
    @Entry var themeActions: ThemeActions?
}
