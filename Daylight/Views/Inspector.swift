import SwiftUI

struct Inspector: View {
    @Binding var look: Look
    let chooseWallpaper: () -> Void
    let addApp: () -> Void
    @Environment(Library.self) private var library
    @AppStorage(CatCoat.key) private var cat = CatCoat.calico

    var body: some View {
        Form {
            Section("Dock") {
                DockStyleGrid(style: $look.dock, items: Array(library.dock.items.prefix(3)))
                VStack(alignment: .leading, spacing: 4) {
                    LabeledContent("Size") { Text("\(Int(look.dockSize)) pt").monospacedDigit() }
                    Slider(value: Binding { look.dockSize } set: { look.dockSize = $0.rounded() }, in: Look.dockSizes) { Text("Size") }
                        .labelsHidden()
                        .accessibilityValue("\(Int(look.dockSize)) points")
                }
                Picker("Icons", selection: $look.finish) {
                    ForEach(IconFinish.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if look.dock == .sill { CatPicker(cat: $cat) }
                Toggle("Animate the Dock", isOn: $look.animatesDock)
                Toggle("Hide until pointed at", isOn: $look.hidesDock)
            }
            Section("Desktop") {
                WallpaperGrid(wallpaper: $look.wallpaper, choose: chooseWallpaper)
                Toggle("Clock in the scene", isOn: $look.showsClock)
                Toggle("Files on the desktop", isOn: $look.showsDesktopItems)
                Picker("Appearance", selection: $look.appearance) {
                    Text("Light").tag(Appearance.light)
                    Text("Dark").tag(Appearance.dark)
                }
                .pickerStyle(.segmented)
            }
            Section("Desktop Apps") {
                Toggle("Show apps in the scene", isOn: $look.showsApps)
                if look.showsApps { appList }
            }
            Section("Startup") { LoginToggle() }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder private var appList: some View {
        ForEach(library.desktopItems) { item in
            LabeledContent(item.name) {
                Button("Remove \(item.name)", systemImage: "minus.circle") { library.setDesktopApps(library.desktopApps.filter { $0 != item.url }) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Take \(item.name) off the desktop")
            }
        }
        Button("Add App…", action: addApp)
            .disabled(library.desktopItems.count >= DesktopApps.limit)
            .help("Up to \(DesktopApps.limit) apps fit in a scene")
    }
}

private struct DockStyleGrid: View {
    @Binding var style: DockStyle
    let items: [DockContents.Item]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(DockStyle.allCases, id: \.self) { option in
                let isSelected = option == style
                Button { style = option } label: {
                    VStack(spacing: 4) {
                        ThemedDock(geometry: DockGeometry(style: option, count: items.count, size: 26, room: 118), items: items,
                                   look: Look(wallpaper: .art(.dune), dock: option, dockSize: 26), hovered: nil, isMoving: false)
                            .frame(height: 58, alignment: .bottom)
                            .frame(maxWidth: .infinity)
                            .clipped()
                        Text(option.title).font(.caption)
                    }
                    .padding(6)
                    .background(.quinary, in: .rect(cornerRadius: 10))
                    .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.tint, lineWidth: isSelected ? 2 : 0) }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(option.title) Dock")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .task(id: items.map(\.id)) {
            await IconStore.shared.prepare(items)
        }
    }
}

private struct WallpaperGrid: View {
    @Binding var wallpaper: Wallpaper
    let choose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(WallpaperArt.allCases, id: \.self) { art in
                    let isSelected = wallpaper == .art(art)
                    Button { wallpaper = .art(art) } label: {
                        WallpaperPicture(wallpaper: .art(art), size: CGSize(width: 78, height: 50), pixels: CGSize(width: 192, height: 120))
                            .clipShape(.rect(cornerRadius: 8))
                            .padding(3)
                            .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(.tint, lineWidth: isSelected ? 2 : 0) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(art.rawValue.capitalized) wallpaper")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .help(art.rawValue.capitalized)
                }
            }
            Button("Choose Image…", action: choose)
        }
    }
}

struct CatPicker: View {
    @Binding var cat: CatCoat

    var body: some View {
        Picker("Cat", selection: $cat) {
            ForEach(CatCoat.allCases, id: \.self) { Text($0.title).tag($0) }
        }
    }
}
