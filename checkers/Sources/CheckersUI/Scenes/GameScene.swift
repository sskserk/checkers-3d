import SceneKit
import CheckersEngine

/// The playing screen: human (red, bottom) vs. computer (white, top).
public final class GameScene: BaseScene {
    public var onMenu: (() -> Void)?

    public let difficulty: Difficulty
    public let humanColor: PieceColor = .red
    private var computerColor: PieceColor { humanColor.opponent }
    private let ai: AIPlayer

    private enum Phase { case idle, humanToMove, animating, computerThinking, gameOver }

    // Model
    private var state = GameState()
    private var undoStack: [GameState] = []
    private var phase = Phase.idle
    /// Bumped whenever the game is reset/undone so stale AI results are discarded.
    private var turnToken = 0

    // Human move in progress
    private var selected: Square?
    private var pendingMoves: [Move] = []
    private var stepIndex = 0

    // Views
    private let board: BoardNode
    private var pieceNodes: [Square: PieceNode] = [:]
    private var rabbits: RabbitTroupeNode!
    private var wolves: WolfPackNode!
    private var garden: CarrotGardenNode!
    private var parade: ParadeNode!
    private let statusLabel: TextNode
    private let youBadge: PlayerBadgeNode
    private let cpuBadge: PlayerBadgeNode
    private var undoButton: ButtonNode!
    private var dialog: DialogNode?

    public init(difficulty: Difficulty, theme: Theme = .current) {
        self.difficulty = difficulty
        self.ai = AIPlayer(difficulty: difficulty)
        self.board = BoardNode(theme: theme)
        self.statusLabel = TextNode("", height: 0.85, color: theme.text)
        self.youBadge = PlayerBadgeNode(name: "You", color: .red, alignment: .leading, theme: theme)
        self.cpuBadge = PlayerBadgeNode(name: "CPU · \(difficulty.title)", color: .white, alignment: .trailing, theme: theme)
        super.init(theme: theme)

        rootNode.addChildNode(board)
        // Frame the board's actual shape: depth matters fully, width a bit less (the view is landscape).
        let k = max(CGFloat(Board.rows) / 8, CGFloat(Board.columns) / 8 * 0.78)
        cameraNode.position = SCNVector3(0, 11.5 * k, 8.0 * k)
        cameraNode.look(at: SCNVector3(0, 0, 0.55 * k))
        enableOrbit(target: SCNVector3(0, 0, 0.55 * k))
        rabbits = RabbitTroupeNode(board: board)
        rabbits.runInterval = nil   // rabbits only run when a wolf nudges them
        wolves = WolfPackNode(board: board, rabbits: rabbits)
        garden = CarrotGardenNode(board: board, rabbits: rabbits)
        parade = ParadeNode(board: board)
        buildHUD()
        rebuildPieces()
    }

    private func buildHUD() {
        hud.add(statusLabel, anchor: .top, offset: SCNVector3(0, -1.3, 0))
        hud.add(youBadge, anchor: .topLeft, offset: SCNVector3(0.8, -1.6, 0))
        hud.add(cpuBadge, anchor: .topRight, offset: SCNVector3(-0.8, -1.6, 0))

        let size = CGSize(width: 3.6, height: 1.15)
        let menu = ButtonNode(title: "Menu", size: size, theme: theme) { [weak self] in self?.exitToMenu() }
        hud.add(menu, anchor: .bottomLeft, offset: SCNVector3(2.6, 1.3, 0))

        let view = ButtonNode(title: "View", size: size, theme: theme) { [weak self] in self?.orbit?.reset() }
        hud.add(view, anchor: .bottomLeft, offset: SCNVector3(6.6, 1.3, 0))

        let hint = TextNode("Drag to rotate · scroll to zoom", height: 0.5, color: theme.mutedText, weight: .regular)
        hud.add(hint, anchor: .bottom, offset: SCNVector3(0, 1.3, 0))
        hint.runAction(.sequence([.wait(duration: 6), .fadeOut(duration: 1), .removeFromParentNode()]))

        let restart = ButtonNode(title: "Restart", size: size, theme: theme) { [weak self] in self?.restart() }
        hud.add(restart, anchor: .bottomRight, offset: SCNVector3(-2.6, 1.3, 0))

        undoButton = ButtonNode(title: "Undo", size: size, theme: theme) { [weak self] in self?.undo() }
        hud.add(undoButton, anchor: .bottomRight, offset: SCNVector3(-6.6, 1.3, 0))
    }

    public override func layout(viewSize: CGSize) {
        // Keep the whole board visible in narrow windows by widening the vertical FOV.
        let aspect = viewSize.width / max(viewSize.height, 1)
        cameraNode.camera?.fieldOfView = aspect < 1.25 ? 45 * min(1.25 / aspect, 1.6) : 45
        super.layout(viewSize: viewSize)
    }

    public override func sceneDidAppear() {
        rabbits.appear()
        wolves.appear()
        garden.start()
        parade.start()
        beginTurn()
    }

    public override func sceneWillDisappear() {
        turnToken += 1
    }

    // MARK: - Turn flow

    private func beginTurn() {
        selected = nil
        pendingMoves = []
        stepIndex = 0
        updateBadges()

        if let outcome = state.outcome {
            phase = .gameOver
            status(outcomeTitle(outcome))
            refreshHighlights()
            updateButtons()
            showGameOver(outcome)
            return
        }

        if state.turn == humanColor {
            phase = .humanToMove
            status(state.legalMoves.first?.isCapture == true ? "Your move · capture is mandatory" : "Your move")
        } else {
            phase = .computerThinking
            status("Computer is thinking…")
            requestComputerMove()
        }
        refreshHighlights()
        updateButtons()
    }

    private func requestComputerMove() {
        turnToken += 1
        let token = turnToken
        let snapshot = state
        let ai = self.ai
        let started = Date()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let move = ai.chooseMove(in: snapshot)
            // A short minimum "think" time so the computer's reply is easy to follow.
            let delay = max(0, 0.55 - Date().timeIntervalSince(started))
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard let self, token == self.turnToken, self.phase == .computerThinking, let move else { return }
                self.playComputerMove(move)
            }
        }
    }

    private func playComputerMove(_ move: Move) {
        guard let node = pieceNodes[move.from] else { return }
        phase = .animating
        updateButtons()
        animate(node, along: move, hops: 0..<(move.path.count - 1)) { [weak self] in
            self?.commit(move)
        }
    }

    /// Applies a fully animated move to the model and hands the turn over.
    private func commit(_ move: Move) {
        if state.turn == humanColor { undoStack.append(state) }
        guard state.apply(move), let node = pieceNodes.removeValue(forKey: move.from) else {
            assertionFailure("Animated an illegal move: \(move)")
            rebuildPieces()
            beginTurn()
            return
        }
        move.captured.forEach { pieceNodes.removeValue(forKey: $0) }
        node.square = move.to
        node.setSelected(false)
        pieceNodes[move.to] = node
        if state.board[move.to]?.isKing == true && !node.isKing {
            node.crown(animated: true)
            board.play(Effects.crownSparkle(color: theme.kingTrim), at: board.position(for: move.to))
        }
        startDanceParty()
        beginTurn()
    }

    // MARK: - Human input

    public override func handleWorldTap(_ hits: [SCNHitTestResult]) {
        guard phase == .humanToMove, let square = board.square(from: hits) else { return }

        if stepIndex == 0, let piece = state.board[square], piece.color == humanColor {
            square == selected ? deselect() : select(square)
        } else if selected != nil, nextTargets.contains(square) {
            advance(to: square)
        } else if stepIndex > 0 {
            status("Keep jumping — the capture must be completed")
            statusLabel.shake()
        } else {
            deselect()
        }
    }

    private var nextTargets: Set<Square> {
        Set(pendingMoves.map { $0.path[stepIndex + 1] })
    }

    private func select(_ square: Square) {
        let moves = state.legalMoves.filter { $0.from == square }
        guard !moves.isEmpty else {
            deselect()
            let mustCapture = state.legalMoves.first?.isCapture == true
            status(mustCapture ? "You must capture — pick a highlighted piece" : "That piece can't move")
            statusLabel.shake()
            pieceNodes[square]?.shake(amplitude: 0.08)
            return
        }
        if let previous = selected { pieceNodes[previous]?.setSelected(false) }
        selected = square
        pendingMoves = moves
        pieceNodes[square]?.setSelected(true)
        refreshHighlights()
    }

    private func deselect() {
        if let previous = selected { pieceNodes[previous]?.setSelected(false) }
        selected = nil
        pendingMoves = []
        refreshHighlights()
    }

    /// Plays one hop of the selected move; completes the move when no further hops remain.
    private func advance(to target: Square) {
        guard let origin = selected, let node = pieceNodes[origin] else { return }
        pendingMoves = pendingMoves.filter { $0.path[stepIndex + 1] == target }
        guard let reference = pendingMoves.first else { return }

        phase = .animating
        refreshHighlights()
        updateButtons()
        animate(node, along: reference, hops: stepIndex..<(stepIndex + 1)) { [weak self] in
            guard let self else { return }
            self.stepIndex += 1
            if let finished = self.pendingMoves.first(where: { $0.path.count == self.stepIndex + 1 }) {
                self.commit(finished)
            } else {
                self.phase = .humanToMove
                self.status("Keep jumping!")
                self.refreshHighlights()
                self.updateButtons()
            }
        }
    }

    // MARK: - Animation

    /// Animates `node` over the given hop indices of `move`, removing captured pieces as it lands.
    private func animate(_ node: PieceNode, along move: Move, hops: Range<Int>, completion: @escaping () -> Void) {
        let points = hops.map { board.position(for: move.path[$0 + 1]) }
        node.move(through: points,
                  hopDuration: move.isCapture ? 0.38 : 0.3,
                  arcHeight: move.isCapture ? 0.9 : 0.35,
                  onHop: { [weak self] i in
                      let hop = hops.lowerBound + i
                      guard move.isCapture, let self, let victim = self.pieceNodes[move.captured[hop]] else { return }
                      self.board.play(Effects.captureBurst(color: self.theme.color(for: victim.color)),
                                      at: self.board.position(for: move.captured[hop]))
                      victim.vanish()
                  },
                  completion: completion)
    }

    /// The resident rabbits dance after every move (a new move restarts their dance).
    private func startDanceParty() {
        rabbits.dance()
    }

    private func rebuildPieces() {
        pieceNodes.values.forEach { $0.removeFromParentNode() }
        pieceNodes = [:]
        for (square, piece) in state.board.occupiedSquares {
            let node = PieceNode(color: piece.color, square: square, isKing: piece.isKing, theme: theme)
            node.position = board.position(for: square)
            board.addChildNode(node)
            pieceNodes[square] = node
        }
    }

    // MARK: - HUD state

    private func refreshHighlights() {
        var map: [Square: SquareHighlight] = [:]
        func mark(_ square: Square, _ kind: SquareHighlight) {
            map[square] = max(map[square] ?? kind, kind)
        }
        if let last = state.lastMove {
            mark(last.from, .lastMove)
            mark(last.to, .lastMove)
        }
        if phase == .humanToMove {
            if let selected {
                mark(pendingMoves.first?.path[stepIndex] ?? selected, .selected)
                nextTargets.forEach { mark($0, .target) }
            } else {
                state.legalMoves.forEach { mark($0.from, .movable) }
            }
        }
        board.setHighlights(map)
    }

    private func updateBadges() {
        youBadge.count = state.board.count(of: humanColor)
        cpuBadge.count = state.board.count(of: computerColor)
        let playing = state.outcome == nil
        youBadge.isActive = playing && state.turn == humanColor
        cpuBadge.isActive = playing && state.turn == computerColor
    }

    private func updateButtons() {
        let canUndo: Bool = switch phase {
        case .humanToMove: stepIndex == 0
        case .computerThinking, .gameOver: true
        case .animating, .idle: false
        }
        undoButton.isEnabled = canUndo && !undoStack.isEmpty
    }

    private func status(_ text: String) {
        statusLabel.text = text
    }

    // MARK: - Commands

    private func undo() {
        guard undoButton.isEnabled, let previous = undoStack.popLast() else { return }
        turnToken += 1
        dismissDialog()
        state = previous
        rebuildPieces()
        beginTurn()
    }

    private func restart() {
        guard phase != .animating else { return }
        turnToken += 1
        dismissDialog()
        state = GameState()
        undoStack = []
        rebuildPieces()
        beginTurn()
    }

    private func exitToMenu() {
        turnToken += 1
        onMenu?()
    }

    // MARK: - Game over

    private func outcomeTitle(_ outcome: Outcome) -> String {
        switch outcome {
        case .win(let color): color == humanColor ? "You win!" : "Computer wins"
        case .draw: "Draw"
        }
    }

    private func showGameOver(_ outcome: Outcome) {
        dismissDialog()
        let message: String = switch outcome {
        case .win(let color) where color == humanColor: "Well played — the computer has no moves left."
        case .win: "You have no moves left. Undo or try again!"
        case .draw: "40 moves each without progress."
        }
        let again = ButtonNode(title: "Play again", size: CGSize(width: 4.6, height: 1.3), style: .primary, theme: theme) { [weak self] in
            self?.restart()
        }
        let menu = ButtonNode(title: "Menu", size: CGSize(width: 4.6, height: 1.3), theme: theme) { [weak self] in
            self?.exitToMenu()
        }
        var buttons = [again, menu]
        if case .win(let color) = outcome, color != humanColor, !undoStack.isEmpty {
            buttons.insert(ButtonNode(title: "Undo", size: CGSize(width: 4.6, height: 1.3), theme: theme) { [weak self] in
                self?.undo()
            }, at: 0)
        }
        let dialog = DialogNode(title: outcomeTitle(outcome), message: message, buttons: buttons,
                                size: CGSize(width: buttons.count > 2 ? 17 : 14, height: 8), theme: theme)
        hud.add(dialog, anchor: .center, offset: SCNVector3(0, 0, 1))
        if outcome == .win(humanColor) {
            board.play(Effects.confetti(width: BoardNode.halfWidth * 2 + 1, depth: BoardNode.halfDepth * 2 + 1), at: SCNVector3(0, 6 * BoardNode.scaleFactor, 0))
        }
        dialog.popIn()
        modalNode = dialog
        self.dialog = dialog
    }

    private func dismissDialog() {
        guard let dialog else { return }
        modalNode = nil
        hud.remove(dialog)
        self.dialog = nil
    }
}
