public enum Outcome: Hashable, Sendable {
    case win(PieceColor)
    case draw
}

/// Board + side to move + history. The single source of truth for a game in progress.
public struct GameState: Hashable, Sendable {
    /// Plies without a capture or a man moving before the game is declared drawn (40 moves each).
    public static let drawAfterQuietPlies = 80

    public private(set) var board: Board
    public private(set) var turn: PieceColor
    public private(set) var history: [Move] = []
    public private(set) var quietPlies = 0

    public init(board: Board = .standard(), turn: PieceColor = .red) {
        self.board = board
        self.turn = turn
    }

    public var legalMoves: [Move] { board.legalMoves(for: turn) }

    public var lastMove: Move? { history.last }

    /// `nil` while the game is still going. A side with no legal moves loses.
    public var outcome: Outcome? {
        if legalMoves.isEmpty { return .win(turn.opponent) }
        if quietPlies >= Self.drawAfterQuietPlies { return .draw }
        return nil
    }

    /// Applies `move` if it is legal for the side to move. Returns whether it was applied.
    @discardableResult
    public mutating func apply(_ move: Move) -> Bool {
        guard outcome == nil, legalMoves.contains(move), let mover = board[move.from] else { return false }
        board = board.applying(move)
        quietPlies = (move.isCapture || !mover.isKing) ? 0 : quietPlies + 1
        history.append(move)
        turn = turn.opponent
        return true
    }
}
