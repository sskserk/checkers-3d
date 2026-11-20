import SceneKit
import CheckersEngine

/// Title screen: slowly orbiting board in the background, difficulty picker, Play and Quit.
public final class MenuScene: BaseScene {
    public var onPlay: ((Difficulty) -> Void)?
    public var onQuit: (() -> Void)?

    public private(set) var difficulty: Difficulty

    public init(difficulty: Difficulty = .medium, theme: Theme = .current) {
        self.difficulty = difficulty
        super.init(theme: theme)
        buildBackdrop()
        buildMenu()
    }

    private func buildBackdrop() {
        let board = BoardNode(theme: theme, showCoordinates: false)
        rootNode.addChildNode(board)
        for (square, piece) in Board.standard().occupiedSquares {
            let node = PieceNode(color: piece.color, square: square, theme: theme)
            node.position = board.position(for: square)
            board.addChildNode(node)
        }
        let k = BoardNode.scaleFactor
        cameraNode.position = SCNVector3(0, 8 * k, 11 * k)
        cameraNode.look(at: SCNVector3(0, -k, 0))
        cameraRig.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 90)))
    }

    private func buildMenu() {
        let panel = PanelNode(size: CGSize(width: 15, height: 15), theme: theme)
        hud.add(panel, anchor: .center, offset: SCNVector3(0, 0, -0.5))

        let title = TextNode("CHECKERS", height: 2.6, color: theme.text, weight: .heavy, depth: 0.3, lit: true)
        title.position = SCNVector3(0, 5.0, 0)
        panel.addChildNode(title)

        let subtitle = TextNode("You vs. Computer", height: 0.7, color: theme.mutedText, weight: .regular)
        subtitle.position = SCNVector3(0, 3.1, 0)
        panel.addChildNode(subtitle)

        let difficultyLabel = TextNode("Difficulty", height: 0.6, color: theme.text)
        difficultyLabel.position = SCNVector3(0, 1.4, 0)
        panel.addChildNode(difficultyLabel)

        let all = Difficulty.allCases
        let picker = SegmentedControlNode(titles: all.map(\.title),
                                          selectedIndex: all.firstIndex(of: difficulty) ?? 1)
        picker.onChange = { [weak self] index in self?.difficulty = all[index] }
        picker.position = SCNVector3(0, 0, 0.2)
        panel.addChildNode(picker)

        let play = ButtonNode(title: "Play", size: CGSize(width: 6, height: 1.5), style: .primary, theme: theme) { [weak self] in
            guard let self else { return }
            self.onPlay?(self.difficulty)
        }
        play.position = SCNVector3(0, -2.6, 0.2)
        panel.addChildNode(play)

        let quit = ButtonNode(title: "Quit", size: CGSize(width: 6, height: 1.2), theme: theme) { [weak self] in
            self?.onQuit?()
        }
        quit.position = SCNVector3(0, -4.7, 0.2)
        panel.addChildNode(quit)
    }

    public override func sceneDidAppear() {
        hud.childNodes.first?.popIn()
    }
}
