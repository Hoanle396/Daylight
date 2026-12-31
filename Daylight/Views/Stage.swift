import SwiftUI

/// The preview: this Mac's screen as the theme would leave it.
struct Stage: View {
    let closeUp: Bool
    let saveAsNew: () -> Void
    @Environment(Library.self) private var library
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var screen = Self.mainScreen()

    var body: some View {
        GeometryReader { space in
            let room = CGSize(width: space.size.width, height: space.size.height - Self.footerHeight - Self.spacing)
            let scale = max(0.05, min(room.width / screen.size.width, room.height / screen.size.height))
            let size = CGSize(width: screen.size.width * scale, height: screen.size.height * scale)
            VStack(spacing: Self.spacing) {
                ZStack {
                    // Daylight spilling off the screen onto whatever is behind it.
                    WallpaperPicture(wallpaper: library.look.wallpaper, size: CGSize(width: size.width / 8, height: size.height / 8), pixels: CGSize(width: 192, height: 120))
                        .scaleEffect(8)
                        .frame(width: size.width, height: size.height)
                        .blur(radius: 44)
                        .opacity(0.5)
                        .accessibilityHidden(true)
                    MiniScreen(look: library.look, dock: library.dock.items, apps: library.desktopItems, screen: screen, frame: size, closeUp: closeUp)
                }
                .frame(width: size.width, height: size.height)
                footer.frame(width: max(size.width, min(room.width, 480)), height: Self.footerHeight)
            }
            .frame(width: space.size.width, height: space.size.height)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
        .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: closeUp)
        .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: library.look)
        .task {
            // Draw every theme once up front, so choosing one shows it right away.
            await IconStore.shared.prepare(library.dock.items)
            await IconStore.shared.prepare(library.desktopItems)
            for theme in Theme.builtIns { await WallpaperPicture.prepare(theme.look.wallpaper, pixels: screen.previewPixels) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in library.refreshDock() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in screen = Self.mainScreen() }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Group {
                if library.look == library.applied {
                    Label("On your Mac now", systemImage: "checkmark.circle")
                } else {
                    Text(library.selected.note ?? "\(library.look.dock.title) Dock")
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            if library.isEdited {
                Button("Discard Changes") { library.discardEdits() }
                if library.selectionIsSaved { Button("Save Changes") { library.saveEdits() } }
                else { Button("Save as New Theme…", action: saveAsNew) }
            }
        }
    }

    private static let footerHeight: CGFloat = 40, spacing: CGFloat = 20

    /// The display with the menu bar, which is always first.
    private static func mainScreen() -> ScreenShape {
        guard let screen = NSScreen.screens.first else { return ScreenShape(size: CGSize(width: 1512, height: 982), menuBar: 33) }
        return ScreenShape(size: screen.frame.size, menuBar: max(screen.safeAreaInsets.top, 30))
    }
}

struct ScreenShape: Equatable {
    var size: CGSize
    var menuBar: CGFloat
    /// Previews are drawn at one size however large the window is, so they can be ready ahead of time.
    var previewPixels: CGSize { CGSize(width: 1600, height: (1600 * size.height / size.width).rounded()) }
}
