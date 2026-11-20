import SceneKit
import SpriteKit

/// Owns the `SCNView`, presents `BaseScene`s with transitions and forwards input to the active scene.
public final class SceneDirector {
    public let view: SCNView
    public private(set) var currentScene: BaseScene?
    private var isTransitioning = false

    public init(view: SCNView) {
        self.view = view
        view.antialiasingMode = .multisampling4X
        view.isPlaying = true
        view.backgroundColor = Theme.current.background
        view.allowsCameraControl = false
    }

    public func present(_ scene: BaseScene, transitionDuration: TimeInterval = 0.5) {
        currentScene?.sceneWillDisappear()
        currentScene?.director = nil
        scene.director = self
        scene.layout(viewSize: view.bounds.size)
        currentScene = scene

        let finish = { [weak self] in
            self?.isTransitioning = false
            scene.sceneDidAppear()
        }

        if view.scene != nil && transitionDuration > 0 {
            isTransitioning = true
            let transition = SKTransition.fade(with: scene.theme.background, duration: transitionDuration)
            view.present(scene, with: transition, incomingPointOfView: scene.cameraNode) {
                DispatchQueue.main.async(execute: finish)
            }
        } else {
            view.scene = scene
            view.pointOfView = scene.cameraNode
            finish()
        }
    }

    public func viewDidResize() {
        currentScene?.layout(viewSize: view.bounds.size)
    }

    // MARK: Input

    public func handleClick(at point: CGPoint) {
        guard !isTransitioning, let scene = currentScene else { return }
        scene.handleTap(hitTest(point))
    }

    public var acceptsDrag: Bool { !isTransitioning && currentScene?.acceptsDrag == true }

    public func handleDrag(dx: CGFloat, dy: CGFloat) {
        guard !isTransitioning else { return }
        currentScene?.handleDrag(dx: dx, dy: dy)
    }

    public func handleZoom(by factor: CGFloat) {
        guard !isTransitioning else { return }
        currentScene?.handleZoom(by: factor)
    }

    /// Returns true when the pointer is over something clickable (for cursor feedback).
    @discardableResult
    public func handlePointerMoved(to point: CGPoint) -> Bool {
        guard !isTransitioning, let scene = currentScene else { return false }
        return scene.handleHover(hitTest(point))
    }

    private func hitTest(_ point: CGPoint) -> [SCNHitTestResult] {
        view.hitTest(point, options: [
            .searchMode: SCNHitTestSearchMode.all.rawValue,
            .sortResults: true,
            .ignoreHiddenNodes: true,
        ])
    }
}
