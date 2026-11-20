import SceneKit
import CheckersEngine

/// A cartoon rabbit built from primitives, about one board square tall, with dance routines.
/// Front faces +z; the origin is between its feet.
public final class RabbitNode: SCNNode {
    public enum Dance: CaseIterable {
        case binky    // happy squashy hops with ears flapping
        case spin     // hop while twirling
        case sway     // side-to-side rock, waving paws
        case wiggle   // fast shimmy, then a spinning jump
    }

    /// Fur colors: white, cream, brown, grey, dark brown.
    public static let furColors: [PlatformColor] = [
        .hex(0xF4F1EC), .hex(0xE9D2B0), .hex(0xB98A63), .hex(0x9FA3AB), .hex(0x7A5E4A),
    ]

    /// Everything that moves during a dance; the node itself keeps position and facing.
    private let rig = SCNNode()
    private let leftPaw = SCNNode()
    private let rightPaw = SCNNode()
    private let leftEar = SCNNode()
    private let rightEar = SCNNode()
    private static let earTilt: CGFloat = 0.18

    public init(fur: PlatformColor = RabbitNode.furColors.randomElement()!) {
        super.init()
        name = "rabbit"
        addChildNode(rig)
        build(fur: fur)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    // MARK: Geometry

    private func build(fur: PlatformColor) {
        let skin = Materials.glossy(fur, shininess: 15)
        let light = Materials.glossy(fur.lighter(0.55), shininess: 15)
        let pink = Materials.matte(.hex(0xF4A6B8))
        let dark = Materials.glossy(.hex(0x1B1F28), shininess: 90)
        let white = Materials.glossy(.white, shininess: 60)

        @discardableResult
        func part(_ geometry: SCNGeometry, _ material: SCNMaterial, _ pos: SCNVector3,
                  scale: SCNVector3 = SCNVector3(1, 1, 1), in parent: SCNNode? = nil) -> SCNNode {
            geometry.materials = [material]
            let node = SCNNode(geometry: geometry)
            node.position = pos
            node.scale = scale
            (parent ?? rig).addChildNode(node)
            return node
        }

        // Body, belly, tail
        part(SCNSphere(radius: 0.24), skin, SCNVector3(0, 0.28, 0), scale: SCNVector3(1, 1.1, 1.05))
        part(SCNSphere(radius: 0.16), light, SCNVector3(0, 0.26, 0.14), scale: SCNVector3(1, 1.1, 0.5))
        part(SCNSphere(radius: 0.085), white, SCNVector3(0, 0.2, -0.25))

        // Hind feet
        for side: CGFloat in [-1, 1] {
            part(SCNSphere(radius: 0.08), light, SCNVector3(side * 0.13, 0.035, 0.08), scale: SCNVector3(0.9, 0.45, 1.8))
        }

        // Head and face
        part(SCNSphere(radius: 0.19), skin, SCNVector3(0, 0.6, 0.04))
        part(SCNSphere(radius: 0.08), light, SCNVector3(0, 0.545, 0.18), scale: SCNVector3(1.35, 0.9, 0.8))
        part(SCNSphere(radius: 0.026), pink, SCNVector3(0, 0.585, 0.245), scale: SCNVector3(1.3, 0.9, 1))
        part(SCNBox(width: 0.045, height: 0.045, length: 0.012, chamferRadius: 0.006), white, SCNVector3(0, 0.505, 0.235))
        for side: CGFloat in [-1, 1] {
            part(SCNSphere(radius: 0.04), dark, SCNVector3(side * 0.085, 0.65, 0.17))
            part(SCNSphere(radius: 0.012), white, SCNVector3(side * 0.085 + 0.012, 0.665, 0.205))
            part(SCNSphere(radius: 0.035), pink, SCNVector3(side * 0.13, 0.57, 0.15), scale: SCNVector3(1, 0.6, 0.5))
        }

        // Long ears (pivot at the base so they can flop)
        for (side, ear) in [(CGFloat(-1), leftEar), (CGFloat(1), rightEar)] {
            ear.position = SCNVector3(side * 0.075, 0.74, 0.0)
            ear.eulerAngles.z = -side * Self.earTilt
            rig.addChildNode(ear)
            part(SCNCapsule(capRadius: 0.055, height: 0.4), skin, SCNVector3(0, 0.19, 0), scale: SCNVector3(1, 1, 0.55), in: ear)
            part(SCNCapsule(capRadius: 0.032, height: 0.3), pink, SCNVector3(0, 0.19, 0.022), scale: SCNVector3(1, 1, 0.35), in: ear)
        }

        // Front paws (pivot at the shoulder)
        for (side, paw) in [(CGFloat(-1), leftPaw), (CGFloat(1), rightPaw)] {
            paw.position = SCNVector3(side * 0.15, 0.42, 0.12)
            paw.eulerAngles.z = side * 0.35
            rig.addChildNode(paw)
            part(SCNCapsule(capRadius: 0.045, height: 0.15), skin, SCNVector3(0, -0.06, 0), in: paw)
        }
    }

    // MARK: Dancing

    /// Bumped on every dance so an interrupted dance doesn't restart idling late.
    private var danceGeneration = 0
    /// Random phase so a group of rabbits doesn't idle in lockstep.
    private let idlePhase = CGFloat.random(in: 0..<6)

    /// Calm loop between dances: breathing, glancing around and the odd ear twitch.
    public func startIdle() {
        removeAction(forKey: "dance")
        let lPaw = leftPaw, rPaw = rightPaw, lEar = leftEar, rEar = rightEar, tilt = Self.earTilt
        let phase = idlePhase
        let period: CGFloat = 6   // every frequency below divides this, so the loop is seamless
        let idle = SCNAction.customAction(duration: TimeInterval(period)) { node, elapsed in
            guard let rig = node.childNodes.first else { return }
            let t = (elapsed + phase).truncatingRemainder(dividingBy: period)
            let breath = sin(t * .pi * 2 / 1.5) * 0.025
            rig.position = SCNVector3(0, 0, 0)
            rig.eulerAngles = SCNVector3(0, sin(t * .pi * 2 / period) * 0.25, 0)
            rig.scale = SCNVector3(1 - breath * 0.4, 1 + breath, 1 - breath * 0.4)
            let twitch: CGFloat = (2.0..<2.3).contains(t) ? sin((t - 2.0) / 0.3 * .pi) * 0.4 : 0
            let sway = sin(t * .pi * 2 / 2) * 0.05
            lEar.eulerAngles = SCNVector3(0, 0, tilt + sway + twitch)
            rEar.eulerAngles = SCNVector3(0, 0, -tilt + sway)
            lPaw.eulerAngles.z = -0.35
            rPaw.eulerAngles.z = 0.35
        }
        runAction(.repeatForever(idle), forKey: "idle")
    }

    /// Leans in and munches: quick head bobs, ears wiggling, paws held in. Returns to idle afterwards.
    public func performEat(duration: TimeInterval = 1.5) {
        danceGeneration += 1
        let generation = danceGeneration
        removeAction(forKey: "idle")
        removeAction(forKey: "dance")
        let lPaw = leftPaw, rPaw = rightPaw, lEar = leftEar, rEar = rightEar, tilt = Self.earTilt
        let munch = SCNAction.customAction(duration: duration) { node, elapsed in
            guard let rig = node.childNodes.first else { return }
            let t = elapsed / CGFloat(duration)
            let lean = sin(min(t * 4, 1) * .pi / 2) * (1 - max(0, t - 0.85) / 0.15)   // ease in, ease out
            let chew = sin(t * .pi * 2 * 6) * 0.05                                       // six quick bites
            rig.position = SCNVector3(0, 0, lean * 0.06)
            rig.eulerAngles = SCNVector3(lean * 0.35 + chew, 0, 0)
            rig.scale = SCNVector3(1, 1 + chew * 0.4, 1)
            lEar.eulerAngles = SCNVector3(chew * 2, 0, tilt + chew * 2)
            rEar.eulerAngles = SCNVector3(chew * 2, 0, -tilt - chew * 2)
            lPaw.eulerAngles.z = -0.1 * lean
            rPaw.eulerAngles.z = 0.1 * lean
        }
        runAction(munch, forKey: "dance") { [weak self] in
            onMain {
                guard let self, generation == self.danceGeneration else { return }
                self.startIdle()
            }
        }
    }

    /// Body motion for a run of `hops` hops over `duration`: lean forward, stretch in the air,
    /// squash on landing, ears folded back. The caller moves the rabbit itself (see `RabbitTroupeNode`).
    public func performRunGait(duration: TimeInterval, hops: Int) {
        danceGeneration += 1
        removeAction(forKey: "idle")
        removeAction(forKey: "dance")
        let lPaw = leftPaw, rPaw = rightPaw, lEar = leftEar, rEar = rightEar, tilt = Self.earTilt
        let gait = SCNAction.customAction(duration: duration) { node, elapsed in
            guard let rig = node.childNodes.first else { return }
            let t = elapsed / CGFloat(duration)
            let cycle = t * CGFloat(hops)
            let phase = cycle - floor(cycle)
            let air = sin(phase * .pi)                         // 0 on the ground, 1 mid-hop
            let landing: CGFloat = phase < 0.15 || phase > 0.9 ? 0.12 : 0
            rig.position = SCNVector3(0, 0, 0)
            rig.eulerAngles = SCNVector3(0.3 - air * 0.15, 0, 0)  // lean into the run
            let stretch = air * 0.1 - landing
            rig.scale = SCNVector3(1 - stretch * 0.5, 1 + stretch, 1 - stretch * 0.5)
            lEar.eulerAngles = SCNVector3(-0.6 - air * 0.4, 0, tilt * 0.5)
            rEar.eulerAngles = SCNVector3(-0.6 - air * 0.4, 0, -tilt * 0.5)
            lPaw.eulerAngles.z = -0.35 - air * 0.5
            rPaw.eulerAngles.z = 0.35 + air * 0.5
        }
        runAction(gait, forKey: "dance")
    }

    /// Plays `dance` for `duration` seconds (interrupting any dance in progress), returns to idling,
    /// then calls `completion` on the main queue.
    public func perform(_ dance: Dance, duration: TimeInterval = 1.8, completion: (() -> Void)? = nil) {
        danceGeneration += 1
        let generation = danceGeneration
        removeAction(forKey: "idle")
        removeAction(forKey: "dance")
        let lPaw = leftPaw, rPaw = rightPaw, lEar = leftEar, rEar = rightEar, tilt = Self.earTilt
        let action = SCNAction.customAction(duration: duration) { node, elapsed in
            guard let rig = node.childNodes.first else { return }
            let t = elapsed / CGFloat(duration)           // 0…1
            let beat = t * 4                              // four beats per dance
            let phase = beat - floor(beat)                // 0…1 within a beat
            let hop = sin(phase * .pi)                    // 0…1…0 each beat
            var y: CGFloat = 0, yaw: CGFloat = 0, roll: CGFloat = 0, squash: CGFloat = 0
            var pawSwing = sin(beat * .pi * 2) * 0.6
            var earFlop = sin(beat * .pi * 2) * 0.25

            switch dance {
            case .binky:
                y = hop * 0.35
                squash = (phase < 0.12 || phase > 0.88) ? 0.15 : -0.07 * hop
                earFlop = -hop * 0.45                     // ears trail behind the jump
            case .spin:
                y = hop * 0.22
                yaw = t * .pi * 2
                pawSwing = 1.3
            case .sway:
                roll = sin(beat * .pi) * 0.3
                y = abs(sin(beat * .pi)) * 0.06
                pawSwing = sin(beat * .pi * 2) * 1.2
                earFlop = -roll
            case .wiggle:
                yaw = sin(t * .pi * 16) * 0.35
                pawSwing = sin(t * .pi * 16) * 0.9
                earFlop = sin(t * .pi * 16) * 0.3
                if t > 0.7 {
                    let jump = (t - 0.7) / 0.3
                    y = sin(jump * .pi) * 0.5
                    yaw = jump * .pi * 2
                }
            }

            rig.position = SCNVector3(0, y, 0)
            rig.eulerAngles = SCNVector3(0, yaw, roll)
            rig.scale = SCNVector3(1 + squash * 0.6, 1 - squash, 1 + squash * 0.6)
            lPaw.eulerAngles.z = -0.35 - pawSwing
            rPaw.eulerAngles.z = 0.35 + pawSwing
            lEar.eulerAngles = SCNVector3(0, 0, tilt - earFlop)
            rEar.eulerAngles = SCNVector3(0, 0, -tilt + earFlop)
        }
        runAction(action, forKey: "dance") { [weak self] in
            onMain {
                guard let self, generation == self.danceGeneration else { return }
                self.startIdle()
                completion?()
            }
        }
    }
}

/// A group of dancers that stays around the board, always facing the viewer.
/// They idle between moves; call `dance()` to make all of them dance.
public final class RabbitTroupeNode: SCNNode {
    /// Builds dancer number `index`. Swap this to use your own models; non-rabbit dancers just hop.
    public static var makeDancer: (Int) -> SCNNode = { index in
        RabbitNode(fur: RabbitNode.furColors[index % RabbitNode.furColors.count])
    }

    public private(set) var dancers: [SCNNode] = []

    /// Seconds between runs across the board (randomized within the range). `nil` disables runs.
    public var runInterval: ClosedRange<TimeInterval>? = 10...18
    /// Board-space units per second while running.
    public var runSpeed: CGFloat = 6

    /// Positions of other creatures (e.g. wolves) that rabbits should not pick as destinations.
    public var obstacles: () -> [SCNVector3] = { [] }

    private var running = Set<ObjectIdentifier>()
    private let faceViewer: SCNBillboardConstraint = {
        let face = SCNBillboardConstraint()
        face.freeAxes = .Y   // rotate only around Y so dancers stay upright
        return face
    }()

    /// - Parameters:
    ///   - count: number of dancers (ignored when `spots` is given).
    ///   - spots: positions in board space; defaults to random, well-spaced spots along the frame.
    public init(board: BoardNode, count: Int = 4, spots: [SCNVector3]? = nil) {
        super.init()
        name = "rabbits"
        board.addChildNode(self)

        let size = max(1, BoardNode.scaleFactor * 0.9)  // stay visible on bigger boards
        var positions = spots ?? []
        if spots == nil {
            for _ in 0..<count { positions.append(FrameTrack.randomSpot(avoiding: positions)) }
        }
        for (index, spot) in positions.enumerated() {
            let dancer = Self.makeDancer(index)
            // The holder places, sizes and orients; the dancer is free to pop/scale/dance inside it.
            let holder = SCNNode()
            holder.position = SCNVector3(spot.x, FrameTrack.groundY, spot.z)
            holder.scale = SCNVector3(size, size, size)
            // Always face the camera, however the board is turned.
            holder.constraints = [faceViewer]
            dancer.isHidden = true
            holder.addChildNode(dancer)
            addChildNode(holder)
            dancers.append(dancer)
        }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    /// Pops the dancers in one after another, starts idling and schedules runs across the board.
    public func appear() {
        scheduleNextRun()
        for (index, dancer) in dancers.enumerated() {
            dancer.runAction(.sequence([.wait(duration: 0.15 * Double(index)), .unhide()])) {
                onMain {
                    dancer.popIn(duration: 0.3)
                    (dancer as? RabbitNode)?.startIdle()
                }
            }
        }
    }

    /// Everyone dances (each picks a random routine), then goes back to idling.
    public func dance(duration: TimeInterval = 1.8) {
        for (index, dancer) in dancers.enumerated() where !dancer.isHidden && !isRunning(dancer) {
            let delay = 0.06 * Double(index)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if let rabbit = dancer as? RabbitNode {
                    rabbit.perform(RabbitNode.Dance.allCases.randomElement()!, duration: duration)
                } else {
                    let hop = SCNAction.sequence([.moveBy(x: 0, y: 0.3, z: 0, duration: 0.2),
                                                  .moveBy(x: 0, y: -0.3, z: 0, duration: 0.2)])
                    dancer.runAction(.repeat(hop, count: max(1, Int(duration / 0.4))), forKey: "dance")
                }
            }
        }
    }

    // MARK: Running across the board

    private func isRunning(_ dancer: SCNNode) -> Bool {
        dancer.parent.map { running.contains(ObjectIdentifier($0)) } ?? false
    }

    private func scheduleNextRun() {
        guard let range = runInterval else { return }
        let wait = SCNAction.wait(duration: TimeInterval.random(in: range))
        runAction(.sequence([wait, .run { [weak self] _ in
            onMain {
                self?.runAcross()
                self?.scheduleNextRun()
            }
        }]), forKey: "nextRun")
    }

    /// Rabbits that are on screen and not already running (their holders, which carry the position).
    var restingRabbits: [SCNNode] {
        dancers.compactMap(\.parent).filter {
            !running.contains(ObjectIdentifier($0)) && !($0.childNodes.first?.isHidden ?? true)
        }
    }

    /// One or two rabbits hop across the board to random free spots on the opposite edge.
    public func runAcross() {
        for (index, holder) in restingRabbits.shuffled().prefix(Int.random(in: 1...2)).enumerated() {
            flee(holder, delay: Double(index) * 0.3)
        }
    }

    /// Startles a rabbit (a frightened jump), then sends it running across the board to the opposite edge.
    func flee(_ holder: SCNNode, delay: TimeInterval = 0) {
        guard !running.contains(ObjectIdentifier(holder)) else { return }
        let taken = dancers.compactMap(\.parent).filter { $0 !== holder }.map(\.position) + obstacles()
        let destination = FrameTrack.randomSpot(avoiding: taken, oppositeTo: holder.position)
        if let rabbit = holder.childNodes.first {
            let jump = SCNAction.sequence([.moveBy(x: 0, y: 0.45, z: 0, duration: 0.12),
                                           .moveBy(x: 0, y: -0.45, z: 0, duration: 0.14)])
            jump.timingMode = .easeOut
            rabbit.runAction(.sequence([.wait(duration: delay), jump]))
        }
        run(holder, to: destination, delay: delay + 0.28)
    }

    /// Hops `holder` to `end`. Without `onArrive` the rabbit settles back to idling on arrival; with it,
    /// the rabbit stays busy until the handler calls `settle(_:)`.
    private func run(_ holder: SCNNode, to end: SCNVector3, delay: TimeInterval = 0,
                     onArrive: ((SCNNode) -> Void)? = nil) {
        let start = holder.position
        let dx = end.x - start.x, dz = end.z - start.z
        let length = max(sqrt(dx * dx + dz * dz), 0.001)
        let duration = TimeInterval(length / runSpeed)
        let hops = max(2, Int(length / 1.5))
        let hopHeight: CGFloat = 0.55 * BoardNode.scaleFactor
        // Veer to the runner's right so two rabbits swapping corners pass instead of colliding.
        let right = SCNVector3(-dz / length, 0, dx / length)
        let veer: CGFloat = min(0.9 * BoardNode.scaleFactor, length * 0.08)
        let id = ObjectIdentifier(holder)
        running.insert(id)

        let move = SCNAction.customAction(duration: duration) { node, elapsed in
            let t = min(elapsed / CGFloat(duration), 1)
            let cycle = t * CGFloat(hops)
            let air = sin((cycle - floor(cycle)) * .pi)
            let side = sin(t * .pi) * veer
            node.position = SCNVector3(start.x + dx * t + right.x * side,
                                       start.y + air * hopHeight,
                                       start.z + dz * t + right.z * side)
        }

        holder.runAction(.sequence([.wait(duration: delay), .run { _ in
            onMain {
                holder.constraints = nil
                holder.eulerAngles = SCNVector3(0, atan2(dx, dz), 0)   // face the direction of travel
                (holder.childNodes.first as? RabbitNode)?.performRunGait(duration: duration, hops: hops)
            }
        }, move])) { [weak self] in
            onMain {
                guard let self else { return }
                holder.position = end
                if let onArrive { onArrive(holder) } else { self.settle(holder) }
            }
        }
    }

    /// Returns a rabbit to resting: facing the camera, idling and available again.
    func settle(_ holder: SCNNode) {
        holder.constraints = [faceViewer]
        running.remove(ObjectIdentifier(holder))
        (holder.childNodes.first as? RabbitNode)?.startIdle()
    }

    /// The nearest resting rabbit hops next to `carrot`, eats it, then settles. Returns false if no rabbit is free.
    @discardableResult
    func eat(_ carrot: CarrotNode) -> Bool {
        // The garden sits at the board origin, so the carrot's position is in the same space as the rabbits'.
        guard carrot.parent != nil, case let spot = carrot.position,
              let holder = restingRabbits.min(by: { hypot($0.position.x - spot.x, $0.position.z - spot.z)
                                                    < hypot($1.position.x - spot.x, $1.position.z - spot.z) })
        else { return false }
        // Stop a little short of the carrot, on the side the rabbit comes from.
        let dx = holder.position.x - spot.x, dz = holder.position.z - spot.z
        let gap = max(hypot(dx, dz), 0.001)
        let reach = min(1.0 * BoardNode.scaleFactor * 0.6, gap)
        let stand = SCNVector3(spot.x + dx / gap * reach, FrameTrack.groundY, spot.z + dz / gap * reach)
        carrot.isClaimed = true
        run(holder, to: stand) { [weak self] holder in
            holder.eulerAngles = SCNVector3(0, atan2(spot.x - holder.position.x, spot.z - holder.position.z), 0)
            let duration: TimeInterval = 1.5
            (holder.childNodes.first as? RabbitNode)?.performEat(duration: duration)
            carrot.beEaten(duration: duration) { self?.settle(holder) }
        }
        return true
    }
}
