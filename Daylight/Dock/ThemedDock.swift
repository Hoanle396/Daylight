import SwiftUI

/// Daylight's own Dock. The preview draws it small; the Mac gets it full size.
struct ThemedDock: View {
    let geometry: DockGeometry
    let items: [DockContents.Item]
    let look: Look
    let hovered: Int?
    var isMoving = true
    /// Left out in previews, where the icons are only a picture.
    var actions: DockActions?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opening: Set<String> = []
    @State private var nudges = Nudges()
    @AppStorage(CatCoat.key) private var cat = CatCoat.calico

    var body: some View {
        ZStack(alignment: .topLeading) {
            DockGround(geometry: geometry, layer: .back)
            companions(.behind)
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in icon(item, at: index) }
            DockGround(geometry: geometry, layer: .front)
            runningLights
            companions(.inFront).zIndex(1.5)
            if let hovered, items.indices.contains(hovered) { name(of: items[hovered], at: hovered) }
        }
        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        .animation(reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.28), value: hovered)
    }

    private func companions(_ place: Companions.Place) -> some View {
        Companions(geometry: geometry, place: place, isMoving: isMoving && look.animatesDock && !reduceMotion, hovered: hovered, nudges: nudges, cat: cat)
            .frame(width: geometry.size.width, height: geometry.size.height)
    }

    @ViewBuilder private func icon(_ item: DockContents.Item, at index: Int) -> some View {
        let slot = geometry.slot(index), isLit = hovered == index, tile = geometry.tile, swell = geometry.swell(at: index, hovered: hovered, onlyHovered: reduceMotion)
        let hops = opening.contains(item.id) && !item.isRunning && !reduceMotion
        let glyph = AppGlyph(item: item, style: look.dock, index: index, side: tile * geometry.iconScale, isLit: isLit, finish: look.finish)
            .modifier(Hop(isOn: hops, height: tile * 0.45))
            .modifier(Nudged(nudge: nudges.latest[index]))
            .scaleEffect(1 + DockGeometry.growth * swell.amount, anchor: .bottom)
            .rotationEffect(.radians(slot.angle * (1 - swell.amount)))
        Group {
            if let actions {
                Button {
                    actions.open(item)
                    guard item.kind == .app, !item.isRunning else { return }
                    opening.insert(item.id)
                    Task { try? await Task.sleep(for: .seconds(12)); opening.remove(item.id) }
                } label: { glyph.contentShape(.rect) }
                    .buttonStyle(.plain)
                    .contextMenu { DockMenu(item: item, actions: actions) }
                    .accessibilityLabel(item.name)
                    .accessibilityValue(item.isRunning ? "Running" : "")
            } else {
                glyph
            }
        }
        .position(x: slot.center.x + swell.push * tile, y: slot.center.y - geometry.lift * tile * swell.amount)
        .zIndex(swell.amount)
    }

    /// A small light under each running app, set into whatever the Dock is made of.
    private var runningLights: some View {
        ForEach(Array(items.enumerated()).filter(\.element.isRunning), id: \.element.id) { index, _ in
            Capsule().fill(Color(0xFFF3D2))
                .shadow(color: Color(0xFFC861), radius: geometry.tile * 0.06)
                .frame(width: geometry.tile * 0.17, height: geometry.tile * 0.055)
                .position(x: geometry.slot(index).center.x, y: lightHeight(at: index))
        }
        .allowsHitTesting(false)
    }

    private func lightHeight(at index: Int) -> CGFloat {
        let bottom = geometry.size.height, tile = geometry.tile
        return switch look.dock {
        case .sill, .ridge: bottom - 0.27 * tile
        case .pebbles, .crest: bottom - 0.12 * tile
        case .slices: bottom - 0.09 * tile
        case .vine: geometry.slot(index).center.y + 0.60 * tile
        }
    }

    private func name(of item: DockContents.Item, at index: Int) -> some View {
        let slot = geometry.slot(index), size = max(8, min(13, geometry.tile * 0.26))
        return Text(item.name)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .foregroundStyle(Color(look.dock.text))
            .padding(.horizontal, size * 0.8)
            .padding(.vertical, size * 0.35)
            .background(Color(.cream), in: .capsule)
            .shadow(color: .black.opacity(0.18), radius: 4, y: 1)
            .fixedSize()
            .position(x: slot.center.x, y: max(size, slot.center.y - geometry.tile * ((look.dock == .slices ? 1.14 : 0.90) + geometry.lift) - size * 0.8))
            .zIndex(2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.opacity)
    }
}

/// The last thing each icon felt from the animals playing on it.
@Observable
final class Nudges {
    struct Nudge: Equatable { var count = 0; var press: CGFloat = 0; var push: CGFloat = 0 }
    private(set) var latest: [Int: Nudge] = [:]

    func feel(_ tap: Tap) {
        var nudge = latest[tap.icon] ?? Nudge()
        nudge.count += 1
        switch tap.kind {
        case .press(let weight): (nudge.press, nudge.push) = (0.065 * weight, 0)
        case .push(let force): (nudge.press, nudge.push) = (0, force * 0.13)
        }
        latest[tap.icon] = nudge
    }
}

/// Gives under a weight, or rocks when pushed, and settles.
private struct Nudged: ViewModifier {
    let nudge: Nudges.Nudge?

    func body(content: Content) -> some View {
        let nudge = nudge ?? .init()
        content.keyframeAnimator(initialValue: CGPoint.zero, trigger: nudge.count) { view, give in
            view.scaleEffect(x: 1 + give.y * 0.5, y: 1 - give.y, anchor: .bottom).rotationEffect(.radians(give.x), anchor: .bottom)
        } keyframes: { _ in
            KeyframeTrack(\.x) {
                CubicKeyframe(nudge.push, duration: 0.09)
                SpringKeyframe(0, duration: 0.55, spring: .init(duration: 0.28, bounce: 0.55))
            }
            KeyframeTrack(\.y) {
                CubicKeyframe(nudge.press, duration: 0.10)
                SpringKeyframe(0, duration: 0.45, spring: .init(duration: 0.26, bounce: 0.45))
            }
        }
    }
}

/// Jumps in place while an app opens.
private struct Hop: ViewModifier {
    let isOn: Bool
    let height: CGFloat

    func body(content: Content) -> some View {
        // A phase animator never rests, even with one phase, so it is only there while needed.
        if isOn {
            content.phaseAnimator([0, 1]) { view, phase in
                view.offset(y: -phase * height)
            } animation: { $0 == 1 ? .easeOut(duration: 0.28) : .easeIn(duration: 0.28) }
        } else { content }
    }
}

/// What clicking things in the Dock does.
struct DockActions {
    var open: (DockContents.Item) -> Void = { item in
        if item.kind == .app {
            NSWorkspace.shared.openApplication(at: item.url, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    func running(_ item: DockContents.Item) -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first { $0.bundleURL?.path == item.url.path }
    }
}

struct DockMenu: View {
    let item: DockContents.Item
    let actions: DockActions

    var body: some View {
        Button("Open") { actions.open(item) }
        if item.kind != .trash { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) } }
        if let app = actions.running(item) {
            Divider()
            Button("Hide") { app.hide() }
            Button("Quit") { app.terminate() }
        }
    }
}
