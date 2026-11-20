import SceneKit
import CheckersEngine

/// A checkers piece (man or king) with selection, movement, capture and crowning animations.
/// The node's origin sits on the playing surface; place it with `BoardNode.position(for:)`.
public final class PieceNode: SCNNode {
    public static let radius: CGFloat = 0.4
    public static let thickness: CGFloat = 0.15

    public let color: PieceColor
    public var square: Square
    public private(set) var isKing = false
    public private(set) var isSelected = false

    /// Lifts on selection; separate from the node itself so movement and lifting don't interfere.
    private let liftNode = SCNNode()
    private let halo = SCNNode()
    private let theme: Theme

    public init(color: PieceColor, square: Square, isKing: Bool = false, theme: Theme = .current) {
        self.color = color
        self.square = square
        self.theme = theme
        super.init()
        name = "piece"
        addChildNode(liftNode)
        liftNode.addChildNode(Self.makeDisc(color: theme.color(for: color), theme: theme))
        buildHalo()
        if isKing { crown(animated: false) }
        castsShadow = true
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    // MARK: Geometry

    private static func makeDisc(color: PlatformColor, theme: Theme) -> SCNNode {
        let disc = SCNNode()
        let body = SCNCylinder(radius: radius, height: thickness)
        body.radialSegmentCount = 48
        body.materials = [Materials.glossy(color, shininess: 70)]
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position.y = thickness / 2
        disc.addChildNode(bodyNode)

        // Decorative grooves on top.
        for (ringRadius, pipe) in [(radius * 0.72, 0.022), (radius * 0.42, 0.018)] as [(CGFloat, CGFloat)] {
            let ring = SCNTorus(ringRadius: ringRadius, pipeRadius: pipe)
            ring.ringSegmentCount = 48
            ring.materials = [Materials.glossy(color.darker(0.25), shininess: 40)]
            let ringNode = SCNNode(geometry: ring)
            ringNode.position.y = thickness
            disc.addChildNode(ringNode)
        }
        return disc
    }

    private func buildHalo() {
        let ring = SCNTorus(ringRadius: Self.radius + 0.06, pipeRadius: 0.035)
        ring.ringSegmentCount = 48
        let material = Materials.flat(theme.highlightSelected.withAlphaComponent(1))
        ring.materials = [material]
        halo.geometry = ring
        halo.position.y = 0.02
        halo.isHidden = true
        addChildNode(halo)
    }

    // MARK: State

    public func setSelected(_ selected: Bool, animated: Bool = true) {
        guard selected != isSelected else { return }
        isSelected = selected
        let lift: CGFloat = selected ? 0.22 : 0
        liftNode.removeAction(forKey: "lift")
        if animated {
            let move = SCNAction.move(to: SCNVector3(0, lift, 0), duration: 0.15)
            move.timingMode = .easeOut
            liftNode.runAction(move, forKey: "lift")
        } else {
            liftNode.position.y = lift
        }
        halo.isHidden = !selected
        if selected { halo.startPulsing(min: 0.35) } else { halo.stopPulsing() }
    }

    /// Stacks a second disc with a gold band on top.
    public func crown(animated: Bool = true) {
        guard !isKing else { return }
        isKing = true
        let top = Self.makeDisc(color: theme.color(for: color), theme: theme)
        let band = SCNTorus(ringRadius: Self.radius - 0.02, pipeRadius: 0.035)
        band.ringSegmentCount = 48
        band.materials = [Materials.glossy(theme.kingTrim, shininess: 90)]
        let bandNode = SCNNode(geometry: band)
        bandNode.position.y = Self.thickness * 0.5
        top.addChildNode(bandNode)
        liftNode.addChildNode(top)

        let restY = Self.thickness
        guard animated else {
            top.position.y = restY
            return
        }
        top.position.y = restY + 1.6
        top.opacity = 0
        let drop = SCNAction.move(to: SCNVector3(0, restY, 0), duration: 0.35)
        drop.timingMode = .easeIn
        top.runAction(.group([drop, .fadeIn(duration: 0.2)]))
    }

    // MARK: Animations

    /// Moves through `points` (board-space positions), hopping in an arc between each.
    /// `onHop(i)` fires on the main queue as hop `i` lands; `completion` after the last one.
    public func move(through points: [SCNVector3], hopDuration: TimeInterval = 0.3, arcHeight: CGFloat = 0.5,
                     onHop: ((Int) -> Void)? = nil, completion: (() -> Void)? = nil) {
        var actions: [SCNAction] = []
        var start = position
        start.y = 0
        for (index, end) in points.enumerated() {
            let from = start
            let hop = SCNAction.customAction(duration: hopDuration) { node, elapsed in
                let t = min(max(elapsed / CGFloat(hopDuration), 0), 1)
                let eased = t * t * (3 - 2 * t)
                node.position = SCNVector3(from.x + (end.x - from.x) * eased,
                                           sin(t * .pi) * arcHeight,
                                           from.z + (end.z - from.z) * eased)
            }
            actions.append(hop)
            actions.append(.run { _ in onMain { onHop?(index) } })
            start = end
        }
        runAction(.sequence(actions), forKey: "move") {
            onMain { completion?() }
        }
    }

    /// Captured: rise, shrink and fade out, then remove from the scene.
    public func vanish(completion: (() -> Void)? = nil) {
        let rise = SCNAction.moveBy(x: 0, y: 0.5, z: 0, duration: 0.3)
        rise.timingMode = .easeOut
        runAction(.sequence([
            .group([rise, .fadeOut(duration: 0.3), .scale(to: 0.4, duration: 0.3)]),
            .removeFromParentNode(),
        ])) {
            onMain { completion?() }
        }
    }
}
