import AppKit
import Testing
@testable import Daylight

// These never change the Mac: they read settings, compile scripts without running
// them, and keep their files in a temporary folder.

private func temporaryFolder() -> URL { .temporaryDirectory.appending(path: "DaylightTests-\(UUID().uuidString)") }

private func snapshot(_ edge: SystemDock.Edge) -> Snapshot {
    Snapshot(dock: SystemDock(edge: edge, hides: false), appearance: .dark, switchesAppearanceAutomatically: false, showsDesktopItems: true)
}

@Suite struct SystemSettings {
    @Test func scriptCompiles() throws {
        let source = try #require(Mac.script(dock: .outOfTheWay, from: SystemDock(edge: .bottom, hides: false), appearance: .light, from: .dark))
        #expect(source.contains("set autohide to true") && source.contains("set screen edge to left") && source.contains("set dark mode to false"))
        var failure: NSDictionary?
        #expect(NSAppleScript(source: source)?.compileAndReturnError(&failure) == true, "\(failure ?? [:])")
    }

    @Test func nothingToDoMeansNoScript() {
        #expect(Mac.script(dock: .outOfTheWay, from: .outOfTheWay, appearance: .light, from: .light) == nil)
    }

    @Test func dockIsReadWithSystemDefaults() {
        #expect(SystemDock { _ in nil } == SystemDock(edge: .bottom, hides: false))
        let stored: [String: Any] = ["orientation": "right", "autohide": 1]
        #expect(SystemDock { stored[$0] } == SystemDock(edge: .right, hides: true))
    }
}

@Suite struct Startup {
    @Test func tellsStartingUpFromBeingOpened() {
        let now = Date()
        #expect(LoginItem.isRightAfterLogin(finderOpened: now.addingTimeInterval(-8), now: now))
        #expect(!LoginItem.isRightAfterLogin(finderOpened: nil, now: now))
        #expect(!LoginItem.isRightAfterLogin(finderOpened: now.addingTimeInterval(-600), now: now))
    }

    @Test func knowsWhenFinderOpened() throws {
        let finder = try #require(NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first)
        let started = try #require(LoginItem.started(finder.processIdentifier))
        #expect(started < .now && started > .now.addingTimeInterval(-86400 * 365))
        #expect(LoginItem.started(-1) == nil)
    }
}

@Suite struct Saving {
    @Test func looksSavedBeforeGlassStillOpen() throws {
        let old = #"{"hidesDock":false,"wallpaper":{"art":{"_0":"shallows"}},"showsApps":true,"dockSize":58,"keepsIconColors":false,"animatesDock":true,"dock":"pebbles","appearance":"light","showsDesktopItems":true,"showsClock":true}"#
        var look = try JSONDecoder().decode(Look.self, from: Data(old.utf8))
        #expect(look.dock == .pebbles && look.finish == .solid)
        for finish in IconFinish.allCases {
            look.finish = finish
            #expect(try JSONDecoder().decode(Look.self, from: JSONEncoder().encode(look)).finish == finish)
        }
    }

    @Test func originalLookIsKeptUntilRestored() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = Library(folder: folder)
        try library.keepOriginal(snapshot(.right))
        try library.keepOriginal(snapshot(.left))
        #expect(Library(folder: folder).original?.dock.edge == .right)
    }

    @Test func themesAndAppsSurviveRelaunch() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = Library(folder: folder)
        library.selection = "dune"
        library.look.dock = .slices
        #expect(library.isEdited)
        library.saveAsNew(named: "Mine")
        #expect(!library.isEdited)
        library.setDesktopApps([URL(filePath: "/System/Applications/Notes.app")])
        let reopened = Library(folder: folder)
        #expect(reopened.saved.map(\.name) == ["Mine"] && reopened.saved.first?.look.dock == .slices)
        #expect(reopened.desktopItems.map(\.url.path) == ["/System/Applications/Notes.app"])
    }

    @Test func quittingLosesNothing() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = Library(folder: folder)
        library.selection = "citrus"
        library.look.dockSize = 41
        library.look.finish = .glass
        library.selection = "dune"
        library.look.showsClock = false
        library.remember()
        let reopened = Library(folder: folder)
        #expect(reopened.selection == "dune" && !reopened.look.showsClock && reopened.isEdited)
        reopened.selection = "citrus"
        #expect(reopened.look.dockSize == 41 && reopened.look.finish == .glass)
    }

    @Test func theFirstTimeItOpensOnWhatIsOnTheMac() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var look = try #require(Theme.builtIns.first { $0.id == "ridgeline" }).look
        look.dockSize = 32
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(look).write(to: folder.appending(path: "applied.json"))
        let library = Library(folder: folder)
        #expect(library.selection == "ridgeline" && library.look == look && library.look == library.applied)
    }

    @Test func unreadableThemesAreSetAside() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appending(path: "themes.json"))
        #expect(Library(folder: folder).saved.isEmpty)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(names.count == 1 && names[0].contains("unreadable"))
    }
}

@Suite struct Icons {
    /// A square of `ink` in the middle of a tile of `background`, both from 0 to 1.
    private func icon(background: CGFloat, ink: CGFloat) -> CGImage {
        let context = CGContext(data: nil, width: 200, height: 200, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for (level, rect) in [(background, CGRect(x: 0, y: 0, width: 200, height: 200)), (ink, CGRect(x: 70, y: 70, width: 60, height: 60))] {
            context.setFillColor(CGColor(srgbRed: level, green: level, blue: level, alpha: 1)); context.fill(rect)
        }
        return context.makeImage()!
    }

    @Test(arguments: [(0.2, 0.9), (1.0, 0.3)]) func artworkIsLiftedOffDarkAndWhiteTilesAlike(background: Double, ink: Double) throws {
        let drawing = NSBitmapImageRep(cgImage: try #require(IconSheet.drawing(of: icon(background: background, ink: ink))))
        #expect(try #require(drawing.colorAt(x: 100, y: 100)).alphaComponent > 0.95)
        #expect(try #require(drawing.colorAt(x: 20, y: 20)).alphaComponent < 0.05)
    }
}

@Suite struct Wallpapers {
    @Test(arguments: WallpaperArt.allCases) func everySceneIsInTheApp(art: WallpaperArt) throws {
        let picture = try #require(art.render(width: 320, height: 180))
        #expect(picture.width == 320 && picture.height == 180)
        let front = art.renderForeground(width: 320, height: 180)
        #expect((front != nil) == art.hasForeground)
        if let front {
            // Sky lets the clock through at the top, and the land hides it at the bottom.
            let bitmap = NSBitmapImageRep(cgImage: front)
            #expect(try #require(bitmap.colorAt(x: 160, y: 4)).alphaComponent < 0.05)
            #expect(try #require(bitmap.colorAt(x: 160, y: 150)).alphaComponent > 0.95)
        }
    }

    @Test func aReplacedPictureCanBeFoundAgain() async throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let wallpapers = folder.appending(path: "Wallpapers")
        let photo = Picture(url: URL(filePath: "/Users/a/Downloads/photo~1.jpg"), scaling: 3, allowsClipping: true, fill: [0.1, 0.2, 0.3])
        #expect(photo.key == photo.key && photo.key != Picture(url: photo.url, scaling: 1).key)
        #expect(WallpaperFile.replacedKey(in: photo.url, folder: wallpapers) == nil)
        let first = try await WallpaperFile.url(for: .art(.dune), pixels: CGSize(width: 320, height: 200), replacing: photo.key, in: wallpapers)
        #expect(WallpaperFile.replacedKey(in: first, folder: wallpapers) == photo.key)
        // Changing theme carries the key along.
        let second = try await WallpaperFile.url(for: .art(.citrus), pixels: CGSize(width: 320, height: 200), replacing: photo.key, in: wallpapers)
        #expect(first != second && WallpaperFile.replacedKey(in: second, folder: wallpapers) == photo.key)
        #expect(FileManager.default.fileExists(atPath: second.path))
    }
}

@Suite struct FullScreen {
    private func check(_ windows: [CGRect], notch: CGFloat = 0, asked: Bool = false, before: Bool = false) -> Bool {
        FullScreenWatcher.isFullScreen(windows: windows, screen: CGSize(width: 1800, height: 1169), notch: notch, dockIsAskedToHide: asked, before: before)
    }

    @Test func ordinaryAndZoomedWindowsLeaveTheDockAlone() {
        #expect(!check([]))
        #expect(!check([CGRect(x: 100, y: 80, width: 900, height: 600)], asked: true))
        #expect(!check([CGRect(x: 0, y: 30, width: 1800, height: 1139)]))
        #expect(!check([CGRect(x: 0, y: 38, width: 1800, height: 1131)], notch: 38))
        // Full screen on the display to the right.
        #expect(!check([CGRect(x: 1800, y: 0, width: 1800, height: 1169)], asked: true))
    }

    /// Plays readings into the gate every 80 ms and returns each change of answer, with its time.
    private func answers(spaceChangesAt changes: [Double], until end: Double, isCovered: (Double) -> Bool) -> [(isFull: Bool, time: Double)] {
        var gate = FullScreenGate(), answers: [(Bool, Double)] = [], changes = changes
        for time in stride(from: 0, to: end, by: 0.08) {
            while let change = changes.first, time >= change { gate.spaceChanged(at: change); changes.removeFirst() }
            let before = gate.isFullScreen
            gate.read(isCovered: isCovered(time), at: time)
            if gate.isFullScreen != before { answers.append((gate.isFullScreen, time)) }
        }
        return answers
    }

    @Test func aRealSwipeThereAndBackChangesTheAnswerOnceEachWay() {
        // Recorded on a 2560 x 1440 display: seconds, and where the full screen window was.
        let recording: [(Double, CGFloat)] = [
            (0, 2624), (0.23, 1839), (0.26, 1361), (0.29, 968), (0.37, 457), (0.45, 234), (0.57, 67), (0.72, 12), (0.93, 1), (0.98, 0),
            (3.09, 192), (3.13, 521), (3.17, 831), (3.21, 1426), (3.29, 1961), (3.41, 2613), (3.53, 2664), (3.97, 2625), (4.03, 9999),
        ]
        let answers = answers(spaceChangesAt: [0.98, 4.03], until: 7) { time in
            let x = recording.last { $0.0 <= time }!.1
            return FullScreenWatcher.isFullScreen(windows: [CGRect(x: x, y: 0, width: 2560, height: 1440)], screen: CGSize(width: 2560, height: 1440), notch: 0, dockIsAskedToHide: false, before: false)
        }
        #expect(answers.map(\.isFull) == [true, false])
        // Gone before the full screen app has fully arrived, and back as the desktop does.
        #expect(answers[0].time < 0.5 && (4.0...4.2).contains(answers[1].time))
    }

    @Test func aBlinkDuringTheSlideDoesNotBringTheDockBack() {
        // Covered, clear for a moment, covered again: it hides once.
        #expect(answers(spaceChangesAt: [0.4], until: 3) { !(0.3..<0.8).contains($0) }.map(\.isFull) == [true])
        #expect(answers(spaceChangesAt: [], until: 4) { !(0.1..<1.3).contains($0) }.map(\.isFull) == [true])
    }

    @Test func leavingFullScreenBringsItBackOnce() {
        #expect(answers(spaceChangesAt: [1], until: 4) { $0 < 1 }.map(\.isFull) == [true, false])
        #expect(answers(spaceChangesAt: [], until: 4) { $0 < 1 }.map(\.isFull) == [true, false])
    }

    @Test func fullScreenHidesIt() {
        #expect(check([CGRect(x: 0, y: 0, width: 1800, height: 1169)]))
        let besideCamera = [CGRect(x: 0, y: 38, width: 1800, height: 1131)]
        #expect(check(besideCamera, notch: 38, asked: true))
        #expect(check(besideCamera, notch: 38, before: true))
    }
}

/// The same animal every time, so a failure can be looked into.
private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@Suite struct Animals {
    /// Nothing alive changes its mind sixty times a second. A part that jumps from one frame
    /// to the next is a joint that has flipped, or a move that starts from the wrong place.
    @Test(arguments: [DockStyle.sill, .vine, .crest]) func noPartOfThemJumps(style: DockStyle) {
        let geometry = DockGeometry(style: style, count: 12, split: 10, size: 62, room: 1400), species: Species = style == .sill ? .cat : style == .vine ? .squirrel : .fox
        let climber = Climber(species, geometry: geometry, start: 6) { _ in }
        var last: [CGPoint] = [], before: [CGPoint] = [], worst: CGFloat = 0
        for frame in 0..<(60 * 90) {
            guard let portrait = climber.live(at: 1000 + Double(frame) / 60, since: frame == 0 ? 0 : 1 / 60) else { continue }
            let parts = portrait.shapes.map { CGPoint(x: portrait.root.x + CGFloat($0.a.x) * portrait.unit, y: portrait.root.y - CGFloat($0.a.y) * portrait.unit) }
            // Eyes close with fewer shapes than they open with.
            if parts.count == last.count, parts.count == before.count {
                for index in parts.indices { worst = max(worst, hypot(parts[index].x - 2 * last[index].x + before[index].x, parts[index].y - 2 * last[index].y + before[index].y)) }
            }
            (before, last) = (last, parts)
        }
        #expect(worst < 9, "\(species.kind) jumps by \(worst) points")
    }

    @Test func theyCanBeDrawn() {
        #expect(LivingRenderer.shared != nil)
        // Pixels only look at the shapes near them, but there has to be room for all of those.
        for species in [Species.cat, .squirrel, .fox] {
            var mind = mind(species, seed: 4)
            for _ in 0..<40 {
                let beat = mind.next(), shapes = Quadruped.sculpture(species, beat.pose(CGFloat(beat.seconds) / 2)).shapes
                #expect(shapes.allSatisfy { shape in (0..<4).allSatisfy { shape.a[$0].isFinite && shape.b[$0].isFinite } }, "\(species.kind) \(beat.name)")
            }
        }
    }

    private func mind(_ species: Species, seed: UInt64) -> CritterMind<Seeded> {
        CritterMind(species: species, perches: (0..<12).map { Perch(point: CGPoint(x: CGFloat($0) * 70, y: CGFloat($0 % 3) * 6), icon: $0) }, start: 6, tile: 60, random: Seeded(state: seed))
    }

    @Test(arguments: 1...3) func oneMoveRunsIntoTheNextWithoutAJump(seed: UInt64) {
        for species in [Species.cat, .squirrel, .fox] {
            var mind = mind(species, seed: seed), last: (name: String, pose: CritterPose)?
            for step in 0..<150 {
                var beat = mind.next(attention: step % 11 == 5 ? 300 : nil)
                if step % 17 == 3, beat.name == "watch" { mind.interrupt(beat, at: 1); beat.seconds = 1 }
                let first = beat.pose(0)
                if let last {
                    let a = last.pose.stance, b = first.stance, seam = "\(species.kind): \(last.name) to \(beat.name)"
                    #expect(hypot(first.root.x - last.pose.root.x, first.root.y - last.pose.root.y) < 0.5, "\(seam)")
                    for (p, q) in [(a.hip, b.hip), (a.shoulder, b.shoulder), (a.head, b.head), (a.fore.0, b.fore.0), (a.hind.0, b.hind.0), (a.tail.2, b.tail.2)] {
                        #expect(hypot(p.x - q.x, p.y - q.y) < 0.02, "\(seam)")
                    }
                    #expect(abs(first.facing - last.pose.facing) < 0.01 && abs(first.tilt - last.pose.tilt) < 0.02 && abs(first.look - last.pose.look) < 0.05, "\(seam)")
                }
                last = (beat.name, beat.pose(CGFloat(beat.seconds)))
            }
        }
    }

    @Test func pawsDoNotSlideWhenItWalks() {
        var mind = mind(.cat, seed: 5), slides = 0, readings = 0
        let unit = 60 * Species.cat.size
        for _ in 0..<200 {
            let beat = mind.next()
            guard beat.name == "walk" else { continue }
            for step in 0..<Int((beat.seconds - 1.4) * 60) {
                let now = beat.pose(1.2 + CGFloat(step) / 60), next = beat.pose(1.2 + CGFloat(step + 1) / 60)
                for (a, b) in [(now.stance.hind.0, next.stance.hind.0), (now.stance.fore.0, next.stance.fore.0)] {
                    // On the ground means low, and it stays low.
                    let floor = (now.root.y + a.y * unit) - (next.root.y + b.y * unit)
                    guard abs(floor) < 0.05, a.y > -0.01 || abs(a.y - b.y) < 0.0005 else { continue }
                    readings += 1
                    if abs((now.root.x + now.facing * a.x * unit) - (next.root.x + next.facing * b.x * unit)) > 0.35 { slides += 1 }
                }
            }
        }
        #expect(readings > 500 && Double(slides) / Double(max(1, readings)) < 0.06, "\(slides) of \(readings)")
    }

    @Test func itStaysOnTheDockAndLandsWhenTheIconFeelsIt() {
        var mind = mind(.cat, seed: 9), names: Set<String> = []
        for _ in 0..<400 {
            let beat = mind.next()
            names.insert(beat.name)
            #expect((0..<12).contains(mind.at))
            for tap in beat.taps {
                #expect(tap.time > 0 && tap.time < beat.seconds)
                if case .press = tap.kind { #expect(abs(beat.pose(CGFloat(tap.time)).root.x - CGFloat(tap.icon) * 70) < 1) }
            }
        }
        #expect(names == ["hop", "run", "walk", "pounce", "watch", "wash", "nap", "stretch", "bat"])
    }
}

@Suite struct Dropping {
    private let trash = DockContents.Item(kind: .trash, url: .homeDirectory.appending(path: ".Trash"))
    private let file = URL(filePath: "/tmp/report.txt")

    @Test func eachItemHasItsOwnUseForFiles() {
        let app = DockContents.Item(kind: .app, url: URL(filePath: "/System/Applications/TextEdit.app"))
        #expect(DockDrop([file], on: trash, wantsCopy: false) == .trash)
        #expect(DockDrop([URL(filePath: "/")], on: trash, wantsCopy: false) == .eject)
        #expect(DockDrop([file, URL(filePath: "/")], on: trash, wantsCopy: false) == nil)
        #expect(DockDrop([file], on: app, wantsCopy: false, canOpen: { _, _ in true }) == .open(app: app.url))
        #expect(DockDrop([file], on: app, wantsCopy: false, canOpen: { _, _ in false }) == nil)
        #expect(DockDrop([], on: trash, wantsCopy: false) == nil)
    }

    @Test func theSourceIsNeverAskedToDelete() {
        #expect(DockDrop.trash.operation(allowed: .every) == .generic)
        #expect(DockDrop.trash.operation(allowed: [.delete]) == [])
        #expect(DockDrop.trash.operation(allowed: [.delete, .copy]) == .copy)
    }

    @Test func foldersTakeFilesButNeverReplaceOne() async throws {
        let root = temporaryFolder(), folder = root.appending(path: "Folder")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let item = DockContents.Item(kind: .folder, url: folder), note = root.appending(path: "note.txt")
        try Data("new".utf8).write(to: note)
        #expect(DockDrop([note], on: item, wantsCopy: true) == .copy(folder: folder))
        #expect(DockDrop([folder], on: item, wantsCopy: false) == nil)
        #expect(DockDrop([folder.appending(path: "inside.txt")], on: item, wantsCopy: false) == nil)

        let drop = try #require(DockDrop([note], on: item, wantsCopy: false))
        #expect(drop == .move(folder: folder))
        try Data("old".utf8).write(to: folder.appending(path: "note.txt"))
        await #expect(throws: (any Error).self) { try await drop.perform([note]) }
        #expect(try String(contentsOf: folder.appending(path: "note.txt"), encoding: .utf8) == "old")
        #expect(FileManager.default.fileExists(atPath: note.path))

        try FileManager.default.removeItem(at: folder.appending(path: "note.txt"))
        try await drop.perform([note])
        #expect(!FileManager.default.fileExists(atPath: note.path))
        #expect(try String(contentsOf: folder.appending(path: "note.txt"), encoding: .utf8) == "new")
    }
}

@Suite struct Layout {
    @Test(arguments: DockStyle.allCases) func everyIconCanBePointedAt(style: DockStyle) {
        let geometry = DockGeometry(style: style, count: 21, size: 54, room: 2000)
        for index in 0..<21 { #expect(geometry.index(at: geometry.slot(index).center) == index) }
        #expect(geometry.index(at: CGPoint(x: -40, y: 100)) == nil)
        let split = DockGeometry(style: style, count: 21, split: 18, size: 54, room: 2000)
        for index in 0..<21 { #expect(split.index(at: split.slot(index).center) == index) }
        #expect(split.slot(18).center.x - split.slot(17).center.x > geometry.slot(18).center.x - geometry.slot(17).center.x + 20)
        #expect(geometry.index(at: CGPoint(x: geometry.slot(4).center.x, y: 0)) == nil)
    }

    @Test(arguments: DockStyle.allCases) func longDocksShrinkToFit(style: DockStyle) {
        #expect(DockGeometry(style: style, count: 4, size: 60, room: 1400).tile == 60)
        let long = DockGeometry(style: style, count: 60, size: 60, room: 1400)
        #expect(long.tile < 60 && long.size.width <= 1400.001)
    }

    @Test(arguments: WallpaperArt.allCases) func desktopAppsStayOnScreenAndApart(art: WallpaperArt) {
        for size in [CGSize(width: 2560, height: 1440), CGSize(width: 1512, height: 982)] {
            let spots = DesktopApps.spots(for: .art(art), size: size)
            #expect(spots.count == DesktopApps.limit)
            for (index, spot) in spots.enumerated() {
                #expect(CGRect(origin: .zero, size: size).insetBy(dx: 60, dy: 60).contains(spot), "\(art) \(index) at \(spot)")
                for other in spots[(index + 1)...] { #expect(hypot(spot.x - other.x, spot.y - other.y) > DesktopApps.side(on: size) * 1.7, "\(art) \(index)") }
            }
        }
    }
}
