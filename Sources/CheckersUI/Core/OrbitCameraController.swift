import SceneKit

/// Orbits a camera around a target point using yaw / pitch / distance.
/// Drag to rotate, scroll or pinch to zoom, `reset()` to return to the home view.
public final class OrbitCameraController {
    public let cameraNode: SCNNode
    public var target: SCNVector3

    public private(set) var yaw: CGFloat
    public private(set) var pitch: CGFloat
    public private(set) var distance: CGFloat

    public var pitchRange: ClosedRange<CGFloat> = (12 * .pi / 180)...(88 * .pi / 180)
    /// Defaults to 0.5×–1.6× the starting distance.
    public var distanceRange: ClosedRange<CGFloat>
    /// Radians per point of pointer movement.
    public var sensitivity: CGFloat = 0.008

    private let home: (yaw: CGFloat, pitch: CGFloat, distance: CGFloat)

    /// Initializes from the camera's current position relative to `target`.
    public init(cameraNode: SCNNode, target: SCNVector3) {
        self.cameraNode = cameraNode
        self.target = target
        let offset = SCNVector3(cameraNode.position.x - target.x,
                                cameraNode.position.y - target.y,
                                cameraNode.position.z - target.z)
        let d = sqrt(offset.x * offset.x + offset.y * offset.y + offset.z * offset.z)
        distance = d
        distanceRange = (d * 0.5)...(d * 1.6)
        pitch = asin(offset.y / d)
        yaw = atan2(offset.x, offset.z)
        home = (yaw, pitch, distance)
        apply()
    }

    /// Positive `dx` (pointer moved right) spins the board right; positive `dy` (up) tilts toward top-down.
    public func rotate(dx: CGFloat, dy: CGFloat) {
        cameraNode.removeAction(forKey: "orbitReset")
        yaw -= dx * sensitivity
        pitch = (pitch + dy * sensitivity).clamped(to: pitchRange)
        apply()
    }

    /// `factor` > 1 zooms out, < 1 zooms in.
    public func zoom(by factor: CGFloat) {
        distance = (distance * factor).clamped(to: distanceRange)
        apply()
    }

    /// Animates back to the initial view along the orbit (shortest way round).
    public func reset(duration: TimeInterval = 0.6) {
        var startYaw = yaw.truncatingRemainder(dividingBy: 2 * .pi)
        if startYaw > .pi { startYaw -= 2 * .pi }
        if startYaw < -.pi { startYaw += 2 * .pi }
        let start = (yaw: startYaw, pitch: pitch, distance: distance)
        let end = home
        let target = self.target
        yaw = end.yaw; pitch = end.pitch; distance = end.distance

        let action = SCNAction.customAction(duration: duration) { node, elapsed in
            let t = min(elapsed / CGFloat(duration), 1)
            let e = t * t * (3 - 2 * t)
            Self.place(node, target: target,
                       yaw: start.yaw + (end.yaw - start.yaw) * e,
                       pitch: start.pitch + (end.pitch - start.pitch) * e,
                       distance: start.distance + (end.distance - start.distance) * e)
        }
        cameraNode.runAction(action, forKey: "orbitReset")
    }

    private func apply() {
        Self.place(cameraNode, target: target, yaw: yaw, pitch: pitch, distance: distance)
    }

    private static func place(_ node: SCNNode, target: SCNVector3, yaw: CGFloat, pitch: CGFloat, distance: CGFloat) {
        node.position = SCNVector3(target.x + distance * cos(pitch) * sin(yaw),
                                   target.y + distance * sin(pitch),
                                   target.z + distance * cos(pitch) * cos(yaw))
        // Pass world up explicitly: plain look(at:) uses the node's current up and accumulates roll.
        node.look(at: target, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
