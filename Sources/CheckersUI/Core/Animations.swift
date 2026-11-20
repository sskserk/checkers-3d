import SceneKit

/// Small reusable animation helpers available on every node.
public extension SCNNode {
    /// Horizontal shake, e.g. to signal an invalid action.
    func shake(amplitude: CGFloat = 0.25) {
        let d = 0.05
        let seq = SCNAction.sequence([
            .moveBy(x: amplitude, y: 0, z: 0, duration: d),
            .moveBy(x: -2 * amplitude, y: 0, z: 0, duration: d * 2),
            .moveBy(x: 2 * amplitude, y: 0, z: 0, duration: d * 2),
            .moveBy(x: -amplitude, y: 0, z: 0, duration: d),
        ])
        runAction(seq, forKey: "shake")
    }

    /// Scale up from zero with a slight overshoot.
    func popIn(duration: TimeInterval = 0.35) {
        scale = SCNVector3(0.01, 0.01, 0.01)
        opacity = 0
        let grow = SCNAction.scale(to: 1.06, duration: duration * 0.7)
        grow.timingMode = .easeOut
        let settle = SCNAction.scale(to: 1, duration: duration * 0.3)
        runAction(.group([.fadeIn(duration: duration * 0.5), .sequence([grow, settle])]))
    }

    /// Fade + shrink, then remove from the parent.
    func popOut(duration: TimeInterval = 0.25, completion: (() -> Void)? = nil) {
        let shrink = SCNAction.scale(to: 0.01, duration: duration)
        shrink.timingMode = .easeIn
        runAction(.sequence([.group([shrink, .fadeOut(duration: duration)]), .removeFromParentNode()])) {
            DispatchQueue.main.async { completion?() }
        }
    }

    /// Repeating opacity pulse, keyed so it can be stopped with `removeAction(forKey: "pulse")`.
    func startPulsing(min: CGFloat = 0.45, max: CGFloat = 1, period: TimeInterval = 0.9) {
        let half = period / 2
        let down = SCNAction.fadeOpacity(to: min, duration: half)
        let up = SCNAction.fadeOpacity(to: max, duration: half)
        down.timingMode = .easeInEaseOut
        up.timingMode = .easeInEaseOut
        runAction(.repeatForever(.sequence([down, up])), forKey: "pulse")
    }

    func stopPulsing(restoreOpacity: CGFloat = 1) {
        removeAction(forKey: "pulse")
        opacity = restoreOpacity
    }

    /// Walks up the parent chain and returns the first ancestor (or self) of type `T`.
    func firstAncestor<T>(of type: T.Type) -> T? {
        var node: SCNNode? = self
        while let current = node {
            if let match = current as? T { return match }
            node = current.parent
        }
        return nil
    }

    func isDescendant(of ancestor: SCNNode) -> Bool {
        var node: SCNNode? = self
        while let current = node {
            if current === ancestor { return true }
            node = current.parent
        }
        return false
    }
}

/// Runs `body` on the main queue (SceneKit action callbacks arrive on the render thread).
func onMain(_ body: @escaping () -> Void) {
    if Thread.isMainThread { body() } else { DispatchQueue.main.async(execute: body) }
}
