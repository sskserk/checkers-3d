import AppKit
import SceneKit

/// Rounded translucent backing plate for grouping UI.
open class PanelNode: SCNNode {
    public let size: CGSize
    public let theme: Theme

    public init(size: CGSize, color: PlatformColor? = nil, cornerRadius: CGFloat = 0.6, theme: Theme = .current) {
        self.size = size
        self.theme = theme
        super.init()
        let rect = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
        path.flatness = 0.01
        let shape = SCNShape(path: path, extrusionDepth: 0.1)
        // Opaque color + material transparency so the panel writes depth and is drawn
        // after the 3D world, hiding it while the controls in front of it stay visible.
        let base = color ?? theme.panel
        let material = Materials.flat(base.withAlphaComponent(1))
        material.transparency = base.alphaComponent
        material.writesToDepthBuffer = true
        material.isDoubleSided = false
        shape.materials = [material]
        let background = SCNNode(geometry: shape)
        background.position.z = -0.1
        background.renderingOrder = 10
        addChildNode(background)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }
}

/// Modal dialog: title, message and a row of buttons on a panel.
public final class DialogNode: PanelNode {
    public let titleLabel: TextNode
    public let messageLabel: TextNode
    public let buttons: [ButtonNode]

    public init(title: String, message: String, buttons: [ButtonNode],
                size: CGSize = CGSize(width: 14, height: 8), theme: Theme = .current) {
        titleLabel = TextNode(title, height: 1.5, color: theme.text, weight: .bold)
        messageLabel = TextNode(message, height: 0.6, color: theme.mutedText, weight: .regular)
        self.buttons = buttons
        super.init(size: size, theme: theme)

        titleLabel.position = SCNVector3(0, size.height / 2 - 1.7, 0.1)
        messageLabel.position = SCNVector3(0, 0.3, 0.1)
        addChildNode(titleLabel)
        addChildNode(messageLabel)

        let spacing: CGFloat = 0.5
        let total = buttons.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(max(buttons.count - 1, 0))
        var x = -total / 2
        for button in buttons {
            button.position = SCNVector3(x + button.size.width / 2, -size.height / 2 + 1.5, 0.25)
            x += button.size.width + spacing
            addChildNode(button)
        }
    }
}
