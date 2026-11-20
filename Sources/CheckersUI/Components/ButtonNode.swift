import AppKit
import SceneKit

/// Rounded, beveled 3D push button with a text label, hover and press feedback.
public final class ButtonNode: SCNNode, InteractiveNode {
    public enum Style {
        case primary    // main call to action
        case secondary  // everything else
        case toggle     // part of a segmented control; colored when selected
    }

    public var action: (() -> Void)?
    public var title: String { get { label.text } set { label.text = newValue } }
    public let size: CGSize
    public let style: Style

    public var isEnabled = true { didSet { opacity = isEnabled ? 1 : 0.4; refreshColor() } }
    public var isSelected = false { didSet { refreshColor() } }

    private let body = SCNNode()
    private let label: TextNode
    private let material: SCNMaterial
    private let theme: Theme
    private var isHovered = false
    private static let depth: CGFloat = 0.35

    public init(title: String, size: CGSize = CGSize(width: 4.4, height: 1.3), style: Style = .secondary,
                theme: Theme = .current, action: (() -> Void)? = nil) {
        self.size = size
        self.style = style
        self.theme = theme
        self.action = action
        self.material = Materials.glossy(theme.buttonSecondary, shininess: 30)
        self.label = TextNode(title, height: size.height * 0.42, color: theme.buttonText, depth: 0.04)
        super.init()

        let rect = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        let radius = min(size.height, size.width) * 0.3
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        path.flatness = 0.01
        let shape = SCNShape(path: path, extrusionDepth: Self.depth)
        shape.chamferRadius = 0.08
        shape.materials = [material]
        body.geometry = shape
        addChildNode(body)

        label.position = SCNVector3(0, 0, Self.depth / 2 + 0.05)
        addChildNode(label)
        refreshColor()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    private var baseColor: PlatformColor {
        switch style {
        case .primary: theme.buttonPrimary
        case .secondary: theme.buttonSecondary
        case .toggle: isSelected ? theme.buttonSelected : theme.buttonSecondary
        }
    }

    private func refreshColor() {
        material.diffuse.contents = (isHovered && isEnabled) ? baseColor.lighter(0.18) : baseColor
    }

    // MARK: InteractiveNode

    public func setHovered(_ hovered: Bool) {
        isHovered = hovered
        refreshColor()
        let action = SCNAction.scale(to: hovered ? 1.06 : 1, duration: 0.12)
        action.timingMode = .easeOut
        runAction(action, forKey: "hover")
    }

    public func performTap() {
        guard isEnabled else { return }
        let press = SCNAction.sequence([
            .scale(to: 0.9, duration: 0.07),
            .scale(to: isHovered ? 1.06 : 1, duration: 0.1),
        ])
        runAction(press, forKey: "press")
        // Fire immediately so the UI feels responsive; the animation plays alongside.
        action?()
    }
}
