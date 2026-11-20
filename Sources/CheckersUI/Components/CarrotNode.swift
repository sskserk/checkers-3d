import SceneKit

/// A cartoon carrot that sprouts out of the ground and can be eaten in bites.
/// The origin is at ground level; the carrot stands tip-down, about 0.6 units tall with its leaves.
public final class CarrotNode: SCNNode {
    /// Set once a rabbit is on its way, so only one rabbit goes for it.
    var isClaimed = false

    private let plant = SCNNode()   // root + leaves; scaled while growing and being eaten

    public override init() {
        super.init()
        name = "carrot"
        addChildNode(plant)
        build()
        plant.scale = SCNVector3(0.01, 0.01, 0.01)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    private func build() {
        let orange = Materials.glossy(.hex(0xF28C28), shininess: 35)
        let ridge = Materials.matte(.hex(0xD9731A))
        let green = Materials.glossy(.hex(0x4CAF50), shininess: 20)

        let root = SCNCone(topRadius: 0.09, bottomRadius: 0.012, height: 0.38)
        root.radialSegmentCount = 24
        root.materials = [orange]
        let rootNode = SCNNode(geometry: root)
        rootNode.position.y = 0.19
        plant.addChildNode(rootNode)

        // A few ridges around the root.
        for (y, radius) in [(0.3, 0.072), (0.2, 0.05), (0.11, 0.03)] as [(CGFloat, CGFloat)] {
            let ring = SCNTorus(ringRadius: radius, pipeRadius: 0.008)
            ring.materials = [ridge]
            let ringNode = SCNNode(geometry: ring)
            ringNode.position.y = y
            plant.addChildNode(ringNode)
        }

        // Leafy top: a fan of stems.
        for (index, angle) in stride(from: 0.0, to: 2 * Double.pi, by: 2 * Double.pi / 5).enumerated() {
            let stem = SCNCapsule(capRadius: 0.022, height: index % 2 == 0 ? 0.26 : 0.2)
            stem.materials = [green]
            let pivot = SCNNode()
            pivot.position.y = 0.38
            pivot.eulerAngles = SCNVector3(0.35 * CGFloat(cos(angle)), 0, 0.35 * CGFloat(sin(angle)))
            let stemNode = SCNNode(geometry: stem)
            stemNode.position.y = stem.height / 2
            pivot.addChildNode(stemNode)
            plant.addChildNode(pivot)
        }
    }

    /// Sprouts with a puff of dirt, grows up with a little overshoot, then calls `completion` (main queue).
    public func grow(duration: TimeInterval = 1.6, completion: (() -> Void)? = nil) {
        parent?.play(Effects.captureBurst(color: .hex(0x7A5230)), at: position)
        let grow = SCNAction.customAction(duration: duration) { node, elapsed in
            let t = elapsed / CGFloat(duration)
            // Leaves first (wide), then the root pushes up (tall), with a springy finish.
            let width = min(1, t * 2.2)
            let height = t < 0.85 ? t / 0.85 * 1.12 : 1.12 - (t - 0.85) / 0.15 * 0.12
            node.scale = SCNVector3(width, max(height, 0.01), width)
        }
        plant.runAction(grow) { onMain { completion?() } }
        plant.runAction(.repeatForever(.sequence([
            .rotateTo(x: 0, y: 0, z: 0.06, duration: 0.8, usesShortestUnitArc: true),
            .rotateTo(x: 0, y: 0, z: -0.06, duration: 0.8, usesShortestUnitArc: true),
        ])), forKey: "sway")
    }

    /// Shrinks in three bites over `duration`, then disappears and calls `completion` (main queue).
    public func beEaten(duration: TimeInterval = 1.5, completion: (() -> Void)? = nil) {
        plant.removeAction(forKey: "sway")
        let bite = duration / 3
        var steps: [SCNAction] = []
        for (from, to) in [(1.0, 0.66), (0.66, 0.36), (0.36, 0.0)] as [(CGFloat, CGFloat)] {
            let chomp = SCNAction.customAction(duration: bite) { node, elapsed in
                let t = elapsed / CGFloat(bite)
                let h = from + (to - from) * min(t * 3, 1)   // quick bite, then a pause
                let wobble = sin(t * .pi * 6) * 0.08 * (1 - t)
                node.scale = SCNVector3(1 + wobble, max(h, 0.01), 1 - wobble)
            }
            steps.append(chomp)
        }
        plant.runAction(.sequence(steps)) { [weak self] in
            onMain {
                self?.removeFromParentNode()
                completion?()
            }
        }
    }
}

/// Grows a carrot at a random free spot on the frame every so often; the nearest free rabbit comes to eat it.
public final class CarrotGardenNode: SCNNode {
    /// Seconds between carrots (randomized within the range). `nil` stops planting.
    public var growInterval: ClosedRange<TimeInterval>? = 12...20

    private weak var rabbits: RabbitTroupeNode?
    private let size = max(1, BoardNode.scaleFactor * 0.9) * 1.4   // a bit chunkier than life, to read from afar

    public init(board: BoardNode, rabbits: RabbitTroupeNode) {
        self.rabbits = rabbits
        super.init()
        name = "garden"
        board.addChildNode(self)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    public func start() {
        guard let range = growInterval else { return }
        runAction(.sequence([.wait(duration: TimeInterval.random(in: range)), .run { [weak self] _ in
            onMain {
                self?.plant()
                self?.start()
            }
        }]), forKey: "nextCarrot")
    }

    /// Grows one carrot now, then sends a rabbit for it.
    public func plant() {
        guard let rabbits else { return }
        let occupied = rabbits.dancers.compactMap(\.parent).map(\.position) + rabbits.obstacles()
            + childNodes.map(\.position)
        let carrot = CarrotNode()
        carrot.position = FrameTrack.randomSpot(avoiding: occupied, spacing: 1.6 * BoardNode.scaleFactor)
        carrot.scale = SCNVector3(size, size, size)
        addChildNode(carrot)
        carrot.grow { [weak self] in self?.sendRabbit(to: carrot) }
    }

    /// Keeps trying until some rabbit is free to come and eat.
    private func sendRabbit(to carrot: CarrotNode) {
        guard carrot.parent != nil, !carrot.isClaimed, let rabbits else { return }
        if !rabbits.eat(carrot) {
            carrot.runAction(.sequence([.wait(duration: 1.5), .run { [weak self] _ in
                onMain { self?.sendRabbit(to: carrot) }
            }]))
        }
    }
}
