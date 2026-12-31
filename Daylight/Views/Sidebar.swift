import SwiftUI

struct Sidebar: View {
    @Environment(Library.self) private var library
    @State private var renaming: Theme?
    @State private var deleting: Theme?
    @State private var name = ""

    var body: some View {
        @Bindable var library = library
        List(selection: $library.selection) {
            Section("Daylight") {
                ForEach(Theme.builtIns) { ThemeRow(theme: $0, isApplied: $0.look == library.applied) }
            }
            if !library.saved.isEmpty {
                Section("My Themes") {
                    ForEach(library.saved) { theme in
                        ThemeRow(theme: theme, isApplied: theme.look == library.applied)
                            .contextMenu {
                                Button("Rename…") { name = theme.name; renaming = theme }
                                Button("Delete…", role: .destructive) { deleting = theme }
                            }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .onDeleteCommand { deleting = library.saved.first { $0.id == library.selection } }
        .alert("Rename Theme", isPresented: isPresent($renaming), presenting: renaming) { theme in
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Rename") { library.rename(theme.id, to: name.trimmingCharacters(in: .whitespaces)) }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .confirmationDialog("Delete “\(deleting?.name ?? "")”?", isPresented: isPresent($deleting), presenting: deleting) { theme in
            Button("Delete", role: .destructive) { library.delete(theme.id) }
        } message: { _ in
            Text("You can’t undo this. Your desktop and Dock stay as they are.")
        }
    }

    private func isPresent(_ theme: Binding<Theme?>) -> Binding<Bool> {
        Binding { theme.wrappedValue != nil } set: { if !$0 { theme.wrappedValue = nil } }
    }
}

private struct ThemeRow: View {
    let theme: Theme
    let isApplied: Bool

    var body: some View {
        HStack(spacing: 10) {
            WallpaperPicture(wallpaper: theme.look.wallpaper, size: CGSize(width: 48, height: 30), pixels: CGSize(width: 192, height: 120))
                .clipShape(.rect(cornerRadius: 6))
            Text(theme.name).lineLimit(1)
            Spacer(minLength: 0)
            if isApplied {
                Image(systemName: "checkmark")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("On this Mac now")
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}
