import SceneKit

/// A cartoon wolf built from primitives that moves like a real one: jointed legs (elbows in front,
/// hocks behind), a diagonal trot with planted paws, and an idle of sniffing, looking and ear flicks.
/// Front faces +z; the origin is between its feet. About 0.8 units tall and 1 unit long.
public final class WolfNode: SCNNode {
    public static let furColors: [PlatformColor] = [.hex(0x7A808A), .hex(0x5A6069), .hex(0x8E8578)]

    private let rig = SCNNode()
    private let head = SCNNode()
    private let tail = SCNNode()
    /// Spot on the wolf's back where a rider sits (moves with the trot).
    public let saddle = SCNNode()
    private var legs: [SCNNode] = []     // hip/shoulder joints: front-left, front-right, hind-left, hind-right
    private var joints: [SCNNode] = []   // elbows (front) and hocks (hind), same order
    private var ears: [SCNNode] = []
    /// Rest angles giving the hind legs their bent, springy shape.
    private static let restHip: [CGFloat] = [0, 0, -0.3, -0.3]
    private static let restJoint: [CGFloat] = [0, 0, 0.55, 0.55]
    private static let legLength: CGFloat = 0.38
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

        // Two-part legs: upper leg from the shoulder/hip, lower leg from the elbow/hock, then the paw.
        for (index, (x, z)) in ([(-0.1, 0.22), (0.1, 0.22), (-0.1, -0.2), (0.1, -0.2)] as [(CGFloat, CGFloat)]).enumerated() {
            let hind = index >= 2
            let leg = SCNNode()
            leg.position = SCNVector3(x, 0.4, z)
            rig.addChildNode(leg)
            part(SCNCapsule(capRadius: hind ? 0.06 : 0.05, height: 0.22), coat, SCNVector3(0, -0.09, 0), in: leg)
            let joint = SCNNode()
            joint.position = SCNVector3(0, -0.2, 0)
            leg.addChildNode(joint)
            part(SCNCapsule(capRadius: 0.037, height: 0.21), coat, SCNVector3(0, -0.09, 0), in: joint)
            part(SCNSphere(radius: 0.05), pale, SCNVector3(0, -0.185, 0.025), scale: SCNVector3(1, 0.6, 1.35), in: joint)
            legs.append(leg)
            joints.append(joint)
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
            ears.append(ear)
            part(SCNPyramid(width: 0.055, height: 0.09, length: 0.02), inner, SCNVector3(0, 0.01, 0.02), in: ear)
        }

        // Bushy tail (pivot at the rump so it can wag)
        saddle.position = SCNVector3(0, 0.6, -0.06)
        rig.addChildNode(saddle)

        tail.position = SCNVector3(0, 0.5, -0.32)
        rig.addChildNode(tail)
        let brush = part(SCNCapsule(capRadius: 0.07, height: 0.38), coat, SCNVector3(0, 0, -0.15),
                         euler: SCNVector3(-CGFloat.pi / 2 - 0.5, 0, 0), in: tail)
        part(SCNSphere(radius: 0.06), pale, SCNVector3(0, 0.16, 0), in: brush)
    }

    // MARK: Animations

    /// Sets hips/shoulders and elbows/hocks relative to the rest pose (positive hip = paw back,
    /// positive joint = lower leg folds back).
    private static func pose(legs: [SCNNode], joints: [SCNNode], hip: [CGFloat], joint: [CGFloat]) {
        for i in 0..<4 {
            legs[i].eulerAngles = SCNVector3(restHip[i] + hip[i], 0, 0)
            joints[i].eulerAngles = SCNVector3(restJoint[i] + joint[i], 0, 0)
        }
    }

    /// Standing loop: breathing, looking around, sniffing the ground, ear flicks, a slow tail swish
    /// and small weight shifts.
    public func startIdle() {
        removeAction(forKey: "move")
        let rig = self.rig, head = self.head, tail = self.tail, legs = self.legs, joints = self.joints
        let ears = self.ears, phase = idlePhase
        let period: CGFloat = 8
        let idle = SCNAction.customAction(duration: TimeInterval(period)) { _, elapsed in
            let t = (elapsed + phase).truncatingRemainder(dividingBy: period)
            let breath = sin(t * .pi * 2 / 2.2) * 0.015
            let shift = sin(t * .pi * 2 / period) * 0.03
            rig.position = SCNVector3(shift * 0.3, 0, 0)
            rig.eulerAngles = SCNVector3(0, 0, shift)
            rig.scale = SCNVector3(1 + breath * 0.6, 1 + breath, 1)
            // Look around, then lower the head to sniff the ground for a moment.
            let sniffing = window(t, 3.0, 4.8, ramp: 0.35)
            head.position = SCNVector3(0, 0.58, 0.32)
            head.eulerAngles = SCNVector3(sniffing * (0.75 + sin(t * .pi * 10) * 0.04),
                                          (1 - sniffing) * sin(t * .pi * 2 / period * 1.5) * 0.5, 0)
            // Ear flicks at different moments.
            let flickL = window(t, 1.0, 1.35, ramp: 0.12), flickR = window(t, 6.1, 6.45, ramp: 0.12)
            if ears.count == 2 {
                ears[0].eulerAngles = SCNVector3(0, flickL * 0.6, 0.25)
                ears[1].eulerAngles = SCNVector3(0, -flickR * 0.6, -0.25)
            }
            tail.eulerAngles = SCNVector3(0.15, sin(t * .pi * 2 / 2.7) * 0.25, 0)
            // Lean the shoulders down a bit while sniffing.
            let crouch = sniffing * 0.18
            WolfNode.pose(legs: legs, joints: joints, hip: [-crouch, -crouch, 0, 0], joint: [crouch * 2, crouch * 2, 0, 0])
        }
        runAction(.repeatForever(idle), forKey: "idle")
    }

    /// A real trot for `duration` seconds: diagonal leg pairs move together, each paw stays planted while
    /// the body passes over it (stride matched to `groundSpeed`, in wolf units per second), lower legs
    /// fold as they swing forward, and the body bounces twice per stride with a nodding head and swaying tail.
    public func performWalkGait(duration: TimeInterval, groundSpeed: CGFloat) {
        removeAction(forKey: "idle")
        let rig = self.rig, head = self.head, tail = self.tail, legs = self.legs, joints = self.joints
        let ears = self.ears
        let period: CGFloat = 0.62, stance: CGFloat = 0.5
        let amplitude = min(0.6, groundSpeed * stance * period / (2 * Self.legLength))
        // Diagonal pairs: front-left with hind-right, front-right with hind-left.
        let offsets: [CGFloat] = [0, 0.5, 0.5, 0]

        func leg(_ p: CGFloat) -> (hip: CGFloat, joint: CGFloat) {
            if p < stance { return (-amplitude + 2 * amplitude * (p / stance), 0) }
            let q = (p - stance) / (1 - stance)
            return (amplitude - 2 * amplitude * smooth(q), sin(q * .pi) * 0.9)
        }

        let gait = SCNAction.customAction(duration: duration) { _, elapsed in
            let p = (elapsed / period).truncatingRemainder(dividingBy: 1)
            let poses = offsets.map { leg(($0 + p).truncatingRemainder(dividingBy: 1)) }
            WolfNode.pose(legs: legs, joints: joints, hip: poses.map(\.hip), joint: poses.map(\.joint))
            let bounce = cos(p * .pi * 4)
            rig.position = SCNVector3(0, 0.012 + bounce * 0.012, 0)
            rig.eulerAngles = SCNVector3(0, 0, sin(p * .pi * 2) * 0.03)
            rig.scale = SCNVector3(1, 1, 1)
            head.position = SCNVector3(0, 0.58, 0.32)
            head.eulerAngles = SCNVector3(0.12 - bounce * 0.05, sin(p * .pi * 2) * 0.05, 0)
            if ears.count == 2 {   // ears pricked forward
                ears[0].eulerAngles = SCNVector3(0.15, 0, 0.25)
                ears[1].eulerAngles = SCNVector3(0.15, 0, -0.25)
            }
            tail.eulerAngles = SCNVector3(0.35, sin(p * .pi * 2) * 0.3, 0)
        }
        runAction(gait, forKey: "move")
    }

    /// Crouches, braces the front legs and bumps forward with the head. `onContact` fires at the bump (main queue).
    public func nudge(onContact: @escaping () -> Void, completion: (() -> Void)? = nil) {
        removeAction(forKey: "idle")
        let rig = self.rig, head = self.head, legs = self.legs, joints = self.joints
        let duration: CGFloat = 0.8
        var fired = false
        let lunge = SCNAction.customAction(duration: TimeInterval(duration)) { _, elapsed in
            let t = elapsed / duration
            // Wind up (sink back on the haunches), thrust forward with the head low, then recover.
            let windUp = window(t, 0, 0.45, ramp: 0.25)
            let thrust = window(t, 0.35, 1.0, ramp: 0.2) * (t < 0.55 ? smooth((t - 0.35) / 0.2) : 1)
            let push = -0.06 * windUp + 0.22 * thrust
            rig.position = SCNVector3(0, -0.03 * windUp, push)
            rig.eulerAngles = SCNVector3(0.12 * thrust - 0.06 * windUp, 0, 0)
            head.position = SCNVector3(0, 0.58, 0.32 + 0.1 * thrust)
            head.eulerAngles = SCNVector3(0.2 + 0.5 * thrust, 0, 0)
            // Hind legs gather under for the spring; front legs brace forward.
            WolfNode.pose(legs: legs, joints: joints,
                          hip: [-0.35 * thrust, -0.3 * thrust, -0.2 * windUp, -0.2 * windUp],
                          joint: [0.2 * windUp, 0.2 * windUp, 0.35 * windUp, 0.35 * windUp])
            if t >= 0.55 && !fired {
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
    public var walkSpeed: CGFloat = 2.4 * BoardNode.scaleFactor / 2
    private let wolfScale = max(1, BoardNode.scaleFactor * 0.9)

    public private(set) var wolves: [WolfActor] = []

    /// Uses an imported wolf model when one is installed (see `ModelLibrary`), otherwise the built-in wolf.
    public static var makeWolf: (Int) -> WolfActor = { index in
        ModelWolfNode() ?? WolfNode(fur: WolfNode.furColors[index % WolfNode.furColors.count])
    }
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
            let wolf = Self.makeWolf(index)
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
        rabbits.wolves = self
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

    // MARK: Giving rides

    /// Reserves the free wolf nearest to `point` (it stops hunting until `release(_:)`).
    func reserveNearestWolf(to point: SCNVector3) -> WolfActor? {
        let free = wolves.filter { !$0.isHidden && !busy.contains(ObjectIdentifier($0)) && $0.parent != nil }
        guard let wolf = free.min(by: {
            hypot($0.parent!.position.x - point.x, $0.parent!.position.z - point.z)
                < hypot($1.parent!.position.x - point.x, $1.parent!.position.z - point.z)
        }) else { return nil }
        busy.insert(ObjectIdentifier(wolf))
        return wolf
    }

    func release(_ wolf: WolfActor) {
        busy.remove(ObjectIdentifier(wolf))
    }

    /// Trots a reserved wolf a good stretch along the frame (with whoever is on its back).
    /// Returns the trip's duration; `completion` fires on arrival (main queue).
    @discardableResult
    func ride(_ wolf: WolfActor, completion: @escaping () -> Void) -> TimeInterval {
        guard let holder = wolf.parent else { completion(); return 0 }
        let distance = FrameTrack.perimeter * CGFloat.random(in: 0.3...0.5) * (Bool.random() ? 1 : -1)
        let path = FrameTrack.path(from: FrameTrack.arcLength(of: holder.position), delta: distance)
        return walk(holder, wolf: wolf, along: path) {
            wolf.startIdle()
            completion()
        }
    }

    @discardableResult
    private func walk(_ holder: SCNNode, wolf: WolfActor, along points: [SCNVector3], completion: @escaping () -> Void) -> TimeInterval {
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
        guard !legs.isEmpty else { completion(); return 0 }
        let duration = TimeInterval(total / walkSpeed)
        wolf.performWalkGait(duration: duration, groundSpeed: walkSpeed / wolfScale)
        holder.runAction(.sequence(legs)) { onMain(completion) }
        return duration
    }
}
