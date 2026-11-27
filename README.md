# Checkers

A 3D checkers game for macOS, written in Swift with SceneKit. You play red against the computer on a large
**16×10 board with 24 pieces per side**, while rabbits, wolves and the occasional parade of space troopers
liven up the board's frame.

![In-game view](docs/screenshots/game.png)

## Features

- **American checkers rules:** diagonal moves, mandatory captures, multi-jumps and kings.
- **Computer opponent** with Easy, Medium and Hard levels (iterative-deepening alpha-beta search).
- **3D board** you can rotate and zoom, with animated hops, captures and crowning.
- **Undo** takes back your last move and the computer's reply.
- **Ambient life:** rabbits idle and celebrate, wolves chase them around the frame, carrots grow, and
  space troopers march across the board from time to time.

![Main menu](docs/screenshots/menu.png)

## Requirements

- macOS 14 or later
- Swift 6.0+ (Xcode 16 or later)

## Run

```sh
cd checkers
swift run -c release Checkers   # play the game
swift test                      # run the engine rule tests
```

Or open `checkers/Package.swift` in Xcode and run the `Checkers` scheme.

## How to play

Click one of your pieces (pieces that can move are tinted), then click a green target square. For a
multi-jump, click each landing square in turn. Drag to rotate the camera, scroll or pinch to zoom, and
click **View** to reset it.

## Project layout

| Path | What it contains |
|---|---|
| `checkers/Sources/CheckersEngine` | Board, moves, game rules and the AI. No UI code. |
| `checkers/Sources/CheckersUI` | Reusable SceneKit UI kit plus the menu and game scenes. |
| `checkers/Sources/CheckersApp` | App window, mouse input and scene navigation. |
| `checkers/Tests` | Engine rule tests. |
| `checkers/Models` | Optional drop-in 3D models for the wolves and rabbits. |

See [`checkers/README.md`](checkers/README.md) for the full rules, the UI kit and other details.
