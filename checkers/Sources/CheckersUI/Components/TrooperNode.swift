import SceneKit

/// An original cartoon space trooper built from primitives. Its appearance comes from a `Look`
/// (share one look to make a uniform squad), and it can carry a flag or a drum.
/// Front faces +z; the origin is between its feet; about 1 unit tall.
public final class TrooperNode: SCNNode {
    public enum Role { case flagBearer, drummer, marcher }
    public enum Helmet: CaseIterable {
        case bubble      // clear glass bubble showing the face
        case visorDome   // suit-colored dome with a glowing visor strip
        case openFace    // white spaceman helmet with a round opening around the face
        case sealed      // fully closed white helmet with a big tinted gold visor over the face
    }

    /// Default suit: parade white.
    public static let white: PlatformColor = .hex(0xF2F4F7)

    /// Accent colors for visor glow, chest light and antenna tip (one per trooper).
    public static let accentColors: [PlatformColor] = [
        .hex(0xF28C38), .hex(0x2BB3A3), .hex(0x8E6CEF), .hex(0xF2C94C), .hex(0x7BC950), .hex(0xEF6F6C), .hex(0x4C9BE8),
    ]

    /// Everything that defines how a trooper looks. Give a whole parade the same look to make it uniform.
    public struct Look {
        public var suit: PlatformColor = TrooperNode.white
        public var accent: PlatformColor
        public var helmet: Helmet
        public var height: CGFloat
        public var hasAntenna: Bool
        public var hasBackpack: Bool
        public var skin: PlatformColor
        public var boots: PlatformColor = .hex(0x2A2F3A)

        public init(suit: PlatformColor = TrooperNode.white, accent: PlatformColor, helmet: Helmet, height: CGFloat = 1,
                    hasAntenna: Bool, hasBackpack: Bool, skin: PlatformColor, boots: PlatformColor = .hex(0x2A2F3A)) {
            self.suit = suit; self.accent = accent; self.helmet = helmet; self.height = height
            self.hasAntenna = hasAntenna; self.hasBackpack = hasBackpack; self.skin = skin; self.boots = boots
        }

        public static let skins: [PlatformColor] = [.hex(0xF1C9A5), .hex(0xC98E62), .hex(0x8D5A3B), .hex(0xFFDCC0)]

        /// A random look (call once and reuse it for identical troopers).
        public static func random() -> Look {
            Look(accent: TrooperNode.accentColors.randomElement()!, helmet: Helmet.allCases.randomElement()!,
                 height: .random(in: 0.9...1.1), hasAntenna: .random(), hasBackpack: .random(),
                 skin: skins.randomElement()!)
        }
    }

    public let role: Role
    private let rig = SCNNode()
    private var leftLeg = SCNNode(), rightLeg = SCNNode()     // hip joints
    private var leftKnee = SCNNode(), rightKnee = SCNNode()   // knee joints
    /// Hip height above the sole, used to size strides so planted feet don't slide.
    private static let legLength: CGFloat = 0.36
    private var leftArm = SCNNode(), rightArm = SCNNode()

    public init(role: Role = .marcher, look: Look = .random()) {
        self.role = role
        super.init()
        name = "trooper"
        addChildNode(rig)
        rig.scale = SCNVector3(1, look.height, 1)
        build(look)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    // MARK: Geometry

    private func build(_ look: Look) {
        let suit = look.suit, accent = look.accent
        let suitMat = Materials.glossy(suit, shininess: 50)
        let trim = Materials.glossy(.hex(0xB9C1CC), shininess: 70)
        let dark = Materials.glossy(.hex(0x2A2F3A), shininess: 40)
        let skin = Materials.matte(look.skin)
        let bootMat = Materials.glossy(look.boots, shininess: 60)
        let glow = Materials.flat(accent)
        let glass = Materials.glossy(PlatformColor(white: 1, alpha: 0.25), shininess: 120)
        glass.transparency = 0.35
        glass.writesToDepthBuffer = false

        @discardableResult
        func part(_ g: SCNGeometry, _ m: SCNMaterial, _ p: SCNVector3, scale: SCNVector3 = SCNVector3(1, 1, 1),
                  euler: SCNVector3 = SCNVector3Zero, in parent: SCNNode? = nil) -> SCNNode {
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.position = p; n.scale = scale; n.eulerAngles = euler
            (parent ?? rig).addChildNode(n)
            return n
        }

        // Torso, chest plate, belt
        part(SCNCapsule(capRadius: 0.12, height: 0.5), suitMat, SCNVector3(0, 0.57, 0), scale: SCNVector3(1, 1, 0.85))
        part(SCNBox(width: 0.14, height: 0.15, length: 0.035, chamferRadius: 0.025), trim, SCNVector3(0, 0.64, 0.095))
        part(SCNSphere(radius: 0.02), glow, SCNVector3(0, 0.64, 0.115))
        part(SCNTorus(ringRadius: 0.115, pipeRadius: 0.02), dark, SCNVector3(0, 0.43, 0), scale: SCNVector3(1, 1, 0.85))

        // Head + helmet
        if look.helmet != .sealed { part(SCNSphere(radius: 0.1), skin, SCNVector3(0, 0.92, 0.01)) }
        switch look.helmet {
        case .bubble:
            for side: CGFloat in [-1, 1] {
                part(SCNSphere(radius: 0.017), dark, SCNVector3(side * 0.045, 0.92, 0.11))
            }
            part(SCNSphere(radius: 0.145), glass, SCNVector3(0, 0.92, 0.01))
            part(SCNTorus(ringRadius: 0.1, pipeRadius: 0.02), trim, SCNVector3(0, 0.8, 0))
        case .sealed:
            let shell = Materials.glossy(TrooperNode.white, shininess: 80)
            let visor = Materials.glossy(.hex(0x8A6A22), shininess: 120)   // tinted gold, like a spacewalk visor
            visor.specular.contents = PlatformColor(white: 1, alpha: 1)
            visor.emission.contents = PlatformColor.hex(0x2A1E08)
            part(SCNSphere(radius: 0.14), shell, SCNVector3(0, 0.93, 0), scale: SCNVector3(1, 1.04, 1))
            // Big rounded visor wrapping the front of the helmet.
            part(SCNSphere(radius: 0.11), visor, SCNVector3(0, 0.935, 0.062), scale: SCNVector3(1.0, 0.8, 0.75))
            part(SCNTorus(ringRadius: 0.1, pipeRadius: 0.02), trim, SCNVector3(0, 0.8, 0))
        case .openFace:
            let shell = Materials.glossy(TrooperNode.white, shininess: 80)
            for side: CGFloat in [-1, 1] {
                part(SCNSphere(radius: 0.017), dark, SCNVector3(side * 0.045, 0.92, 0.11))
            }
            // Shell sits behind the face so the face peeks out of the round opening.
            part(SCNSphere(radius: 0.14), shell, SCNVector3(0, 0.94, -0.04), scale: SCNVector3(1, 1.04, 1))
            part(SCNTorus(ringRadius: 0.085, pipeRadius: 0.024), shell, SCNVector3(0, 0.925, 0.075),
                 euler: SCNVector3(CGFloat.pi / 2, 0, 0))
            part(SCNTorus(ringRadius: 0.1, pipeRadius: 0.02), trim, SCNVector3(0, 0.8, 0))
        case .visorDome:
            part(SCNSphere(radius: 0.13), suitMat, SCNVector3(0, 0.94, 0), scale: SCNVector3(1, 1.06, 1))
            part(SCNCapsule(capRadius: 0.03, height: 0.19), glow, SCNVector3(0, 0.94, 0.112),
                 scale: SCNVector3(1, 1, 0.5), euler: SCNVector3(0, 0, CGFloat.pi / 2))
        }
        if look.hasAntenna {
            part(SCNCylinder(radius: 0.007, height: 0.15), dark, SCNVector3(0.065, 1.12, -0.02))
            part(SCNSphere(radius: 0.022), glow, SCNVector3(0.065, 1.2, -0.02))
        }
        if look.hasBackpack {
            part(SCNBox(width: 0.15, height: 0.25, length: 0.08, chamferRadius: 0.03), trim, SCNVector3(0, 0.62, -0.13))
        }

        // Legs and arms (pivot at hip/shoulder)
        // Two-part legs: thigh from the hip, shin from the knee, boot at the ankle.
        for (side, leg, knee) in [(CGFloat(-1), leftLeg, leftKnee), (CGFloat(1), rightLeg, rightKnee)] {
            leg.position = SCNVector3(side * 0.058, 0.36, 0)
            rig.addChildNode(leg)
            part(SCNCapsule(capRadius: 0.045, height: 0.2), suitMat, SCNVector3(0, -0.08, 0), in: leg)
            knee.position = SCNVector3(0, -0.17, 0)
            leg.addChildNode(knee)
            part(SCNSphere(radius: 0.042), suitMat, SCNVector3Zero, in: knee)
            part(SCNCapsule(capRadius: 0.04, height: 0.19), suitMat, SCNVector3(0, -0.08, 0), in: knee)
            part(SCNBox(width: 0.08, height: 0.06, length: 0.15, chamferRadius: 0.025), bootMat, SCNVector3(0, -0.16, 0.03), in: knee)
        }
        for (side, arm) in [(CGFloat(-1), leftArm), (CGFloat(1), rightArm)] {
            arm.position = SCNVector3(side * 0.148, 0.72, 0)
            arm.eulerAngles.z = side * 0.12
            rig.addChildNode(arm)
            part(SCNCapsule(capRadius: 0.032, height: 0.3), suitMat, SCNVector3(0, -0.13, 0), in: arm)
            part(SCNSphere(radius: 0.037), trim, SCNVector3(0, -0.28, 0), in: arm)
        }

        // Props
        switch role {
        case .flagBearer:
            let pole = SCNNode()
            pole.position = SCNVector3(0, -0.28, 0.02)
            rightArm.addChildNode(pole)
            part(SCNCylinder(radius: 0.012, height: 0.95), trim, SCNVector3(0, 0.3, 0), in: pole)
            part(SCNSphere(radius: 0.03), Materials.glossy(.hex(0xF2C94C), shininess: 90), SCNVector3(0, 0.79, 0), in: pole)
            let flag = SCNNode()
            flag.position = SCNVector3(0, 0.62, 0)
            pole.addChildNode(flag)
            let cloth = Materials.flat(accent)
            cloth.writesToDepthBuffer = true
            part(SCNPlane(width: 0.36, height: 0.22), cloth, SCNVector3(0, 0, -0.18),
                 euler: SCNVector3(0, CGFloat.pi / 2, 0), in: flag)
            flag.runAction(.repeatForever(.sequence([
                .rotateTo(x: 0, y: 0.35, z: 0, duration: 0.45, usesShortestUnitArc: true),
                .rotateTo(x: 0, y: -0.35, z: 0, duration: 0.45, usesShortestUnitArc: true),
            ])))
        case .drummer:
            part(SCNCylinder(radius: 0.11, height: 0.11), Materials.glossy(.hex(0xD94F45), shininess: 60),
                 SCNVector3(0, 0.45, 0.16), euler: SCNVector3(0.25, 0, 0))
            part(SCNCylinder(radius: 0.105, height: 0.115), trim, SCNVector3(0, 0.45, 0.16),
                 scale: SCNVector3(1, 1.02, 1), euler: SCNVector3(0.25, 0, 0))
        case .marcher:
            // Chunky toy rifle carried upright at the right shoulder ("shoulder arms").
            let metal = Materials.glossy(.hex(0x3A3F4A), shininess: 60)
            let grip = Materials.glossy(.hex(0x5B6270), shininess: 30)
            let rifle = SCNNode()
            rifle.position = SCNVector3(0, -0.27, 0.05)       // in the right hand
            rifle.eulerAngles = SCNVector3(0.3, 0, 0)          // counter the arm's bend: muzzle up, leaning back
            rightArm.addChildNode(rifle)
            part(SCNBox(width: 0.05, height: 0.36, length: 0.075, chamferRadius: 0.015), metal, SCNVector3(0, 0.14, 0), in: rifle)
            part(SCNCylinder(radius: 0.017, height: 0.2), metal, SCNVector3(0, 0.41, 0.01), in: rifle)
            part(SCNSphere(radius: 0.022), glow, SCNVector3(0, 0.52, 0.01), in: rifle)
            part(SCNBox(width: 0.045, height: 0.12, length: 0.11, chamferRadius: 0.02), grip, SCNVector3(0, -0.08, -0.01), in: rifle)
            part(SCNBox(width: 0.06, height: 0.05, length: 0.05, chamferRadius: 0.012), grip, SCNVector3(0, 0.12, 0.06), in: rifle)
            part(SCNCylinder(radius: 0.02, height: 0.09), metal, SCNVector3(0, 0.24, -0.045),
                 euler: SCNVector3(0, 0, 0), in: rifle)   // scope
        }
    }

    // MARK: Marching

    /// Marches in place, in step, forever; the parade moves the column.
    ///
    /// A real gait cycle: each leg spends 60% of the cycle planted (sweeping back in a straight line so
    /// the foot stays put on the ground at `groundSpeed`) and 40% swinging forward with the knee bent.
    /// The body rises over the planted leg, shifts weight onto it and twists slightly against the arms.
    /// - Parameters:
    ///   - groundSpeed: how fast the column moves, in this trooper's own units per second.
    ///   - cadence: steps per second.
    public func startMarching(groundSpeed: CGFloat = 0.8, cadence: CGFloat = 2.4) {
        let rig = self.rig, lLeg = leftLeg, rLeg = rightLeg, lKnee = leftKnee, rKnee = rightKnee
        let lArm = leftArm, rArm = rightArm
        let isDrummer = role == .drummer, isFlag = role == .flagBearer, isArmed = role == .marcher
        let period = 2 / cadence                       // one full cycle = left step + right step
        let stance: CGFloat = 0.6                      // fraction of the cycle a foot is on the ground
        let leg = Self.legLength
        // Hip angle range so the planted foot moves back exactly as fast as the body moves forward.
        let amplitude = min(0.7, groundSpeed * stance * period / (2 * leg))
        let rest = rig.position

        /// Hip pitch (positive = foot behind) and knee bend for a leg at cycle phase `p` (0..<1).
        func legPose(_ p: CGFloat) -> (hip: CGFloat, knee: CGFloat, planted: Bool) {
            if p < stance {
                let q = p / stance
                // Heel strike with a slight knee flex that straightens as weight comes on.
                return (-amplitude + 2 * amplitude * q, 0.12 * max(0, 1 - q * 3), true)
            }
            let q = (p - stance) / (1 - stance)
            let eased = q * q * (3 - 2 * q)
            return (amplitude - 2 * amplitude * eased, sin(q * .pi) * 1.1, false)
        }

        let march = SCNAction.customAction(duration: TimeInterval(period)) { _, elapsed in
            let p = (elapsed / period).truncatingRemainder(dividingBy: 1)
            let left = legPose(p)
            let right = legPose((p + 0.5).truncatingRemainder(dividingBy: 1))
            lLeg.eulerAngles.x = left.hip
            rLeg.eulerAngles.x = right.hip
            lKnee.eulerAngles.x = left.knee
            rKnee.eulerAngles.x = right.knee

            // Rise and fall: the body is carried over whichever planted leg is most upright.
            let support = [left, right].filter(\.planted).map { cos($0.hip) }.max() ?? cos(amplitude)
            let bob = leg * (support - cos(amplitude))
            // Weight shift toward the planted foot, a little torso twist with the stride, slight forward lean.
            let shift: CGFloat = (left.planted && !right.planted) ? -1 : (right.planted && !left.planted) ? 1 : 0
            let twist = (left.hip - right.hip) * 0.06
            rig.position = SCNVector3(rest.x + shift * 0.012, rest.y + bob, rest.z)
            rig.eulerAngles = SCNVector3(0.04, twist, -shift * 0.025)

            if isDrummer {
                // A stroke lands on every footfall, alternating hands.
                let beat = (p * 2).truncatingRemainder(dividingBy: 1)
                let stroke = max(0, cos(beat * .pi * 2)) * 0.55
                let leftHand = p < 0.5
                lArm.eulerAngles.x = -1.0 - (leftHand ? stroke : 0)
                rArm.eulerAngles.x = -1.0 - (leftHand ? 0 : stroke)
            } else {
                // Arms swing opposite the legs (left arm follows the right leg).
                lArm.eulerAngles.x = right.hip * 0.85
                // Flag held high, rifle at the shoulder: steady, with just the body's bounce.
                rArm.eulerAngles.x = isFlag ? -0.9 + bob * 0.5 : isArmed ? -0.3 + bob * 0.5 : left.hip * 0.85
            }
        }
        runAction(.repeatForever(march), forKey: "march")
    }
}

/// Every so often a column of varied troopers marches in step straight across the board, then leaves.
public final class ParadeNode: SCNNode {
    /// Seconds between parades (randomized within the range). `nil` stops them.
    public var interval: ClosedRange<TimeInterval>? = 35...60
    /// Formation: troopers side by side in each rank, and number of ranks (2 × 4 = 8 troopers).
    public var files = 2
    public var ranks = 4
    /// Board-space units per second.
    public var speed: CGFloat = 1.3 * BoardNode.scaleFactor / 2

    private let size = max(1, BoardNode.scaleFactor * 0.8)

    public init(board: BoardNode) {
        super.init()
        name = "parade"
        board.addChildNode(self)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    /// Starts the schedule; the first parade comes after `firstDelay` seconds.
    public func start(firstDelay: TimeInterval = 20) {
        runAction(.sequence([.wait(duration: firstDelay), .run { [weak self] _ in
            onMain {
                guard let self else { return }
                self.marchNow()
                self.scheduleNext()
            }
        }]), forKey: "nextParade")
    }

    private func scheduleNext() {
        guard let range = interval else { return }
        runAction(.sequence([.wait(duration: TimeInterval.random(in: range)), .run { [weak self] _ in
            onMain {
                self?.marchNow()
                self?.scheduleNext()
            }
        }]), forKey: "nextParade")
    }

    /// Sends one parade across the board right away in a `files` × `ranks` block:
    /// flag-bearer and drummer side by side in the front rank, marchers behind.
    public func marchNow() {
        let column = SCNNode()
        let leftToRight = Bool.random()
        let spacing: CGFloat = 0.8       // trooper units between ranks
        let fileGap: CGFloat = 0.55      // trooper units between files
        let count = files * ranks
        let roles: [TrooperNode.Role] = [.flagBearer, .drummer] + Array(repeating: .marcher, count: max(0, count - 2))
        // One uniform for the whole squad: identical troopers, marching in perfect step.
        let uniform = TrooperNode.Look(accent: TrooperNode.accentColors.randomElement()!, helmet: .sealed, height: 1.08,
                                       hasAntenna: true, hasBackpack: true,
                                       skin: TrooperNode.Look.skins.randomElement()!, boots: TrooperNode.white)
        for (index, role) in roles.prefix(count).enumerated() {
            let trooper = TrooperNode(role: role, look: uniform)
            let rank = index / files, file = index % files
            trooper.position = SCNVector3((CGFloat(file) - CGFloat(files - 1) / 2) * fileGap, 0, -CGFloat(rank) * spacing)
            trooper.startMarching(groundSpeed: speed / size)   // feet stay planted at the column's speed
            column.addChildNode(trooper)
        }
        column.scale = SCNVector3(size, size, size)

        // March along a line across the middle of the board, between the two armies.
        let halfLength = BoardNode.halfWidth + 1.5 * BoardNode.scaleFactor
        let z = CGFloat.random(in: -0.6...0.6) * BoardNode.squareSize
        let tail = CGFloat(ranks) * spacing * size
        let startX = leftToRight ? -halfLength : halfLength
        let endX = leftToRight ? halfLength + tail : -halfLength - tail
        column.position = SCNVector3(startX, 0, z)
        column.eulerAngles.y = leftToRight ? .pi / 2 : -.pi / 2   // +z (front) points along the march
        column.opacity = 0
        addChildNode(column)

        let duration = TimeInterval(abs(endX - startX) / speed)
        column.runAction(.sequence([
            .group([.fadeIn(duration: 0.6),
                    .moveBy(x: endX - startX, y: 0, z: 0, duration: duration)]),
            .removeFromParentNode(),
        ]))
        column.runAction(.sequence([.wait(duration: duration - 0.8), .fadeOut(duration: 0.8)]))
    }
}
