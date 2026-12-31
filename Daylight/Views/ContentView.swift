import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Binding var closeUp: Bool
    @Environment(Library.self) private var library
    @State private var showsInspector = true
    @State private var choosesWallpaper = false
    @State private var choosesApp = false
    @State private var namesNewTheme = false
    @State private var newName = ""
    @State private var offersLogin = false
    @AppStorage("hasOfferedLogin") private var hasOfferedLogin = false

    var body: some View {
        @Bindable var library = library
        NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 300)
        } detail: {
            Stage(closeUp: closeUp, saveAsNew: startNaming)
                .navigationTitle(library.selected.name)
                .navigationSubtitle(library.isEdited ? "Edited" : "")
                .toolbar { toolbar }
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
                .inspector(isPresented: $showsInspector) {
                    Inspector(look: $library.look, chooseWallpaper: { choosesWallpaper = true }, addApp: { choosesApp = true })
                        .inspectorColumnWidth(min: 300, ideal: 310, max: 380)
                }
        }
        .frame(minWidth: 900, minHeight: 540)
        // The window is part of the preview: a light theme is shown in a light window.
        .preferredColorScheme(library.look.appearance == .light ? .light : .dark)
        .focusedSceneValue(\.themeActions, ThemeActions(chooseWallpaper: { choosesWallpaper = true }, saveAsNew: startNaming))
        .fileImporter(isPresented: $choosesWallpaper, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result { library.useImage(at: url) }
        }
        .background {
            // A view presents one file importer at a time, so the second lives on its own.
            Color.clear.fileImporter(isPresented: $choosesApp, allowedContentTypes: [.application]) { result in
                if case .success(let url) = result, !library.desktopApps.contains(url) { library.setDesktopApps(library.desktopApps + [url]) }
            }
            .fileDialogDefaultDirectory(URL(filePath: "/Applications"))
        }
        .alert("Save as New Theme", isPresented: $namesNewTheme) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Save") { library.saveAsNew(named: newName.trimmingCharacters(in: .whitespaces)) }
                .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .alert("Open Daylight with macOS?", isPresented: $offersLogin) {
            Button("Open with macOS") { LoginItem.shared.set(true) }
            Button("Not Now", role: .cancel) {}
        } message: {
            Text("Your Dock and desktop will come back by themselves whenever you turn on your Mac. You can change this at any time in the Startup settings.")
        }
        .onChange(of: library.applied != nil, initial: true) { offerLogin() }
        .alert("The Theme Wasn’t Fully Applied", isPresented: presentsProblem, presenting: library.problem) { problem in
            if problem == .automationDenied {
                Button("Open System Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK") {}
            }
        } message: { problem in
            switch problem {
            case .automationDenied:
                Text("Daylight needs System Events to move the macOS Dock aside and set light appearance. Turn it on for Daylight in Privacy & Security > Automation, then apply again.")
            case .other(let message): Text(message)
            }
        }
    }

    /// Asked once, when there is first a Dock to come back to.
    private func offerLogin() {
        guard library.applied != nil, !hasOfferedLogin, !LoginItem.shared.isOn else { return }
        hasOfferedLogin = true
        offersLogin = true
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Picker("Preview", selection: $closeUp) {
                Text("Screen").tag(false)
                Text("Dock").tag(true)
            }
            .pickerStyle(.segmented)
            .help("Preview the whole screen, or the Dock up close")
        }
        ToolbarItem(placement: .primaryAction) {
            Button("Restore Original Look", systemImage: "arrow.uturn.backward") { Task { await library.restoreOriginal() } }
                .disabled(library.isApplying || library.original == nil)
                .help("Go back to how this Mac looked before Daylight")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button { Task { await library.apply() } } label: {
                Text(library.isApplying ? "Applying…" : "Apply").padding(.horizontal, 6)
            }
            .buttonStyle(.glassProminent)
            .disabled(library.isApplying || library.look == library.applied)
            .help("Put this theme on your Mac")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button("Inspector", systemImage: "sidebar.trailing") { showsInspector.toggle() }
                .help("Show or hide the theme’s settings")
        }
    }

    private var presentsProblem: Binding<Bool> {
        Binding { library.problem != nil } set: { if !$0 { library.problem = nil } }
    }

    private func startNaming() {
        newName = "\(library.selected.name) Copy"
        namesNewTheme = true
    }
}
