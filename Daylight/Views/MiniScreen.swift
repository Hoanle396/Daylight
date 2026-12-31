import SwiftUI

/// The whole screen in miniature, drawn with the same views the Mac gets.
struct MiniScreen: View {
    let look: Look
    let dock: [DockContents.Item]
    let apps: [DockContents.Item]
    let screen: ScreenShape
    let frame: CGSize
    let closeUp: Bool
    @Environment(\.appearsActive) private var appearsActive
    @State private var hoveredDock: Int?
    @State private var hoveredApp: Int?

    private struct IconRequest: Hashable { var dock: [String]; var apps: [String]; var style: DockStyle }

    var body: some View {
        let full = LiveDock.geometry(look: look, items: dock, width: screen.size.width)
        let whole = frame.width / screen.size.width
        // Up close the Dock fills the frame, but is never shown larger than life.
        let scale = closeUp ? max(whole, min(1, frame.width / (full.size.width + 24))) : whole
        let size = CGSize(width: screen.size.width * scale, height: screen.size.height * scale)
        let geometry = full.scaled(by: scale)
        ZStack {
            DesktopScene(look: look, size: screen.size, pixels: screen.previewPixels, scale: scale)
            VStack(spacing: 0) {
                MenuBar(height: screen.menuBar, scale: scale)
                Spacer(minLength: 0)
            }
            if look.showsApps {
                DesktopApps(look: look, items: apps, size: screen.size, scale: scale, hovered: hoveredApp)
            }
            ThemedDock(geometry: geometry, items: dock, look: look, hovered: hoveredDock, isMoving: appearsActive)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(.rect)
        .onContinuousHover { phase in
            guard case .active(let point) = phase else { hoveredDock = nil; hoveredApp = nil; return }
            hoveredDock = geometry.index(at: CGPoint(x: point.x - (size.width - geometry.size.width) / 2, y: point.y - (size.height - geometry.size.height)))
            hoveredApp = hoveredDock != nil || !look.showsApps ? nil
                : DesktopApps.index(at: CGPoint(x: point.x / scale, y: point.y / scale), count: apps.count, wallpaper: look.wallpaper, size: screen.size)
        }
        .frame(width: frame.width, height: frame.height, alignment: .bottom)
        .clipShape(.rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.35), lineWidth: 1) }
        .shadow(color: .black.opacity(0.16), radius: 18, y: 8)
        .environment(\.colorScheme, look.appearance == .light ? .light : .dark)
        .task(id: IconRequest(dock: dock.map(\.id), apps: apps.map(\.id), style: look.dock)) {
            await IconStore.shared.prepare(dock)
            await IconStore.shared.prepare(apps)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of your screen")
        .accessibilityValue("\(look.dock.title) Dock, \(dock.count) icons\(look.showsApps ? ", \(min(apps.count, DesktopApps.limit)) apps on the desktop" : "")")
    }
}

private struct MenuBar: View {
    let height: CGFloat
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 20 * scale) {
            Image(systemName: "apple.logo").font(.system(size: 15 * scale))
            Text("Finder").fontWeight(.bold)
            ForEach(["File", "Edit", "View", "Go", "Window", "Help"], id: \.self) { Text($0) }
            Spacer()
            ForEach(["battery.75percent", "wifi", "magnifyingglass", "switch.2"], id: \.self) { Image(systemName: $0) }
        }
        .font(.system(size: 13 * scale, weight: .medium))
        .lineLimit(1)
        .padding(.horizontal, 18 * scale)
        .frame(height: height * scale)
    }
}
