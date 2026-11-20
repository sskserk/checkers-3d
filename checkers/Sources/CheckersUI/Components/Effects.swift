import AppKit
import SceneKit

/// Ready-made particle effects. Each factory returns a self-removing node:
/// add it with `SCNNode.play(_:at:)` and forget about it.
public enum Effects {
    /// Debris burst plus an expanding shockwave ring, used when a piece is captured.
    public static func captureBurst(color: PlatformColor) -> SCNNode {
        let node = SCNNode()

        let debris = SCNParticleSystem()
        debris.loops = false
        debris.emissionDuration = 0.05
        debris.birthRate = 700
        debris.particleLifeSpan = 0.8
        debris.particleLifeSpanVariation = 0.3
        debris.particleVelocity = 2.6
        debris.particleVelocityVariation = 1.2
        debris.spreadingAngle = 80
        debris.emittingDirection = SCNVector3(0, 1, 0)
        debris.emitterShape = SCNSphere(radius: 0.25)
        debris.acceleration = SCNVector3(0, -7, 0)
        debris.particleSize = 0.07
        debris.particleSizeVariation = 0.04
        debris.particleImage = Self.dotImage
        debris.particleColor = color
        debris.particleColorVariation = SCNVector4(0, 0, 0.25, 0)
        debris.blendMode = .alpha
        debris.particleAngularVelocity = 360
        debris.particleAngularVelocityVariation = 360
        debris.propertyControllers = [.opacity: fadeOut()]
        node.addParticleSystem(debris)

        node.addChildNode(shockwave(color: color.lighter(0.3), maxScale: 3, duration: 0.45))
        node.removeAfter(1.4)
        return node
    }

    /// Rising golden sparkles and a bright ring, used when a piece is crowned.
    public static func crownSparkle(color: PlatformColor = Theme.current.kingTrim) -> SCNNode {
        let node = SCNNode()

        let sparkles = SCNParticleSystem()
        sparkles.loops = false
        sparkles.emissionDuration = 0.6
        sparkles.birthRate = 160
        sparkles.particleLifeSpan = 1.1
        sparkles.particleLifeSpanVariation = 0.4
        sparkles.emitterShape = SCNTorus(ringRadius: 0.42, pipeRadius: 0.02)
        sparkles.birthLocation = .surface
        sparkles.emittingDirection = SCNVector3(0, 1, 0)
        sparkles.spreadingAngle = 15
        sparkles.particleVelocity = 1.6
        sparkles.particleVelocityVariation = 0.6
        sparkles.particleSize = 0.09
        sparkles.particleSizeVariation = 0.05
        sparkles.particleImage = Self.glowImage
        sparkles.particleColor = color
        sparkles.blendMode = .additive
        sparkles.propertyControllers = [.opacity: fadeOut(), .size: shrink()]
        node.addParticleSystem(sparkles)

        node.addChildNode(shockwave(color: color, maxScale: 2.4, duration: 0.6))
        node.removeAfter(2)
        return node
    }

    /// Multicolored tumbling confetti over an area of `width × depth`, used on victory.
    public static func confetti(width: CGFloat = 9, depth: CGFloat = 9, duration: TimeInterval = 3) -> SCNNode {
        let node = SCNNode()
        let colors: [PlatformColor] = [.hex(0xF94144), .hex(0xF9C74F), .hex(0x90BE6D), .hex(0x43AA8B), .hex(0x577590), .hex(0xF3722C)]

        for color in colors {
            let system = SCNParticleSystem()
            system.loops = false
            system.emissionDuration = duration
            system.birthRate = 30
            system.particleLifeSpan = 3.5
            system.emitterShape = SCNBox(width: width, height: 0.01, length: depth, chamferRadius: 0)
            system.birthLocation = .surface
            system.emittingDirection = SCNVector3(0, -1, 0)
            system.particleVelocity = 1.2
            system.particleVelocityVariation = 0.8
            system.spreadingAngle = 25
            system.acceleration = SCNVector3(0, -1.6, 0)
            system.particleSize = 0.09
            system.particleSizeVariation = 0.03
            system.particleImage = Self.confettiImage
            system.particleColor = color
            system.blendMode = .alpha
            system.orientationMode = .free
            system.particleAngularVelocity = 300
            system.particleAngularVelocityVariation = 300
            system.propertyControllers = [.opacity: fadeOut(holdUntil: 0.8)]
            node.addParticleSystem(system)
        }
        node.removeAfter(duration + 4)
        return node
    }

    // MARK: Helpers

    private static func shockwave(color: PlatformColor, maxScale: CGFloat, duration: TimeInterval) -> SCNNode {
        let ring = SCNTorus(ringRadius: 0.3, pipeRadius: 0.03)
        ring.ringSegmentCount = 48
        let material = Materials.flat(color)
        material.blendMode = .add
        ring.materials = [material]
        let node = SCNNode(geometry: ring)
        node.position.y = 0.05
        let grow = SCNAction.scale(to: maxScale, duration: duration)
        grow.timingMode = .easeOut
        node.runAction(.sequence([.group([grow, .fadeOut(duration: duration)]), .removeFromParentNode()]))
        return node
    }

    private static func fadeOut(holdUntil hold: Double = 0.4) -> SCNParticlePropertyController {
        let animation = CAKeyframeAnimation()
        animation.values = [1, 1, 0]
        animation.keyTimes = [0, NSNumber(value: hold), 1]
        return SCNParticlePropertyController(animation: animation)
    }

    private static func shrink() -> SCNParticlePropertyController {
        let animation = CAKeyframeAnimation()
        animation.values = [1, 0.2]
        animation.keyTimes = [0, 1]
        return SCNParticlePropertyController(animation: animation)
    }

    private static let dotImage = makeImage(size: 32) { rect in
        NSColor.white.setFill()
        NSBezierPath(ovalIn: rect.insetBy(dx: 2, dy: 2)).fill()
    }

    private static let glowImage = makeImage(size: 64) { rect in
        let gradient = NSGradient(colors: [.white, NSColor.white.withAlphaComponent(0.5), .clear])
        gradient?.draw(in: NSBezierPath(ovalIn: rect), relativeCenterPosition: .zero)
    }

    private static let confettiImage = makeImage(size: 32) { rect in
        NSColor.white.setFill()
        NSBezierPath(rect: NSRect(x: 4, y: 10, width: 24, height: 12)).fill()
    }

    private static func makeImage(size: CGFloat, draw: @escaping (NSRect) -> Void) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            draw(rect)
            return true
        }
    }
}

public extension SCNNode {
    /// Adds an effect node (from `Effects`) as a child at `position` in this node's space.
    func play(_ effect: SCNNode, at position: SCNVector3) {
        effect.position = position
        addChildNode(effect)
    }

    /// Removes the node from its parent after `seconds`.
    func removeAfter(_ seconds: TimeInterval) {
        runAction(.sequence([.wait(duration: seconds), .removeFromParentNode()]))
    }
}
