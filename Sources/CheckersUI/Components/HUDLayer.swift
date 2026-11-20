import SceneKit

/// Screen-space UI layer attached to the camera.
///
/// Children use a resolution-independent coordinate system: the visible area is always
/// 20 units tall (y ∈ -10…10) and `20 × aspect` units wide. Nodes are pinned to an anchor
/// with an offset and repositioned automatically when the view resizes.
public final class HUDLayer: SCNNode {
    public enum Anchor {
        case topLeft, top, topRight
        case left, center, right
        case bottomLeft, bottom, bottomRight
    }

    public static let halfHeight: CGFloat = 10
    /// Distance in front of the camera. Kept small so HUD always renders in front of the world.
    private let distance: CGFloat = 1

    public private(set) var halfWidth: CGFloat = 13.3

    private var pinned: [(node: SCNNode, anchor: Anchor, offset: SCNVector3)] = []

    public override init() {
        super.init()
        name = "hud"
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    /// Adds `node` pinned to `anchor`. `offset.z` > 0 brings the node closer to the viewer.
    public func add(_ node: SCNNode, anchor: Anchor = .center, offset: SCNVector3 = SCNVector3Zero) {
        pinned.removeAll { $0.node === node }
        pinned.append((node, anchor, offset))
        addChildNode(node)
        node.position = point(for: anchor, offset: offset)
    }

    public func remove(_ node: SCNNode) {
        pinned.removeAll { $0.node === node }
        node.removeFromParentNode()
    }

    public func layout(viewSize: CGSize, fieldOfView: CGFloat) {
        guard viewSize.width > 0, viewSize.height > 0 else { return }
        let visibleHalfHeight = distance * tan(fieldOfView * .pi / 360)
        let s = visibleHalfHeight / Self.halfHeight
        scale = SCNVector3(s, s, s)
        position = SCNVector3(0, 0, -distance)
        halfWidth = Self.halfHeight * viewSize.width / viewSize.height
        pinned.removeAll { $0.node.parent !== self }
        for item in pinned {
            item.node.position = point(for: item.anchor, offset: item.offset)
        }
    }

    private func point(for anchor: Anchor, offset: SCNVector3) -> SCNVector3 {
        let w = halfWidth, h = Self.halfHeight
        let base: (CGFloat, CGFloat) = switch anchor {
        case .topLeft: (-w, h)
        case .top: (0, h)
        case .topRight: (w, h)
        case .left: (-w, 0)
        case .center: (0, 0)
        case .right: (w, 0)
        case .bottomLeft: (-w, -h)
        case .bottom: (0, -h)
        case .bottomRight: (w, -h)
        }
        return SCNVector3(base.0 + offset.x, base.1 + offset.y, offset.z)
    }
}
