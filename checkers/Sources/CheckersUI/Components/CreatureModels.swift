import Foundation
import SceneKit

// MARK: - What the game asks of its creatures

/// Behaviors the rabbit troupe drives. Implemented by the procedural `RabbitNode` and by `ModelRabbitNode`
/// (an imported, rigged 3D model). Front faces +z; origin on the ground.
public protocol RabbitActor: SCNNode {
    func startIdle()
    func perform(_ dance: RabbitNode.Dance, duration: TimeInterval, completion: (() -> Void)?)
    func performRunGait(duration: TimeInterval, hops: Int)
    func performEat(duration: TimeInterval)
    func performRide(duration: TimeInterval)
}

/// Behaviors the wolf pack drives. Implemented by the procedural `WolfNode` and by `ModelWolfNode`.
public protocol WolfActor: SCNNode {
    /// Where a rider sits.
    var saddle: SCNNode { get }
    func startIdle()
    func performWalkGait(duration: TimeInterval, groundSpeed: CGFloat)
    func nudge(onContact: @escaping () -> Void, completion: (() -> Void)?)
}

extension RabbitNode: RabbitActor {}
extension WolfNode: WolfActor {}

// MARK: - Finding and loading model files

/// Loads rigged, animated creature models from disk so realistic assets can replace the built-in ones
/// without code changes.
///
/// Drop files into a `Models` folder (searched in order: `$CHECKERS_MODELS`, `./Models`,
/// `~/Library/Application Support/Checkers/Models`). Formats: `.usdz`, `.usd`, `.scn`, `.dae`.
///
/// - `wolf.usdz` – the wolf mesh (any embedded animation becomes its idle/walk loop).
/// - `wolf_idle`, `wolf_walk`, `wolf_run`, `wolf_attack` – optional clip files (same skeleton).
/// - `rabbit.usdz` – the rabbit mesh.
/// - `rabbit_idle`, `rabbit_hop`, `rabbit_eat`, `rabbit_jump`, `rabbit_sit` – optional clip files.
///
/// Optional `models.json` tweaks each creature: `{"wolf": {"height": 0.8, "yawDegrees": 90}, "rabbit": {...}}`
/// (`height` in board-creature units; `yawDegrees` turns the model so its front faces +z).
public enum ModelLibrary {
    public enum Creature: String { case wolf, rabbit }

    struct Spec {
        let scene: SCNScene
        /// Clip name → animation players keyed by the bone/node name they drive.
        let clips: [String: [String: SCNAnimationPlayer]]
        let height: CGFloat
        let yaw: CGFloat
    }

    private static let extensions = ["usdz", "usd", "usda", "usdc", "scn", "dae"]
    private static let defaultHeight: [Creature: CGFloat] = [.wolf: 0.85, .rabbit: 0.5]
    nonisolated(unsafe) private static var cache: [Creature: Spec?] = [:]

    /// Folders searched for model files, in priority order.
    public static var searchFolders: [URL] {
        var folders: [URL] = []
        if let env = ProcessInfo.processInfo.environment["CHECKERS_MODELS"] { folders.append(URL(fileURLWithPath: env)) }
        folders.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Models"))
        if let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            folders.append(support.appendingPathComponent("Checkers/Models"))
        }
        return folders
    }

    public static func isAvailable(_ creature: Creature) -> Bool { spec(for: creature) != nil }

    static func spec(for creature: Creature) -> Spec? {
        if let cached = cache[creature] { return cached }
        let loaded = load(creature)
        cache[creature] = loaded
        return loaded
    }

    private static func file(named base: String) -> URL? {
        for folder in searchFolders {
            for ext in extensions {
                let url = folder.appendingPathComponent("\(base).\(ext)")
                if FileManager.default.fileExists(atPath: url.path) { return url }
            }
        }
        return nil
    }

    private static func load(_ creature: Creature) -> Spec? {
        guard let url = file(named: creature.rawValue),
              let scene = try? SCNScene(url: url, options: [.animationImportPolicy: SCNSceneSource.AnimationImportPolicy.doNotPlay])
        else { return nil }

        var clips: [String: [String: SCNAnimationPlayer]] = [:]
        // Animations embedded in the model itself act as the default loop.
        let embedded = players(in: scene.rootNode)
        if !embedded.isEmpty { clips["default"] = embedded }
        for clip in ["idle", "walk", "run", "attack", "hop", "eat", "jump", "sit"] {
            guard let clipURL = file(named: "\(creature.rawValue)_\(clip)"),
                  let clipScene = try? SCNScene(url: clipURL, options: [.animationImportPolicy: SCNSceneSource.AnimationImportPolicy.doNotPlay])
            else { continue }
            let found = players(in: clipScene.rootNode)
            if !found.isEmpty { clips[clip] = found }
        }

        let overrides = settings()[creature.rawValue] ?? [:]
        let height = (overrides["height"] as? Double).map { CGFloat($0) } ?? defaultHeight[creature]!
        let yaw = CGFloat((overrides["yawDegrees"] as? Double) ?? 0) * .pi / 180
        return Spec(scene: scene, clips: clips, height: height, yaw: yaw)
    }

    private static func settings() -> [String: [String: Any]] {
        for folder in searchFolders {
            let url = folder.appendingPathComponent("models.json")
            if let data = try? Data(contentsOf: url),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]] {
                return json
            }
        }
        return [:]
    }

    /// Every animation player in a node tree, keyed by the name of the node it animates.
    private static func players(in root: SCNNode) -> [String: SCNAnimationPlayer] {
        var result: [String: SCNAnimationPlayer] = [:]
        root.enumerateHierarchy { node, _ in
            for key in node.animationKeys {
                guard let player = node.animationPlayer(forKey: key) else { continue }
                player.stop()
                result[node.name ?? key] = player
            }
        }
        return result
    }
}

// MARK: - A creature backed by an imported model

/// Wraps an imported model: normalizes size/orientation/grounding and plays named clips on its skeleton.
open class ModelCreatureNode: SCNNode {
    /// Clip currently looping (nil when none).
    public private(set) var currentClip: String?
    let model: SCNNode
    private let clips: [String: [String: SCNAnimationPlayer]]
    /// Height of the normalized model, for placing riders etc.
    let modelHeight: CGFloat
    let modelLength: CGFloat

    init?(_ creature: ModelLibrary.Creature) {
        guard let spec = ModelLibrary.spec(for: creature) else { return nil }
        model = spec.scene.rootNode.clone()
        clips = spec.clips
        let container = SCNNode()
        container.addChildNode(model)

        // Normalize: face +z, scale to the target height, stand on y = 0, centered.
        model.eulerAngles.y = spec.yaw
        let (minB, maxB) = container.boundingBox
        let rawHeight = max(maxB.y - minB.y, 0.0001)
        let s = spec.height / rawHeight
        container.scale = SCNVector3(s, s, s)
        container.position = SCNVector3(-(minB.x + maxB.x) / 2 * s, -minB.y * s, -(minB.z + maxB.z) / 2 * s)
        modelHeight = spec.height
        modelLength = (maxB.z - minB.z) * s
        super.init()
        addChildNode(container)
        castsShadow = true
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    func has(_ clip: String) -> Bool { clips[clip] != nil }

    /// Loops the first available clip among `names` (falling back to the model's own animation),
    /// cross-fading from whatever was playing. `speed` scales playback.
    func play(_ names: [String], speed: CGFloat = 1, loop: Bool = true) {
        guard let name = (names + ["default"]).first(where: { clips[$0] != nil }) else { return }
        if name == currentClip {
            setSpeed(speed)
            return
        }
        stopAll()
        currentClip = name
        for (nodeName, source) in clips[name] ?? [:] {
            let target = model.childNode(withName: nodeName, recursively: true) ?? model
            // Use the loaded animation itself: SCNAnimation.copy() loses its key path and keyframes.
            let animation = source.animation
            animation.repeatCount = loop ? .greatestFiniteMagnitude : 1
            animation.blendInDuration = 0.25
            animation.blendOutDuration = 0.25
            animation.isRemovedOnCompletion = !loop
            let player = SCNAnimationPlayer(animation: animation)
            player.speed = speed
            target.addAnimationPlayer(player, forKey: "clip")
            player.play()
        }
    }

    private func setSpeed(_ speed: CGFloat) {
        model.enumerateHierarchy { node, _ in node.animationPlayer(forKey: "clip")?.speed = speed }
    }

    func stopAll() {
        model.enumerateHierarchy { node, _ in node.animationPlayer(forKey: "clip")?.stop(withBlendOutDuration: 0.25) }
        currentClip = nil
    }

    /// Runs `body` after `seconds` on the main queue, unless another behavior started meanwhile.
    private var behavior = 0
    func after(_ seconds: TimeInterval, _ body: @escaping () -> Void) {
        behavior += 1
        let token = behavior
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, token == self.behavior else { return }
            body()
        }
    }
    func newBehavior() { behavior += 1 }
}

/// A rabbit from an imported model. Clips used: idle, hop (or run/jump/walk), eat, jump, sit.
public final class ModelRabbitNode: ModelCreatureNode, RabbitActor {
    public init?() { super.init(.rabbit); name = "rabbit" }

    public func startIdle() {
        newBehavior()
        play(["idle", "sit"])
    }

    public func perform(_ dance: RabbitNode.Dance, duration: TimeInterval, completion: (() -> Void)?) {
        // Real-animal celebrations: a jump if the model has one, otherwise a little leap on the spot.
        if has("jump") {
            play(["jump"], loop: true)
        } else {
            play(["hop", "run", "walk", "idle"])
            let leap = SCNAction.sequence([.moveBy(x: 0, y: 0.25, z: 0, duration: 0.22), .moveBy(x: 0, y: -0.25, z: 0, duration: 0.22)])
            leap.timingMode = .easeInEaseOut
            runAction(.repeat(leap, count: max(1, Int(duration / 0.6))), forKey: "leap")
        }
        after(duration) { [weak self] in
            self?.startIdle()
            completion?()
        }
    }

    public func performRunGait(duration: TimeInterval, hops: Int) {
        newBehavior()
        play(["hop", "run", "jump", "walk"], speed: 1)
    }

    public func performEat(duration: TimeInterval) {
        play(["eat", "idle"])
        after(duration) { [weak self] in self?.startIdle() }
    }

    public func performRide(duration: TimeInterval) {
        newBehavior()
        play(["sit", "idle"])
    }
}

/// A wolf from an imported model. Clips used: idle, walk (or run), attack.
public final class ModelWolfNode: ModelCreatureNode, WolfActor {
    public let saddle = SCNNode()

    public init?() {
        super.init(.wolf)
        name = "wolf"
        // Rider sits on the back, a little behind the middle.
        saddle.position = SCNVector3(0, modelHeight * 0.78, -modelLength * 0.08)
        addChildNode(saddle)
    }

    public func startIdle() {
        newBehavior()
        play(["idle"])
    }

    public func performWalkGait(duration: TimeInterval, groundSpeed: CGFloat) {
        newBehavior()
        play(["walk", "run"])
    }

    public func nudge(onContact: @escaping () -> Void, completion: (() -> Void)?) {
        if has("attack") {
            play(["attack"], loop: false)
        } else {
            // No attack clip: a short lunge of the whole model.
            let lunge = SCNAction.sequence([.moveBy(x: 0, y: 0, z: 0.25, duration: 0.18), .moveBy(x: 0, y: 0, z: -0.25, duration: 0.3)])
            model.runAction(lunge)
        }
        after(0.4) { onContact() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            self?.startIdle()
            completion?()
        }
    }
}
