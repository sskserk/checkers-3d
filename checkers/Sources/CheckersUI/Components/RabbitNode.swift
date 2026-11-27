import SceneKit
import CheckersEngine

// MARK: - Animation curves shared by the creatures

/// Smoothstep clamped to 0...1.
func smooth(_ t: CGFloat) -> CGFloat { let c = min(max(t, 0), 1); return c * c * (3 - 2 * c) }

/// 0 → 1 → 0 window: eases in over `[a, a+ramp]` and out over `[b-ramp, b]`.
func window(_ t: CGFloat, _ a: CGFloat, _ b: CGFloat, ramp: CGFloat = 0.15) -> CGFloat {
    min(smooth((t - a) / ramp), smooth((b - t) / ramp))
}

/// Nose twitches in little bursts, like a real rabbit sniffing.
private func sniff(_ t: CGFloat) -> CGFloat {
    let burst: CGFloat = t.truncatingRemainder(dividingBy: 2.3) < 1.0 ? 1 : 0.15
    return abs(sin(t * .pi * 9)) * 0.22 * burst
}

/// A cartoon rabbit built from primitives that sits, hops and behaves like a real rabbit:
/// a crouched four-legged "loaf" at rest with big hind feet, side-set eyes and long ears.
/// Front faces +z; the origin is on the ground under the body.
public final class RabbitNode: SCNNode {
    /// Natural rabbit behaviors used as celebrations.
    public enum Dance: CaseIterable {
        case binky       // joyful jump with a mid-air twist and kick
        case circle      // little hops around in a circle
        case periscope   // sits up on the hind legs and looks around
        case thump       // thumps a hind foot, then shakes its ears
    }

    /// Fur colors: white, cream, brown, grey, dark brown.
    public static let furColors: [PlatformColor] = [
        .hex(0xF4F1EC), .hex(0xE9D2B0), .hex(0xB98A63), .hex(0x9FA3AB), .hex(0x7A5E4A),
    ]

    /// Joints that animations drive. Captured by value in action closures (they're node references).
    struct Parts {
        let rig: SCNNode        // whole body (lift, yaw, squash)
        let torso: SCNNode      // front body, pivots at the hips (sit up / lean)
        let head: SCNNode
        let nose: SCNNode
        let earL: SCNNode, earR: SCNNode
        let frontL: SCNNode, frontR: SCNNode
        let hindL: SCNNode, hindR: SCNNode
    }

    /// A full-body pose; unspecified joints stay at rest.
    struct Pose {
        var lift: CGFloat = 0, yaw: CGFloat = 0, roll: CGFloat = 0
        var squash: CGFloat = 0           // + = squashed down, − = stretched
        var torso: CGFloat = 0            // − = front up (sitting up), + = nose down
        var headPitch: CGFloat = 0, headYaw: CGFloat = 0, headRoll: CGFloat = 0
        var earPitch: CGFloat = 0         // − = laid back
        var earSwivelL: CGFloat = 0, earSwivelR: CGFloat = 0
        var frontL: CGFloat = 0, frontR: CGFloat = 0   // − = reach forward
        var hindL: CGFloat = 0, hindR: CGFloat = 0     // + = kick back
        var nose: CGFloat = 0

        func apply(_ p: Parts) {
            p.rig.position = SCNVector3(0, lift, 0)
            p.rig.eulerAngles = SCNVector3(0, yaw, roll)
            p.rig.scale = SCNVector3(1 + squash * 0.5, 1 - squash, 1 + squash * 0.3)
            p.torso.eulerAngles = SCNVector3(torso, 0, 0)
            // Keep the head roughly level when the torso tilts, like a real rabbit does.
            p.head.eulerAngles = SCNVector3(headPitch - torso * 0.8, headYaw, headRoll)
            p.nose.scale = SCNVector3(1 + nose, 1 + nose * 0.6, 1)
            p.earL.eulerAngles = SCNVector3(RabbitNode.earRest.x + earPitch, earSwivelL, RabbitNode.earRest.z)
            p.earR.eulerAngles = SCNVector3(RabbitNode.earRest.x + earPitch, earSwivelR, -RabbitNode.earRest.z)
            p.frontL.eulerAngles.x = frontL
            p.frontR.eulerAngles.x = frontR
            p.hindL.eulerAngles.x = hindL
            p.hindR.eulerAngles.x = hindR
        }
    }

    fileprivate static let earRest = SCNVector3(-0.25, 0, 0.14)

    let parts: Parts
    /// Bumped on every new animation so an interrupted one doesn't restart idling late.
    private var generation = 0
    /// Random phase so a group of rabbits doesn't idle in lockstep.
    private let idlePhase = CGFloat.random(in: 0..<8)

    public init(fur: PlatformColor = RabbitNode.furColors.randomElement()!) {
        let rig = SCNNode(), torso = SCNNode(), head = SCNNode(), nose = SCNNode()
        let earL = SCNNode(), earR = SCNNode(), frontL = SCNNode(), frontR = SCNNode()
        let hindL = SCNNode(), hindR = SCNNode()
        parts = Parts(rig: rig, torso: torso, head: head, nose: nose, earL: earL, earR: earR,
                      frontL: frontL, frontR: frontR, hindL: hindL, hindR: hindR)
        super.init()
        name = "rabbit"
        addChildNode(rig)
        build(fur: fur)
        Pose().apply(parts)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    // MARK: Geometry

    private func build(fur: PlatformColor) {
        let skin = Materials.glossy(fur, shininess: 12)
        let light = Materials.glossy(fur.lighter(0.55), shininess: 12)
        let pink = Materials.matte(.hex(0xF4A6B8))
        let dark = Materials.glossy(.hex(0x1B1F28), shininess: 90)
        let white = Materials.glossy(.white, shininess: 40)
        let p = parts

        @discardableResult
        func part(_ g: SCNGeometry, _ m: SCNMaterial, _ pos: SCNVector3, scale: SCNVector3 = SCNVector3(1, 1, 1),
                  euler: SCNVector3 = SCNVector3Zero, in parent: SCNNode) -> SCNNode {
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.position = pos; n.scale = scale; n.eulerAngles = euler
            parent.addChildNode(n)
            return n
        }

        // Haunches, hind feet and tail stay put when the rabbit sits up.
        for side: CGFloat in [-1, 1] {
            part(SCNSphere(radius: 0.12), skin, SCNVector3(side * 0.09, 0.13, -0.1), scale: SCNVector3(0.85, 1, 1.1), in: p.rig)
        }
        for (side, hind) in [(CGFloat(-1), p.hindL), (CGFloat(1), p.hindR)] {
            hind.position = SCNVector3(side * 0.11, 0.1, -0.1)
            p.rig.addChildNode(hind)
            // Long rabbit foot lying along the ground.
            part(SCNSphere(radius: 0.06), light, SCNVector3(0, -0.075, 0.07), scale: SCNVector3(0.75, 0.38, 2.1), in: hind)
        }
        part(SCNSphere(radius: 0.07), white, SCNVector3(0, 0.2, -0.23), in: p.rig)

        // Torso pivots at the hips.
        p.torso.position = SCNVector3(0, 0.12, -0.12)
        p.rig.addChildNode(p.torso)
        part(SCNSphere(radius: 0.2), skin, SCNVector3(0, 0.07, 0.12), scale: SCNVector3(0.85, 0.78, 1.15), in: p.torso)
        part(SCNSphere(radius: 0.12), light, SCNVector3(0, 0.05, 0.27), scale: SCNVector3(0.9, 0.9, 0.7), in: p.torso)

        // Front legs, short and slim (pivot at the shoulder).
        for (side, front) in [(CGFloat(-1), p.frontL), (CGFloat(1), p.frontR)] {
            front.position = SCNVector3(side * 0.07, 0.04, 0.3)
            p.torso.addChildNode(front)
            part(SCNCapsule(capRadius: 0.032, height: 0.15), skin, SCNVector3(0, -0.07, 0.01), in: front)
            part(SCNSphere(radius: 0.038), light, SCNVector3(0, -0.14, 0.03), scale: SCNVector3(1, 0.6, 1.4), in: front)
        }

        // Head (pivot at the neck), with side-set eyes, a twitchy nose and long ears.
        p.head.position = SCNVector3(0, 0.18, 0.32)
        p.torso.addChildNode(p.head)
        part(SCNSphere(radius: 0.12), skin, SCNVector3(0, 0.04, 0.05), scale: SCNVector3(0.95, 0.95, 1.05), in: p.head)
        part(SCNSphere(radius: 0.06), light, SCNVector3(0, -0.01, 0.14), scale: SCNVector3(1.25, 0.85, 0.8), in: p.head)
        p.nose.position = SCNVector3(0, 0.015, 0.19)
        p.head.addChildNode(p.nose)
        part(SCNSphere(radius: 0.02), pink, SCNVector3Zero, scale: SCNVector3(1.3, 0.9, 1), in: p.nose)
        for side: CGFloat in [-1, 1] {
            part(SCNSphere(radius: 0.031), dark, SCNVector3(side * 0.088, 0.065, 0.09), in: p.head)
            part(SCNSphere(radius: 0.01), white, SCNVector3(side * 0.1, 0.08, 0.11), in: p.head)
        }
        for (side, ear) in [(CGFloat(-1), p.earL), (CGFloat(1), p.earR)] {
            ear.position = SCNVector3(side * 0.045, 0.13, -0.01)
            p.head.addChildNode(ear)
            part(SCNCapsule(capRadius: 0.045, height: 0.3), skin, SCNVector3(0, 0.14, 0), scale: SCNVector3(1, 1, 0.5), in: ear)
            part(SCNCapsule(capRadius: 0.026, height: 0.22), pink, SCNVector3(0, 0.14, 0.018), scale: SCNVector3(1, 1, 0.35), in: ear)
        }
    }

    // MARK: Animation plumbing


    /// Runs `pose(t)` every frame for `duration` seconds (t in seconds), then idles (unless interrupted).
    private func animate(_ key: String, duration: TimeInterval, loop: Bool = false,
                         completion: (() -> Void)? = nil, pose: @escaping (CGFloat) -> Pose) {
        generation += 1
        let gen = generation
        removeAction(forKey: "idle")
        removeAction(forKey: "dance")
        let parts = self.parts
        let action = SCNAction.customAction(duration: duration) { _, elapsed in pose(elapsed).apply(parts) }
        if loop {
            runAction(.repeatForever(action), forKey: key)
            return
        }
        runAction(action, forKey: key) { [weak self] in
            onMain {
                guard let self, gen == self.generation else { return }
                self.startIdle()
                completion?()
            }
        }
    }


    // MARK: Behaviors

    /// Resting loop: breathing, sniffing, ears swiveling on their own, the odd glance, groom and sit-up.
    public func startIdle() {
        let phase = idlePhase
        let period: CGFloat = 9
        animate("idle", duration: TimeInterval(period), loop: true) { elapsed in
            let t = (elapsed + phase).truncatingRemainder(dividingBy: period)
            var pose = Pose()
            pose.squash = sin(t * .pi * 2 / 1.2) * 0.012
            pose.nose = sniff(t)
            pose.earSwivelL = sin(t * 1.1) * 0.3
            pose.earSwivelR = sin(t * 0.8 + 1.7) * 0.3
            pose.headYaw = sin(t * .pi * 2 / period) * 0.35
            // Quick groom: head dips and bobs.
            let groom = window(t, 1.2, 2.3, ramp: 0.2)
            pose.headPitch = groom * (0.45 + sin(t * .pi * 8) * 0.08)
            pose.headRoll = groom * 0.2
            // Periscope: sit up on the hind legs, paws tucked, ears up, look around.
            let up = window(t, 5.0, 6.8, ramp: 0.3)
            pose.torso = -0.85 * up
            pose.frontL = -0.9 * up
            pose.frontR = -0.9 * up
            pose.earPitch = 0.2 * up
            pose.headYaw += up * sin(t * 2.5) * 0.4
            return pose
        }
    }

    /// Head down, nibbling fast, nose going, ears relaxed back. Returns to idle afterwards.
    public func performEat(duration: TimeInterval = 1.5) {
        let d = CGFloat(duration)
        animate("dance", duration: duration) { t in
            let lean = window(t / d, 0, 1, ramp: 0.12)
            var pose = Pose()
            pose.torso = 0.18 * lean
            pose.headPitch = lean * (0.45 + sin(t * .pi * 2 * 6) * 0.06)
            pose.nose = lean * abs(sin(t * .pi * 12)) * 0.3
            pose.earPitch = -0.35 * lean
            pose.squash = 0.04 * lean
            return pose
        }
    }

    /// Riding pose for `duration`: crouched low and holding on, ears laid back, bouncing with the trot.
    public func performRide(duration: TimeInterval) {
        animate("dance", duration: duration) { t in
            let bounce = abs(sin(t * .pi * 3.3))
            var pose = Pose()
            pose.lift = bounce * 0.035
            pose.squash = 0.06 - bounce * 0.04
            pose.torso = 0.12
            pose.headPitch = -0.1
            pose.earPitch = -0.9 + sin(t * .pi * 9) * 0.12
            pose.frontL = 0.25; pose.frontR = 0.25
            return pose
        }
    }

    /// Real rabbit hopping for `hops` hops over `duration`, in sync with the caller's arcs (one arc per hop):
    /// hind legs push off, the body stretches in flight, front paws land first, then the hind feet swing in ahead.
    public func performRunGait(duration: TimeInterval, hops: Int) {
        let d = CGFloat(duration)
        animate("dance", duration: duration) { t in
            let cycle = t / d * CGFloat(hops)
            let q = cycle - floor(cycle)   // 0 takeoff → 0.5 apex → 1 landing
            var pose = Pose()
            pose.earPitch = -0.95
            pose.nose = 0.1
            func lerp(_ a: CGFloat, _ b: CGFloat, _ s: CGFloat) -> CGFloat { a + (b - a) * smooth(s) }
            if q < 0.18 {            // push-off: hind legs drive back, front lifts
                let s = q / 0.18
                pose.hindL = lerp(-0.6, 1.1, s); pose.hindR = pose.hindL
                pose.frontL = lerp(0.3, -0.4, s); pose.frontR = pose.frontL
                pose.torso = lerp(0.1, -0.3, s)
                pose.squash = lerp(0.1, -0.12, s)
            } else if q < 0.6 {      // flight: stretched out, front paws reaching
                let s = (q - 0.18) / 0.42
                pose.hindL = lerp(1.1, 0.5, s); pose.hindR = pose.hindL
                pose.frontL = lerp(-0.4, -1.0, s); pose.frontR = pose.frontL - 0.1
                pose.torso = lerp(-0.3, 0.05, s)
                pose.squash = -0.12
            } else if q < 0.85 {     // descent: front paws reach down, hind legs swing forward under the body
                let s = (q - 0.6) / 0.25
                pose.hindL = lerp(0.5, -0.8, s); pose.hindR = pose.hindL
                pose.frontL = lerp(-1.0, -0.3, s); pose.frontR = pose.frontL
                pose.torso = lerp(0.05, 0.3, s)
                pose.squash = lerp(-0.12, 0, s)
            } else {                 // landing: front paws plant, hind feet land ahead, body gathers
                let s = (q - 0.85) / 0.15
                pose.hindL = lerp(-0.8, -0.6, s); pose.hindR = pose.hindL
                pose.frontL = lerp(-0.3, 0.3, s); pose.frontR = pose.frontL
                pose.torso = lerp(0.3, 0.1, s)
                pose.squash = lerp(0, 0.1, s)
            }
            return pose
        }
    }

    /// Plays a celebration for `duration` seconds (interrupting whatever is going on), then idles.
    public func perform(_ dance: Dance, duration: TimeInterval = 1.8, completion: (() -> Void)? = nil) {
        let d = CGFloat(duration)
        animate("dance", duration: duration, completion: completion) { t in
            let u = t / d
            var pose = Pose()
            pose.nose = sniff(t)
            switch dance {
            case .binky:
                // Two joyful leaps: twist the body one way and the head the other, kick out the hind legs.
                for (a, b, height, dir) in [(0.08, 0.55, 0.38, 1.0), (0.6, 0.95, 0.22, -1.0)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                    guard u >= a && u <= b else { continue }
                    let s = (u - a) / (b - a)
                    let air = sin(s * .pi)
                    pose.lift = air * height
                    pose.yaw = dir * sin(s * .pi) * 0.7
                    pose.headYaw = -dir * sin(s * .pi) * 0.5
                    pose.roll = dir * sin(s * .pi * 2) * 0.15
                    pose.hindL = air * 1.0; pose.hindR = air * 0.6
                    pose.frontL = -air * 0.5; pose.frontR = -air * 0.5
                    pose.earPitch = -air * 0.5
                    pose.squash = s < 0.1 || s > 0.9 ? 0.1 : -0.08 * air
                }
            case .circle:
                // Little hops turning a full circle.
                let hop = (u * 5).truncatingRemainder(dividingBy: 1)
                let air = sin(hop * .pi)
                pose.yaw = u * .pi * 2
                pose.lift = air * 0.12
                pose.hindL = air * 0.7; pose.hindR = pose.hindL
                pose.frontL = -air * 0.4; pose.frontR = pose.frontL
                pose.torso = -air * 0.15
                pose.earPitch = -air * 0.3
            case .periscope:
                // Sit up tall and look around.
                let up = window(u, 0, 1, ramp: 0.18)
                pose.torso = -0.95 * up
                pose.frontL = -0.9 * up; pose.frontR = -0.9 * up
                pose.headYaw = up * sin(u * .pi * 4) * 0.6
                pose.earPitch = 0.25 * up
                pose.earSwivelL = up * sin(u * .pi * 6) * 0.4
                pose.earSwivelR = -pose.earSwivelL
            case .thump:
                // Two hind-foot thumps, ears straight up, then an ear-shake.
                let alert = window(u, 0, 0.7, ramp: 0.1)
                pose.earPitch = 0.3 * alert
                for beat: CGFloat in [0.2, 0.42] where abs(u - beat) < 0.06 {
                    let k = 1 - abs(u - beat) / 0.06
                    pose.hindL = k * 0.9; pose.hindR = k * 0.9
                    pose.lift = k * 0.05
                    pose.squash = -k * 0.05
                }
                let shake = window(u, 0.7, 1, ramp: 0.05)
                pose.headRoll = shake * sin(u * .pi * 40) * 0.35
                pose.earSwivelL = shake * sin(u * .pi * 40) * 0.5
                pose.earSwivelR = pose.earSwivelL
            }
            return pose
        }
    }
}

/// A group of rabbits that live around the board frame, resting side-on like real rabbits.
/// They idle between moves; call `dance()` to make all of them dance.
public final class RabbitTroupeNode: SCNNode {
    /// Builds dancer number `index`. Swap this to use your own models; non-rabbit dancers just hop.
    /// Uses an imported rabbit model when one is installed (see `ModelLibrary`), otherwise the built-in rabbit.
    public static var makeDancer: (Int) -> SCNNode = { index in
        ModelRabbitNode() ?? RabbitNode(fur: RabbitNode.furColors[index % RabbitNode.furColors.count])
    }

    public private(set) var dancers: [SCNNode] = []

    /// Seconds between runs across the board (randomized within the range). `nil` disables runs.
    public var runInterval: ClosedRange<TimeInterval>? = 10...18
    /// Board-space units per second while running.
    public var runSpeed: CGFloat = 6

    /// Positions of other creatures (e.g. wolves) that rabbits should not pick as destinations.
    public var obstacles: () -> [SCNVector3] = { [] }
    /// Wolves that a well-fed rabbit can ride (set by `WolfPackNode`).
    public weak var wolves: WolfPackNode?

    private let dancerScale = max(1, BoardNode.scaleFactor * 0.9) * 1.15  // stay visible on bigger boards

    private var running = Set<ObjectIdentifier>()
    /// A natural resting direction for a spot on the frame: roughly side-on to the default view,
    /// facing along the edge (or inward on the side edges), with a little random variation.
    private static func restingYaw(at p: SCNVector3) -> CGFloat {
        let base: CGFloat
        switch FrameTrack.edge(of: p) {
        case .near, .far: base = Bool.random() ? .pi / 2 : -.pi / 2
        case .left: base = .pi / 2
        case .right: base = -.pi / 2
        }
        return base + CGFloat.random(in: -0.45...0.45)
    }

    /// - Parameters:
    ///   - count: number of dancers (ignored when `spots` is given).
    ///   - spots: positions in board space; defaults to random, well-spaced spots along the frame.
    public init(board: BoardNode, count: Int = 4, spots: [SCNVector3]? = nil) {
        super.init()
        name = "rabbits"
        board.addChildNode(self)

        let size = dancerScale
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
            holder.eulerAngles.y = Self.restingYaw(at: spot)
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
                    (dancer as? RabbitActor)?.startIdle()
                }
            }
        }
    }

    /// Everyone dances (each picks a random routine), then goes back to idling.
    public func dance(duration: TimeInterval = 1.8) {
        for (index, dancer) in dancers.enumerated() where !dancer.isHidden && !isRunning(dancer) {
            let delay = 0.06 * Double(index)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if let rabbit = dancer as? RabbitActor {
                    rabbit.perform(RabbitNode.Dance.allCases.randomElement()!, duration: duration, completion: nil)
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
                                       start.y + (end.y - start.y) * t + air * hopHeight,
                                       start.z + dz * t + right.z * side)
        }

        holder.runAction(.sequence([.wait(duration: delay), .run { _ in
            onMain {
                                holder.eulerAngles = SCNVector3(0, atan2(dx, dz), 0)   // face the direction of travel
                (holder.childNodes.first as? RabbitActor)?.performRunGait(duration: duration, hops: hops)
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
        // Turn to a natural resting direction instead of snapping.
        holder.runAction(.rotateTo(x: 0, y: Self.restingYaw(at: holder.position), z: 0,
                                   duration: 0.4, usesShortestUnitArc: true))
        running.remove(ObjectIdentifier(holder))
        (holder.childNodes.first as? RabbitActor)?.startIdle()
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
            (holder.childNodes.first as? RabbitActor)?.performEat(duration: duration)
            carrot.beEaten(duration: duration) { self?.rideAfterMeal(holder) }
        }
        return true
    }

    // MARK: Riding wolves

    /// A well-fed rabbit hops onto the nearest free wolf's back for a ride. Without a free wolf it just settles.
    private func rideAfterMeal(_ holder: SCNNode) {
        guard let pack = wolves, let wolf = pack.reserveNearestWolf(to: holder.position) else {
            settle(holder)
            return
        }
        let saddle = convertPosition(wolf.saddle.worldPosition, from: nil)
        run(holder, to: saddle) { [weak self] holder in
            self?.mount(holder, on: wolf)
        }
    }

    private func mount(_ holder: SCNNode, on wolf: WolfActor) {
        guard let pack = wolves else { settle(holder); return }
                wolf.saddle.addChildNode(holder)            // ride along with the wolf's trot
        holder.position = SCNVector3Zero
        holder.eulerAngles = SCNVector3Zero          // face where the wolf faces
        // Keep the rabbit's normal size: cancel out whatever scale the wolf (and its saddle) carries.
        let saddleScale = max(hypot3(wolf.saddle.convertVector(SCNVector3(1, 0, 0), to: self)), 0.0001)
        let s = dancerScale / saddleScale
        holder.scale = SCNVector3(s, s, s)
        let duration = pack.ride(wolf) { [weak self] in self?.dismount(holder, from: wolf) }
        (holder.childNodes.first as? RabbitActor)?.performRide(duration: duration + 0.2)
    }

    private func dismount(_ holder: SCNNode, from wolf: WolfActor) {
        let world = holder.worldPosition
        let wolfSpot = wolf.parent?.position ?? convertPosition(world, from: nil)
        addChildNode(holder)                          // back into the troupe
        holder.position = convertPosition(world, from: nil)
        holder.scale = SCNVector3(dancerScale, dancerScale, dancerScale)
        holder.eulerAngles = SCNVector3(0, wolf.parent?.eulerAngles.y ?? 0, 0)
        wolves?.release(wolf)

        // Hop off to a nearby free spot along the frame, whichever side has more room.
        let s = FrameTrack.arcLength(of: wolfSpot)
        let gap = 1.6 * BoardNode.scaleFactor
        let others = dancers.compactMap(\.parent).filter { $0 !== holder && $0.parent === self }.map(\.position) + obstacles()
        let options = [FrameTrack.point(atArcLength: s + gap), FrameTrack.point(atArcLength: s - gap)]
        let landing = options.max { a, b in
            (others.map { hypot($0.x - a.x, $0.z - a.z) }.min() ?? .infinity)
                < (others.map { hypot($0.x - b.x, $0.z - b.z) }.min() ?? .infinity)
        }!
        run(holder, to: landing)
    }
}

/// Length of a vector.
private func hypot3(_ v: SCNVector3) -> CGFloat { sqrt(v.x * v.x + v.y * v.y + v.z * v.z) }
