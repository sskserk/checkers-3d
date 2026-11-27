# Checkers (Swift + SceneKit)

You (red, bottom) vs. the computer (white, top) on a **16×10 board (16 columns × 10 rows) with 24 pieces per side**.
The size is set in one place, `Board.columns`, `Board.rows` and `Board.startingRows` in `Sources/CheckersEngine/Board.swift`, and the UI, cameras and effects scale from it.
The rules are American checkers:
diagonal moves, mandatory captures, multi-jumps, and kings. A man crowned during a jump ends its turn.
A side with no legal moves loses. After 40 moves each with no capture or man move, the game is a draw.

## Run

```sh
swift run -c release Checkers     # macOS 14+
swift test                        # engine rule tests
```

Or open `Package.swift` in Xcode and run the `Checkers` scheme.

**How to play:** click one of your pieces (pieces that can move are tinted), then click a green target square.
For a multi-jump, click each landing square in turn. Undo takes back your last move and the computer's reply.
Four rabbits sit at random, well-spaced spots around the board's frame, crouched side-on like real rabbits. Between moves they idle (sniffing, ear swivels, grooming, sitting up to look around). After every move they celebrate with natural rabbit behaviors: a binky jump-and-twist, circling hops, a sit-up look-around, or a foot thump and ear shake. Two wolves also live on the frame. They have jointed legs, trot with a real diagonal gait and idle by sniffing the ground, flicking their ears and looking around. Every 8–15 seconds a wolf trots along the frame to the nearest rabbit and nudges it with its head. The startled rabbit jumps, then runs across the board to a free spot on the opposite edge.
Every 12–20 seconds a carrot grows at a free spot on the frame. The nearest free rabbit hops over and eats it in three bites. Then it jumps onto the back of the nearest free wolf and rides it a good way around the frame before hopping off. While a wolf is giving a ride it doesn't hunt, and a riding rabbit can't be nudged.
Every 35–60 seconds (the first time about 20 seconds into a game), a parade of slim space troopers in white suits, closed white helmets with gold visors, and white boots marches in step across the middle of the board in a 2 × 4 block. The troopers are identical and march in perfect step, with the flag-bearer and drummer side by side in the front rank. The other six carry toy rifles at the shoulder. They walk with a natural gait: knees bend as each leg swings forward, planted feet don't slide, and the body rises and shifts its weight with each step.
**Camera:** drag to rotate the board. Scroll or pinch to zoom, and click **View** to reset.

## Layout

| Module | What it contains |
|---|---|
| `CheckersEngine` | `Board`, `Move`, `GameState` (rules), `AIPlayer` (iterative-deepening alpha-beta, Easy/Medium/Hard). No UI code. |
| `CheckersUI` | The reusable SceneKit UI kit (below) and the two game scenes. |
| `CheckersApp` | Window, mouse input (`GameView`), and `GameCoordinator`, which moves between the menu and the game. |

### UI kit (`Sources/CheckersUI`)

**Core**
- `Theme`: all colors and the font weight. Set `Theme.current` to restyle everything. `Materials` makes the glossy, matte and flat materials.
- `SceneDirector`: owns the `SCNView`, presents scenes with fade transitions, and sends clicks and hover to the current scene.
- `BaseScene`: camera rig, lights, a `HUDLayer`, button hit-testing and hover, an optional modal node, and lifecycle hooks.
- `OrbitCameraController`: rotates the camera around a target and zooms within limits, with an animated reset. Turn it on with `BaseScene.enableOrbit(target:)`.
- `Animations`: `shake`, `popIn`, `popOut`, `startPulsing`, and `firstAncestor(of:)` for hit-test lookup.

**Components**
- `HUDLayer`: screen-space layer attached to the camera. It uses a 20-unit-tall coordinate system and 9 anchors, and re-lays out when the window resizes.
- `BoardNode` / `TileNode`: wooden board with a frame, coordinate labels, and square highlights (`lastMove`, `movable`, `selected`, `target`). It maps squares to positions and hit-test results to squares.
- `PieceNode`: man or king, with select/lift, arc hops along a path, capture vanish, and crowning animations.
- `ButtonNode`: beveled 3D button with `primary`, `secondary` and `toggle` styles, plus hover, press and disabled states.
- `SegmentedControlNode`: a row of toggle buttons where exactly one is selected.
- `TextNode`: centered 3D text sized in scene units.
- `PanelNode` / `DialogNode`: translucent backing panel, and a modal dialog with a title, message and buttons.
- `Effects`: self-removing particle effects (`captureBurst`, `crownSparkle`, `confetti`), added with `node.play(_:at:)`.
- `RabbitNode` / `RabbitTroupeNode`: a four-legged cartoon rabbit driven by a pose system (torso, head, ears, nose, front and hind legs), with a natural idle, a realistic hopping gait, eating and riding poses, and four celebrations (`binky`, `circle`, `periscope`, `thump`). The troupe places rabbits at random spots along the frame, resting side-on (or at spots you pass in), `dance()` makes them all dance, and `runAcross()` (also run on a timer set by `runInterval`) sends one or two rabbits hopping across the board to the opposite edge. Set `RabbitTroupeNode.makeDancer` to use your own model.
- `WolfNode` / `WolfPackNode`: a cartoon wolf with jointed legs (elbows and hocks), a natural idle, a diagonal trot with planted paws, and a head-nudge. The pack places wolves on the frame and, every `huntInterval` seconds, sends one along the frame to nudge a rabbit into fleeing.
- `CarrotNode` / `CarrotGardenNode`: a carrot that sprouts with a puff of dirt and can be eaten in bites. The garden plants one every `growInterval` seconds and sends the nearest free rabbit to eat it.
- `TrooperNode` / `ParadeNode`: an original cartoon space trooper, whose appearance comes from a `Look` (suit, accent color, helmet (bubble, visor dome, white open-face, or sealed with a gold visor), height, antenna, backpack, skin, boots), with flag-bearer and drummer roles. Each parade gives all its troopers one shared look, so they're identical. The parade sends a `files` × `ranks` block (2 × 4 by default) across the board every `interval` seconds, or immediately with `marchNow()`.
- `CreatureModels` (`RabbitActor`, `WolfActor`, `ModelLibrary`, `ModelRabbitNode`, `ModelWolfNode`): lets realistic rigged 3D models replace the built-in creatures. Drop `wolf.usdz` / `rabbit.usdz` and optional clip files into `Models/`; the loader scales, grounds and orients each model and plays the right clip for each behavior. See `Models/README.md`.
- `FrameTrack` (internal): geometry of the frame strip that creatures share. It provides random well-spaced spots, opposite-edge spots, and walking paths around the perimeter.
- `PlayerBadgeNode`: piece icon, name, piece count and a turn indicator.

**Scenes**
- `MenuScene`: orbiting board backdrop, difficulty picker, Play and Quit.
- `GameScene`: the turn flow, human input with step-by-step jumps, the AI running on a background queue, Undo, Restart, and the game-over dialog.
