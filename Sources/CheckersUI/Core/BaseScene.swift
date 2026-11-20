import SceneKit
import CheckersEngine

/// A node that reacts to clicks/taps and hover (buttons, toggles, …).
public protocol InteractiveNode: SCNNode {
    var isEnabled: Bool { get }
    func setHovered(_ hovered: Bool)
    func performTap()
}

/// Base class for every screen in the game.
///
/// Provides a camera rig, a standard three-light setup, a camera-attached `HUDLayer`
/// for screen-space UI, button hit-testing/hover handling, and an optional modal node
/// that captures all input while shown (dialogs).
open class BaseScene: SCNScene {
    public let theme: Theme
    /// Rotate/move this to move the camera; the camera and HUD follow.
    public let cameraRig = SCNNode()
    public let cameraNode = SCNNode()
    public let hud = HUDLayer()
    public weak var director: SceneDirector?

    /// While set, only interactive nodes inside it receive input and world taps are suppressed.
    public var modalNode: SCNNode?

    /// When set, dragging orbits the camera and scrolling/pinching zooms. See `enableOrbit(target:)`.
    public private(set) var orbit: OrbitCameraController?

    private weak var hoveredNode: InteractiveNode?

    public init(theme: Theme = .current) {
        self.theme = theme
        super.init()
        background.contents = theme.background
        setupCamera()
        setupLights()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // MARK: Setup

    private func setupCamera() {
        let camera = SCNCamera()
        camera.fieldOfView = 45
        camera.zNear = 0.1
        camera.zFar = 200
        cameraNode.camera = camera
        cameraNode.name = "camera"
        cameraNode.position = SCNVector3(0, 10, 10)
        cameraNode.look(at: SCNVector3Zero)
        cameraRig.addChildNode(cameraNode)
        rootNode.addChildNode(cameraRig)
        cameraNode.addChildNode(hud)

        // Soft "headlight" so camera-facing UI is always readable.
        let head = SCNLight()
        head.type = .directional
        head.intensity = 350
        let headNode = SCNNode()
        headNode.light = head
        cameraNode.addChildNode(headNode)
    }

    private func setupLights() {
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 380
        ambient.color = PlatformColor(white: 0.9, alpha: 1)
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        rootNode.addChildNode(ambientNode)

        let key = SCNLight()
        key.type = .directional
        key.intensity = 800
        key.castsShadow = true
        key.shadowMode = .deferred
        key.shadowColor = PlatformColor(white: 0, alpha: 0.45)
        key.shadowRadius = 4
        key.shadowSampleCount = 8
        key.orthographicScale = CGFloat(max(Board.columns, Board.rows))
        key.automaticallyAdjustsShadowProjection = true
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.position = SCNVector3(-4, 12, 6)
        keyNode.look(at: SCNVector3Zero)
        rootNode.addChildNode(keyNode)
    }

    // MARK: Lifecycle (override points)

    /// Called after the scene is on screen and the transition finished.
    open func sceneDidAppear() {}
    /// Called right before the director replaces this scene.
    open func sceneWillDisappear() {}

    /// Re-lays out screen-space UI. Override to adapt the camera too; call super.
    open func layout(viewSize: CGSize) {
        hud.layout(viewSize: viewSize, fieldOfView: cameraNode.camera?.fieldOfView ?? 45)
    }

    /// Taps that did not hit an interactive node. `hits` are sorted nearest first.
    open func handleWorldTap(_ hits: [SCNHitTestResult]) {}

    /// Lets the user rotate/zoom the camera around `target`, starting from its current position.
    public func enableOrbit(target: SCNVector3) {
        orbit = OrbitCameraController(cameraNode: cameraNode, target: target)
    }

    /// Pointer drag in view points (y up). Default: orbit the camera if enabled.
    open func handleDrag(dx: CGFloat, dy: CGFloat) {
        orbit?.rotate(dx: dx, dy: dy)
    }

    /// Zoom request; factor > 1 zooms out. Default: orbit zoom if enabled.
    open func handleZoom(by factor: CGFloat) {
        orbit?.zoom(by: factor)
    }

    /// Whether drags should be treated as camera rotation (vs. ignored).
    open var acceptsDrag: Bool { orbit != nil }

    // MARK: Input routing (called by SceneDirector)

    func handleTap(_ hits: [SCNHitTestResult]) {
        if let target = interactive(in: hits) {
            if target.isEnabled { target.performTap() }
            return
        }
        if modalNode == nil { handleWorldTap(hits) }
    }

    /// Returns true when the pointer is over an enabled interactive node.
    @discardableResult
    func handleHover(_ hits: [SCNHitTestResult]) -> Bool {
        let target = interactive(in: hits).flatMap { $0.isEnabled ? $0 : nil }
        if target !== hoveredNode {
            hoveredNode?.setHovered(false)
            target?.setHovered(true)
            hoveredNode = target
        }
        return target != nil
    }

    private func interactive(in hits: [SCNHitTestResult]) -> InteractiveNode? {
        guard let nearest = hits.first?.node else { return nil }
        if let modal = modalNode, !nearest.isDescendant(of: modal) { return nil }
        return nearest.firstAncestor(of: InteractiveNode.self)
    }
}
