import SceneKit

/// Centered 3D text label whose size is given in world/HUD units instead of font points.
public final class TextNode: SCNNode {
    private static let fontSize: CGFloat = 40

    public var text: String { didSet { if text != oldValue { rebuild() } } }
    public var color: PlatformColor { didSet { textGeometry?.materials.forEach { $0.diffuse.contents = color } } }
    public let height: CGFloat
    private let weight: PlatformFont.Weight
    private let depth: CGFloat
    private let lit: Bool
    private let content = SCNNode()

    private var textGeometry: SCNText? { content.geometry as? SCNText }

    /// - Parameters:
    ///   - height: approximate cap-to-descender height of the text in parent units.
    ///   - depth: extrusion depth in parent units (0 for flat text).
    ///   - lit: when false the text ignores lighting (always full color).
    public init(_ text: String, height: CGFloat = 1, color: PlatformColor = Theme.current.text,
                weight: PlatformFont.Weight = Theme.current.fontWeight, depth: CGFloat = 0.08, lit: Bool = false) {
        self.text = text
        self.color = color
        self.height = height
        self.weight = weight
        self.depth = depth
        self.lit = lit
        super.init()
        addChildNode(content)
        rebuild()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    /// Rendered width in parent units.
    public var width: CGFloat {
        let (minB, maxB) = content.boundingBox
        return (maxB.x - minB.x) * content.scale.x
    }

    private func rebuild() {
        let s = height / Self.fontSize
        let geometry = SCNText(string: text, extrusionDepth: max(depth / s, 0.01))
        geometry.font = PlatformFont.systemFont(ofSize: Self.fontSize, weight: weight)
        geometry.flatness = 0.15
        let material = lit ? Materials.glossy(color, shininess: 20) : Materials.flat(color)
        material.writesToDepthBuffer = true
        geometry.materials = [material]
        content.geometry = geometry
        content.scale = SCNVector3(s, s, s)
        let (minB, maxB) = geometry.boundingBox
        content.pivot = SCNMatrix4MakeTranslation((minB.x + maxB.x) / 2, (minB.y + maxB.y) / 2, (minB.z + maxB.z) / 2)
    }
}
