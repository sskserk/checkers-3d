import SceneKit
import CheckersEngine

/// HUD badge: a small 3D piece icon, a player name and a piece count.
public final class PlayerBadgeNode: SCNNode {
    public enum Alignment { case leading, trailing }

    public var count: Int = 0 {
        didSet { countLabel.text = "\(count)" }
    }

    /// Highlights the badge of the side to move.
    public var isActive = false {
        didSet { indicator.isHidden = !isActive }
    }

    private let icon: PieceNode
    private let nameLabel: TextNode
    private let countLabel: TextNode
    private let indicator: SCNNode

    public init(name: String, color: PieceColor, alignment: Alignment = .leading, theme: Theme = .current) {
        icon = PieceNode(color: color, square: Square(-1, -1), theme: theme)
        nameLabel = TextNode(name, height: 0.6, color: theme.mutedText)
        countLabel = TextNode("12", height: 1.0, color: theme.text, weight: .bold)
        let bar = SCNPlane(width: 3.6, height: 0.12)
        bar.cornerRadius = 0.06
        bar.materials = [Materials.flat(theme.buttonSelected)]
        indicator = SCNNode(geometry: bar)
        super.init()

        // Stand the piece up to face the viewer, tilted so its depth is visible.
        icon.eulerAngles = SCNVector3(CGFloat.pi / 2 - 0.5, 0, 0)
        icon.scale = SCNVector3(1.7, 1.7, 1.7)

        let sign: CGFloat = alignment == .leading ? 1 : -1
        icon.position = SCNVector3(sign * 0.75, 0, 0)
        let labelX = sign * (1.7 + nameLabel.width / 2)
        nameLabel.position = SCNVector3(labelX, 0.45, 0)
        countLabel.position = SCNVector3(labelX, -0.5, 0)
        indicator.position = SCNVector3(sign * (0.1 + bar.width / 2), -1.35, 0)
        indicator.isHidden = true
        indicator.startPulsing(min: 0.5, period: 1.4)
        [icon, nameLabel, countLabel, indicator].forEach(addChildNode)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }
}
