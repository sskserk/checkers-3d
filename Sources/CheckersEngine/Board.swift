/// Immutable-by-default board model implementing American checkers (English draughts) rules:
/// men move diagonally forward, kings move diagonally both ways (one square),
/// captures are mandatory, multi-jumps must be completed, and a man that reaches
/// the far row during a jump is crowned and its turn ends.
public struct Board: Hashable, Sendable {
    /// Board width (files, left to right). Everything else (pieces, UI, cameras) derives from these.
    public static let columns = 16
    /// Board depth (ranks, from red's side to white's side).
    public static let rows = 10
    /// Rows each side fills at the start (16 columns → 8 dark squares per row × 3 = 24 pieces per side).
    public static let startingRows = 3

    private var cells: [Piece?]

    /// An empty board.
    public init() {
        cells = Array(repeating: nil, count: Self.columns * Self.rows)
    }

    /// A board with the given pieces. Pieces on light squares are rejected.
    public init(pieces: [Square: Piece]) {
        self.init()
        for (square, piece) in pieces {
            precondition(square.isOnBoard && square.isDark, "Pieces belong on dark squares: \(square)")
            self[square] = piece
        }
    }

    /// Opening position: red fills the bottom `startingRows` rows, white the top ones.
    public static func standard() -> Board {
        var board = Board()
        for square in Square.allDark {
            if square.row < startingRows { board[square] = Piece(.red) }
            if square.row >= rows - startingRows { board[square] = Piece(.white) }
        }
        return board
    }

    public subscript(square: Square) -> Piece? {
        get { square.isOnBoard ? cells[square.row * Self.columns + square.col] : nil }
        set {
            precondition(square.isOnBoard)
            cells[square.row * Self.columns + square.col] = newValue
        }
    }

    public var occupiedSquares: [(square: Square, piece: Piece)] {
        Square.allDark.compactMap { sq in self[sq].map { (sq, $0) } }
    }

    public func count(of color: PieceColor) -> Int {
        cells.lazy.filter { $0?.color == color }.count
    }

    public func kingCount(of color: PieceColor) -> Int {
        cells.lazy.filter { $0?.color == color && $0?.isKing == true }.count
    }

    // MARK: - Move generation

    /// All legal moves for `color`. If any capture exists, only captures are returned.
    public func legalMoves(for color: PieceColor) -> [Move] {
        var jumps: [Move] = []
        var steps: [Move] = []
        for square in Square.allDark {
            guard let piece = self[square], piece.color == color else { continue }
            jumps += jumpSequences(from: square, piece: piece)
            if jumps.isEmpty {
                for (dr, dc) in piece.directions {
                    let target = square.offset(dr, dc)
                    if target.isOnBoard && self[target] == nil {
                        steps.append(Move(path: [square, target]))
                    }
                }
            }
        }
        return jumps.isEmpty ? steps : jumps
    }

    /// Every maximal capture sequence starting at `origin`.
    private func jumpSequences(from origin: Square, piece: Piece) -> [Move] {
        var scratch = self
        scratch[origin] = nil  // the moving piece no longer blocks its own origin
        var results: [Move] = []

        func search(_ current: Square, path: [Square], captured: [Square]) {
            var extended = false
            for (dr, dc) in piece.directions {
                let over = current.offset(dr, dc)
                let landing = current.offset(2 * dr, 2 * dc)
                guard landing.isOnBoard,
                      let victim = scratch[over], victim.color != piece.color,
                      !captured.contains(over),
                      scratch[landing] == nil
                else { continue }

                extended = true
                let newPath = path + [landing]
                let newCaptured = captured + [over]
                if !piece.isKing && landing.row == piece.color.promotionRow {
                    // Crowning ends the turn.
                    results.append(Move(path: newPath, captured: newCaptured))
                } else {
                    search(landing, path: newPath, captured: newCaptured)
                }
            }
            if !extended && path.count > 1 {
                results.append(Move(path: path, captured: captured))
            }
        }

        search(origin, path: [origin], captured: [])
        return results
    }

    // MARK: - Applying moves

    /// Returns the board after `move`. Does not validate legality (see `GameState.apply`).
    public func applying(_ move: Move) -> Board {
        var next = self
        guard var piece = next[move.from] else { return next }
        next[move.from] = nil
        for square in move.captured { next[square] = nil }
        if !piece.isKing && move.to.row == piece.color.promotionRow {
            piece.isKing = true
        }
        next[move.to] = piece
        return next
    }
}
