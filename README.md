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
Four rabbits sit at random, well-spaced spots around the board's frame. They idle between moves and dance after every move. Two wolves also live on the frame. Every 8–15 seconds a wolf trots along the frame to the nearest rabbit and nudges it with its head. The startled rabbit jumps, then runs across the board to a free spot on the opposite edge.
Every 12–20 seconds a carrot grows at a free spot on the frame. The nearest free rabbit hops over and eats it in three bites.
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
- `RabbitNode` / `RabbitTroupeNode`: a cartoon rabbit with an idle loop and four dances (`binky`, `spin`, `sway`, `wiggle`). The troupe places rabbits at random spots along the frame, always facing the viewer (or at spots you pass in), `dance()` makes them all dance, and `runAcross()` (also run on a timer set by `runInterval`) sends one or two rabbits hopping across the board to the opposite edge. Set `RabbitTroupeNode.makeDancer` to use your own model.
- `WolfNode` / `WolfPackNode`: a cartoon wolf with idle, trot and head-nudge animations. The pack places wolves on the frame and, every `huntInterval` seconds, sends one along the frame to nudge a rabbit into fleeing.
- `CarrotNode` / `CarrotGardenNode`: a carrot that sprouts with a puff of dirt and can be eaten in bites. The garden plants one every `growInterval` seconds and sends the nearest free rabbit to eat it.
- `FrameTrack` (internal): geometry of the frame strip that creatures share. It provides random well-spaced spots, opposite-edge spots, and walking paths around the perimeter.
- `PlayerBadgeNode`: piece icon, name, piece count and a turn indicator.

**Scenes**
- `MenuScene`: orbiting board backdrop, difficulty picker, Play and Quit.
- `GameScene`: the turn flow, human input with step-by-step jumps, the AI running on a background queue, Undo, Restart, and the game-over dialog.
