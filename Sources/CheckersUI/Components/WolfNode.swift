import SceneKit

/// A cartoon wolf built from primitives, with idle, walk and head-nudge animations.
/// Front faces +z; the origin is between its feet. About 0.8 units tall and 1 unit long.
public final class WolfNode: SCNNode {
    public static let furColors: [PlatformColor] = [.hex(0x7A808A), .hex(0x5A6069), .hex(0x8E8578)]

    private let rig = SCNNode()
    private let head = SCNNode()
    private let tail = SCNNode()
    private var legs: [SCNNode] = []   // front-left, front-right, back-left, back-right
    private let idlePhase = CGFloat.random(in: 0..<6)

    public init(fur: PlatformColor = WolfNode.furColors.randomElement()!) {
        super.init()
        name = "wolf"
        addChildNode(rig)
        build(fur: fur)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    // MARK: Geometry

    private func build(fur: PlatformColor) {
        let coat = Materials.glossy(fur, shininess: 12)
        let pale = Materials.glossy(fur.lighter(0.5), shininess: 12)
        let dark = Materials.glossy(.hex(0x1E2228), shininess: 80)
        let amber = Materials.glossy(.hex(0xF2B33D), shininess: 90)
        let inner = Materials.matte(.hex(0xC98B8B))

        @discardableResult
        func part(_ geometry: SCNGeometry, _ material: SCNMaterial, _ pos: SCNVector3, scale: SCNVector3 = SCNVector3(1, 1, 1),
                  euler: SCNVector3 = SCNVector3Zero, in parent: SCNNode) -> SCNNode {
            geometry.materials = [material]
            let node = SCNNode(geometry: geometry)
            node.position = pos
            node.scale = scale
            node.eulerAngles = euler
            parent.addChildNode(node)
            return node
        }

        // Body and chest ruff
        part(SCNSphere(radius: 0.22), coat, SCNVector3(0, 0.44, 0), scale: SCNVector3(0.85, 0.8, 1.55), in: rig)
        part(SCNSphere(radius: 0.15), pale, SCNVector3(0, 0.42, 0.24), scale: SCNVector3(1, 1.1, 0.7), in: rig)

        // Legs (pivot at hip/shoulder so they can swing)
        for (x, z) in [(-0.1, 0.22), (0.1, 0.22), (-0.1, -0.2), (0.1, -0.2)] as [(CGFloat, CGFloat)] {
            let leg = SCNNode()
            leg.position = SCNVector3(x, 0.4, z)
            rig.addChildNode(leg)
            part(SCNCapsule(capRadius: 0.05, height: 0.4), coat, SCNVector3(0, -0.19, 0), in: leg)
            part(SCNSphere(radius: 0.055), pale, SCNVector3(0, -0.37, 0.02), scale: SCNVector3(1, 0.6, 1.3), in: leg)
            legs.append(leg)
        }

        // Head (pivot at the neck so it can nudge)
        head.position = SCNVector3(0, 0.58, 0.32)
        rig.addChildNode(head)
        part(SCNSphere(radius: 0.15), coat, SCNVector3(0, 0.06, 0.04), scale: SCNVector3(1, 0.95, 1), in: head)
        part(SCNCone(topRadius: 0.035, bottomRadius: 0.085, height: 0.2), pale, SCNVector3(0, 0.01, 0.2),
             euler: SCNVector3(CGFloat.pi / 2, 0, 0), in: head)
        part(SCNSphere(radius: 0.03), dark, SCNVector3(0, 0.03, 0.3), in: head)
        for side: CGFloat in [-1, 1] {
            part(SCNSphere(radius: 0.026), amber, SCNVector3(side * 0.065, 0.1, 0.15), in: head)
            part(SCNSphere(radius: 0.013), dark, SCNVector3(side * 0.065, 0.1, 0.172), in: head)
            let ear = part(SCNPyramid(width: 0.1, height: 0.15, length: 0.05), coat, SCNVector3(side * 0.08, 0.17, 0.0),
                           euler: SCNVector3(0, 0, -side * 0.25), in: head)
            part(SCNPyramid(width: 0.055, height: 0.09, length: 0.02), inner, SCNVector3(0, 0.01, 0.02), in: ear)
        }

        // Bushy tail (pivot at the rump so it can wag)
        tail.position = SCNVector3(0, 0.5, -0.32)
        rig.addChildNode(tail)
        let brush = part(SCNCapsule(capRadius: 0.07, height: 0.38), coat, SCNVector3(0, 0, -0.15),
                         euler: SCNVector3(-CGFloat.pi / 2 - 0.5, 0, 0), in: tail)
        part(SCNSphere(radius: 0.06), pale, SCNVector3(0, 0.16, 0), in: brush)
    }

    // MARK: Animations

    /// Standing loop: breathing, a slow tail wag and the occasional look around.
    public func startIdle() {
        removeAction(forKey: "move")
        let rig = self.rig, head = self.head, tail = self.tail, legs = self.legs, phase = idlePhase
        let period: CGFloat = 6
        let idle = SCNAction.customAction(duration: TimeInterval(period)) { _, elapsed in
            let t = (elapsed + phase).truncatingRemainder(dividingBy: period)
            let breath = sin(t * .pi * 2 / 2) * 0.02
            rig.position = SCNVector3Zero
            rig.eulerAngles = SCNVector3Zero
            rig.scale = SCNVector3(1 + breath * 0.5, 1 + breath, 1)
            head.position = SCNVector3(0, 0.58, 0.32)
            head.eulerAngles = SCNVector3(sin(t * .pi * 2 / 3) * 0.06, sin(t * .pi * 2 / period) * 0.45, 0)
            tail.eulerAngles = SCNVector3(0, sin(t * .pi * 2 / 1.5) * 0.35, 0)
            legs.forEach { $0.eulerAngles = SCNVector3Zero }
        }
        runAction(.repeatForever(idle), forKey: "idle")
    }

    /// Trotting gait for `duration` seconds; the caller moves the wolf itself.
    public func performWalkGait(duration: TimeInterval, strides: Int) {
        removeAction(forKey: "idle")
        let rig = self.rig, head = self.head, tail = self.tail, legs = self.legs
        let gait = SCNAction.customAction(duration: duration) { _, elapsed in
            let t = elapsed / CGFloat(duration)
            let swing = sin(t * CGFloat(strides) * .pi * 2)
            rig.position = SCNVector3(0, abs(swing) * 0.04, 0)
            rig.eulerAngles = SCNVector3Zero
            rig.scale = SCNVector3(1, 1, 1)
            head.position = SCNVector3(0, 0.58, 0.32)
            head.eulerAngles = SCNVector3(0.15 + swing * 0.04, 0, 0)   // nose down, on the scent
            tail.eulerAngles = SCNVector3(0.3, swing * 0.2, 0)
            // Diagonal pairs move together, like a trot.
            legs[0].eulerAngles.x = swing * 0.5
            legs[3].eulerAngles.x = swing * 0.5
            legs[1].eulerAngles.x = -swing * 0.5
            legs[2].eulerAngles.x = -swing * 0.5
        }
        runAction(gait, forKey: "move")
    }

    /// Lowers the head and lunges forward. `onContact` fires at the moment of the bump (main queue).
    public func nudge(onContact: @escaping () -> Void, completion: (() -> Void)? = nil) {
        removeAction(forKey: "idle")
        let rig = self.rig, head = self.head, legs = self.legs
        let duration: CGFloat = 0.7
        var fired = false
        let lunge = SCNAction.customAction(duration: TimeInterval(duration)) { _, elapsed in
            let t = elapsed / duration
            // Wind up (lean back), then thrust forward with the head down, then recover.
            let push: CGFloat = t < 0.3 ? -sin(t / 0.3 * .pi / 2) * 0.08
                : t < 0.5 ? -0.08 + (t - 0.3) / 0.2 * 0.33
                : 0.25 * (1 - (t - 0.5) / 0.5)
            rig.position = SCNVector3(0, 0, push)
            rig.eulerAngles = SCNVector3(max(push, 0) * 0.6, 0, 0)
            head.position = SCNVector3(0, 0.58, 0.32 + max(push, 0) * 0.5)
            head.eulerAngles = SCNVector3(0.2 + max(push, 0) * 1.2, 0, 0)
            legs.forEach { $0.eulerAngles = SCNVector3Zero }
            if t >= 0.5 && !fired {
                fired = true
                onMain(onContact)
            }
        }
        runAction(lunge, forKey: "move") { [weak self] in
            onMain {
                self?.startIdle()
                completion?()
            }
        }
    }
}

/// Wolves that live on the board frame and every so often trot over to a rabbit and nudge it,
/// sending it running across the board.
public final class WolfPackNode: SCNNode {
    /// Seconds between hunts (randomized within the range). `nil` stops hunting.
    public var huntInterval: ClosedRange<TimeInterval>? = 8...15
    /// Board-space units per second while trotting.
    public var walkSpeed: CGFloat = 3.2 * BoardNode.scaleFactor / 2

    public private(set) var wolves: [WolfNode] = []
    private weak var troupe: RabbitTroupeNode?
    private var busy = Set<ObjectIdentifier>()
    public init(board: BoardNode, rabbits: RabbitTroupeNode, count: Int = 2) {
        self.troupe = rabbits
        super.init()
        name = "wolves"
        board.addChildNode(self)

        let size = max(1, BoardNode.scaleFactor * 0.9)
        var taken = rabbits.dancers.compactMap(\.parent).map(\.position)
        for index in 0..<count {
            let spot = FrameTrack.randomSpot(avoiding: taken)
            taken.append(spot)
            let wolf = WolfNode(fur: WolfNode.furColors[index % WolfNode.furColors.count])
            let holder = SCNNode()
            holder.position = spot
            holder.scale = SCNVector3(size, size, size)
            // Stand side-on (facing toward the board's middle along x) so the body reads from the camera.
            holder.eulerAngles.y = spot.x > 0 ? -.pi / 2 : .pi / 2
            wolf.isHidden = true
            holder.addChildNode(wolf)
            addChildNode(holder)
            wolves.append(wolf)
        }
        // Rabbits shouldn't flee onto a wolf.
        rabbits.obstacles = { [weak self] in self?.wolves.compactMap(\.parent).map(\.position) ?? [] }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    /// Brings the wolves in and starts hunting.
    public func appear(after delay: TimeInterval = 0.8) {
        for (index, wolf) in wolves.enumerated() {
            wolf.runAction(.sequence([.wait(duration: delay + 0.2 * Double(index)), .unhide()])) {
                onMain {
                    wolf.popIn(duration: 0.3)
                    wolf.startIdle()
                }
            }
        }
        scheduleNextHunt()
    }

    private func scheduleNextHunt() {
        guard let range = huntInterval else { return }
        runAction(.sequence([.wait(duration: TimeInterval.random(in: range)), .run { [weak self] _ in
            onMain {
                self?.hunt()
                self?.scheduleNextHunt()
            }
        }]), forKey: "nextHunt")
    }

    /// A free wolf trots along the frame to the nearest resting rabbit and nudges it into running.
    public func hunt() {
        guard let troupe else { return }
        let freeWolves = wolves.filter { !$0.isHidden && !busy.contains(ObjectIdentifier($0)) }
        guard let wolf = freeWolves.randomElement(), let holder = wolf.parent else { return }
        let prey = troupe.restingRabbits
        let sWolf = FrameTrack.arcLength(of: holder.position)
        // Nearest rabbit along the frame.
        guard let target = prey.min(by: {
            abs(FrameTrack.shortestDelta(from: sWolf, to: FrameTrack.arcLength(of: $0.position)))
                < abs(FrameTrack.shortestDelta(from: sWolf, to: FrameTrack.arcLength(of: $1.position)))
        }) else { return }

        let delta = FrameTrack.shortestDelta(from: sWolf, to: FrameTrack.arcLength(of: target.position))
        let stopShort = 1.0 * BoardNode.scaleFactor   // stand a nose away from the rabbit
        let travel = abs(delta) > stopShort ? delta - (delta > 0 ? stopShort : -stopShort) : 0
        let id = ObjectIdentifier(wolf)
        busy.insert(id)

        walk(holder, wolf: wolf, along: FrameTrack.path(from: sWolf, delta: travel)) { [weak self] in
            guard let self else { return }
            // Face the rabbit and bump it.
            let dx = target.position.x - holder.position.x, dz = target.position.z - holder.position.z
            holder.eulerAngles = SCNVector3(0, atan2(dx, dz), 0)
            wolf.nudge(onContact: { [weak self] in
                self?.troupe?.flee(target)
            }, completion: { [weak self] in
                self?.busy.remove(id)   // stays facing where the rabbit was, side-on like it walked
            })
        }
    }

    private func walk(_ holder: SCNNode, wolf: WolfNode, along points: [SCNVector3], completion: @escaping () -> Void) {
        var start = holder.position
        var legs: [SCNAction] = []
        var total: CGFloat = 0
        for end in points {
            let from = start
            let dx = end.x - from.x, dz = end.z - from.z
            let length = hypot(dx, dz)
            guard length > 0.01 else { continue }
            total += length
            let duration = TimeInterval(length / walkSpeed)
            legs.append(.run { node in onMain { node.eulerAngles = SCNVector3(0, atan2(dx, dz), 0) } })
            legs.append(.customAction(duration: duration) { node, elapsed in
                let t = min(elapsed / CGFloat(duration), 1)
                node.position = SCNVector3(from.x + dx * t, from.y, from.z + dz * t)
            })
            start = end
        }
        guard !legs.isEmpty else { return completion() }
        let duration = TimeInterval(total / walkSpeed)
        wolf.performWalkGait(duration: duration, strides: max(2, Int(total / 0.9)))
        holder.runAction(.sequence(legs)) { onMain(completion) }
    }
}
