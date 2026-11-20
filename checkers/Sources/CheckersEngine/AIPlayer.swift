import Foundation

public enum Difficulty: String, CaseIterable, Sendable {
    case easy, medium, hard

    public var title: String { rawValue.capitalized }

    var maxDepth: Int {
        switch self {
        case .easy: 2
        case .medium: 5
        case .hard: 10
        }
    }

    /// Wall-clock budget for iterative deepening.
    var timeBudget: TimeInterval {
        switch self {
        case .easy: 0.2
        case .medium: 0.7
        case .hard: 1.6
        }
    }

    /// Probability of just playing a random legal move.
    var blunderChance: Double {
        switch self {
        case .easy: 0.3
        case .medium: 0.05
        case .hard: 0
        }
    }
}

/// Computer opponent: iterative-deepening negamax with alpha-beta pruning
/// and capture extensions. A value type, safe to run on a background queue.
public struct AIPlayer: Sendable {
    public let difficulty: Difficulty

    public init(difficulty: Difficulty) {
        self.difficulty = difficulty
    }

    public func chooseMove(in state: GameState) -> Move? {
        let moves = state.legalMoves
        guard let first = moves.first else { return nil }
        if moves.count == 1 { return first }
        if Double.random(in: 0..<1) < difficulty.blunderChance { return moves.randomElement() }

        var search = Search(deadline: Date().addingTimeInterval(difficulty.timeBudget))
        var ordered = moves.shuffled()  // shuffle so equal moves vary between games
        var best = ordered[0]

        for depth in 1...difficulty.maxDepth {
            guard let result = try? search.root(state.board, state.turn, moves: ordered, depth: depth) else {
                break  // out of time: keep the best move from the last completed depth
            }
            best = result.move
            ordered.removeAll { $0 == best }
            ordered.insert(best, at: 0)
            if abs(result.score) > Search.win - 1_000 { break }  // forced result found
        }
        return best
    }

    /// Static evaluation from `color`'s point of view (exposed for tests/tuning).
    public static func evaluate(_ board: Board, for color: PieceColor) -> Int {
        Search.evaluate(board, for: color)
    }
}

struct Search {
    static let win = 1_000_000
    static let infinity = 10_000_000
    private static let maxPly = 40

    struct Timeout: Error {}

    let deadline: Date
    private var nodes = 0

    init(deadline: Date) {
        self.deadline = deadline
    }

    mutating func root(_ board: Board, _ color: PieceColor, moves: [Move], depth: Int) throws -> (move: Move, score: Int) {
        var alpha = -Self.infinity
        var bestMove = moves[0]
        for move in moves {
            let score = -(try negamax(board.applying(move), color.opponent, depth: depth - 1, ply: 1,
                                      alpha: -Self.infinity, beta: -alpha))
            if score > alpha {
                alpha = score
                bestMove = move
            }
        }
        return (bestMove, alpha)
    }

    private mutating func negamax(_ board: Board, _ color: PieceColor, depth: Int, ply: Int,
                                  alpha: Int, beta: Int) throws -> Int {
        nodes += 1
        if nodes & 1023 == 0 && Date() >= deadline { throw Timeout() }

        let moves = board.legalMoves(for: color)
        guard let first = moves.first else { return -(Self.win - ply) }  // no moves: loss, prefer later
        // Leaf: evaluate quiet positions; keep searching forced capture chains (capture extension).
        if (depth <= 0 && !first.isCapture) || ply >= Self.maxPly {
            return Self.evaluate(board, for: color)
        }

        var alpha = alpha
        for move in moves {
            let score = -(try negamax(board.applying(move), color.opponent, depth: depth - 1, ply: ply + 1,
                                      alpha: -beta, beta: -alpha))
            if score >= beta { return score }
            if score > alpha { alpha = score }
        }
        return alpha
    }

    static func evaluate(_ board: Board, for color: PieceColor) -> Int {
        var score = 0
        let centerRows = (Board.rows / 4)...(Board.rows - 1 - Board.rows / 4)
        let centerCols = (Board.columns / 4)...(Board.columns - 1 - Board.columns / 4)
        for (square, piece) in board.occupiedSquares {
            var value: Int
            if piece.isKing {
                value = 170
            } else {
                let advancement = piece.color == .red ? square.row : Board.rows - 1 - square.row
                value = 100 + advancement * 3
                if advancement == 0 { value += 6 }  // back-rank guard stops enemy crowning
            }
            if centerRows.contains(square.row) && centerCols.contains(square.col) { value += 5 }
            score += piece.color == color ? value : -value
        }
        return score
    }
}
