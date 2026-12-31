import SwiftUI

/// The animals that live on each Dock.
///
/// They are solid, and drawn by the graphics processor as they move. A sleeping cat is
/// drawn less often than a jumping one, and nothing is drawn while the Dock is hidden.
struct Companions: NSViewRepresentable {
    enum Place { case behind, inFront }
    let geometry: DockGeometry
    /// Relative to the icons.
    let place: Place
    let isMoving: Bool
    let hovered: Int?
    let nudges: Nudges
    let cat: CatCoat

    func makeNSView(context: Context) -> CompanionView { CompanionView(place: place, nudges: nudges) }
    func updateNSView(_ view: CompanionView, context: Context) { view.show(geometry, isMoving: isMoving, hovered: hovered, cat: cat) }
}

final class CompanionView: NSView {
    private let place: Companions.Place
    private let nudges: Nudges
    private var geometry: DockGeometry?
    private var isMoving = false
    private var hovered: Int?
    private var cat = CatCoat.calico
    private var residents: [Resident] = []
    /// Everyone is drawn on this one canvas, so nobody can fall out of step with where they are.
    private var canvas: CAMetalLayer?
    private var clock: CADisplayLink?
    private var lastTick = 0.0

    init(place: Companions.Place, nudges: Nudges) {
        self.place = place
        self.nudges = nudges
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        rebuild()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        rebuild()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        // The clock holds on to its view, so it has to be let go of here.
        if newWindow == nil { stopClock() }
    }

    func show(_ geometry: DockGeometry, isMoving: Bool, hovered: Int?, cat: CatCoat) {
        if hovered != self.hovered {
            self.hovered = hovered
            residents.forEach { $0.hovered = hovered }
        }
        guard geometry != self.geometry || isMoving != self.isMoving || cat != self.cat else { return }
        self.cat = cat
        self.geometry = geometry
        self.isMoving = isMoving
        rebuild()
    }

    private func rebuild() {
        guard let geometry, let window, let root = layer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        stopClock()
        root.sublayers?.forEach { $0.removeFromSuperlayer() }
        canvas = nil
        let start = residents.lazy.compactMap { ($0 as? Climber)?.place }.first
        residents = inhabitants(of: geometry, start: start)
        residents.forEach { $0.hovered = hovered }
        // At this size every hair counts, so it is drawn twice as fine where the screen is coarse.
        let scale = window.backingScaleFactor
        guard !residents.isEmpty, let renderer = LivingRenderer.shared else { return }
        let canvas = CAMetalLayer(), fine = max(2, scale)
        canvas.device = renderer.device
        canvas.pixelFormat = .bgra8Unorm
        canvas.isOpaque = false
        canvas.frame = CGRect(origin: .zero, size: geometry.size)
        canvas.contentsScale = fine
        canvas.drawableSize = CGSize(width: (geometry.size.width * fine).rounded(), height: (geometry.size.height * fine).rounded())
        root.addSublayer(canvas)
        self.canvas = canvas
        if isMoving { startClock() } else { renderer.draw(residents.compactMap { $0.still() }, on: canvas, water: water(at: 40)) }
    }

    // MARK: Time

    private func startClock() {
        let clock = displayLink(target: self, selector: #selector(tick))
        clock.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        clock.add(to: .main, forMode: .common)
        self.clock = clock
        lastTick = 0
    }

    private func stopClock() {
        clock?.invalidate()
        clock = nil
    }

    @objc private func tick(_ clock: CADisplayLink) {
        guard let canvas else { return }
        let now = clock.targetTimestamp, elapsed = lastTick == 0 ? 0 : now - lastTick
        lastTick = now
        LivingRenderer.shared?.draw(residents.compactMap { $0.live(at: now, since: elapsed) }, on: canvas, water: water(at: now))
        let wanted = residents.map(\.rate).max() ?? 30
        if clock.preferredFrameRateRange.preferred != wanted { clock.preferredFrameRateRange = CAFrameRateRange(minimum: min(30, wanted), maximum: 60, preferred: wanted) }
    }

    private func water(at time: Double) -> (level: CGFloat, tile: CGFloat, time: Double)? {
        guard let geometry, geometry.style == .pebbles, place == .behind else { return nil }
        return (Dolphin.waterline, geometry.tile, time)
    }

    // MARK: Who lives where

    private func inhabitants(of geometry: DockGeometry, start: Int?) -> [Resident] {
        let feel: (Tap) -> Void = { [nudges] in nudges.feel($0) }, roost = Roost(), last = max(0, geometry.count - 1)
        func spot(_ part: Double) -> Int { Int(Double(last) * part) }
        func climber(_ species: Species) -> Climber { Climber(species, geometry: geometry, start: start, feel: feel) }
        func flyer(_ kind: Flyer.Kind, _ part: Double) -> Flyer { Flyer(kind, geometry: geometry, roost: roost, start: spot(part), feel: feel) }
        switch (geometry.style, place) {
        case (.sill, .inFront):
            var species = Species.cat
            species.coat = cat
            return [climber(species)]
        case (.vine, .inFront): return [climber(.squirrel), flyer(.butterfly, 0.2), flyer(.butterfly, 0.92)]
        case (.crest, .inFront): return [climber(.fox)]
        case (.crest, .behind): return (0..<3).map { Camel(2 - $0, geometry: geometry, feel: feel) }
        case (.slices, .inFront): return [flyer(.bee, 0.3), flyer(.bee, 0.75)]
        case (.ridge, .behind): return [Balloon(geometry: geometry, feel: feel)]
        case (.ridge, .inFront): return [flyer(.bird(.robin), 0.25), flyer(.bird(.bluebird), 0.55), flyer(.bird(.goldfinch), 0.85)]
        case (.pebbles, .behind):
            let pod = Dolphin.Pod(), splash: (CGPoint, CGFloat) -> Void = { [weak self] in self?.splash(at: $0, size: $1) }
            let fish: [(Fauna.Fish, CGFloat, CGFloat)] = [(.clownfish, 0.98, 0.18), (.tang, 1.05, 0.42), (.clownfish, 0.80, 0.63), (.tang, 0.90, 0.86)]
            return fish.map { Swimmer($0.0, size: $0.1, start: $0.2, geometry: geometry, feel: feel) }
                + [Dolphin(size: 1.55, delay: 0, pod: pod, geometry: geometry, splash: splash, feel: feel), Dolphin(size: 1.05, delay: 0.42, pod: pod, geometry: geometry, splash: splash, feel: feel)]
        default: return []
        }
    }

    // MARK: Scenery

    /// Water thrown up where something breaks the surface.
    private func splash(at point: CGPoint, size: CGFloat) {
        guard let root = layer, let geometry else { return }
        let tile = geometry.tile, emitter = CAEmitterLayer()
        emitter.emitterPosition = CGPoint(x: point.x, y: geometry.size.height - point.y)
        emitter.emitterShape = .line
        emitter.emitterSize = CGSize(width: 0.34 * tile * size, height: 1)
        emitter.renderMode = .oldestLast
        let sizes: [(CGFloat, Float, CGFloat)] = [(0.075, 300, 3.1), (0.036, 700, 4.0)]
        emitter.emitterCells = sizes.map { width, rate, speed in
            let drop = CAEmitterCell()
            drop.contents = Self.drop
            drop.birthRate = rate
            drop.lifetime = 0.62
            drop.lifetimeRange = 0.22
            drop.velocity = speed * tile * size * 0.62
            drop.velocityRange = drop.velocity * 0.55
            drop.emissionLongitude = .pi / 2
            drop.emissionRange = 0.95
            drop.yAcceleration = -11 * tile
            drop.scale = width * tile / 32
            drop.scaleRange = drop.scale * 0.6
            drop.alphaSpeed = -1.3
            return drop
        }
        emitter.beginTime = CACurrentMediaTime()
        root.addSublayer(emitter)
        Task {
            try? await Task.sleep(for: .milliseconds(90))
            emitter.birthRate = 0
            try? await Task.sleep(for: .seconds(1))
            emitter.removeFromSuperlayer()
        }
    }

    private static let drop: CGImage? = {
        let renderer = ImageRenderer(content: Circle().fill(RadialGradient(colors: [.white, Color(0xD8F4F6, 0.92), Color(0x8FD9E0, 0.55)], center: UnitPoint(x: 0.4, y: 0.35), startRadius: 0, endRadius: 17)).frame(width: 32, height: 32))
        return renderer.cgImage
    }()
}
