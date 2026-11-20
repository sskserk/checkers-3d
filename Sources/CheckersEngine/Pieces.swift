/// A square on the 8×8 board. Row 0 is the bottom (red's home row), column 0 is the left edge.
public struct Square: Hashable, Sendable, CustomStringConvertible {
    public let row: Int
    public let col: Int

    public init(_ row: Int, _ col: Int) {
        self.row = row
        self.col = col
    }

    public var isOnBoard: Bool {
        (0..<Board.rows).contains(row) && (0..<Board.columns).contains(col)
    }

    /// Only dark squares are playable. With this convention a1 (0,0) is dark.
    public var isDark: Bool { (row + col) % 2 == 0 }

    public func offset(_ dRow: Int, _ dCol: Int) -> Square {
        Square(row + dRow, col + dCol)
    }

    /// All 32 playable squares.
    public static let allDark: [Square] = (0..<Board.rows).flatMap { r in
        (0..<Board.columns).compactMap { c in
            let s = Square(r, c)
            return s.isDark ? s : nil
        }
    }

    public var description: String {
        guard isOnBoard else { return "(\(row),\(col))" }
        let files = Array("abcdefghijklmnopqrstuvwxyz")
        return "\(files[col])\(row + 1)"
    }
}

public enum PieceColor: String, Sendable, CaseIterable {
    case red    // starts at the bottom, moves up, moves first
    case white  // starts at the top, moves down

    public var opponent: PieceColor { self == .red ? .white : .red }

    /// Row direction a man of this color moves in.
    public var forward: Int { self == .red ? 1 : -1 }

    /// Row on which a man of this color is crowned.
    public var promotionRow: Int { self == .red ? Board.rows - 1 : 0 }
}

public struct Piece: Hashable, Sendable {
    public var color: PieceColor
    public var isKing: Bool

    public init(_ color: PieceColor, king: Bool = false) {
        self.color = color
        self.isKing = king
    }

    /// Diagonal step directions as (dRow, dCol).
    var directions: [(Int, Int)] {
        if isKing { return [(1, -1), (1, 1), (-1, -1), (-1, 1)] }
        return [(color.forward, -1), (color.forward, 1)]
    }
}

/// A complete turn: a simple step or a (possibly multi-hop) capture sequence.
public struct Move: Hashable, Sendable, CustomStringConvertible {
    /// Every square the piece visits, starting with its origin.
    public let path: [Square]
    /// Squares of captured pieces, in hop order (empty for a simple move).
    public let captured: [Square]

    public init(path: [Square], captured: [Square] = []) {
        precondition(path.count >= 2, "A move needs at least an origin and a destination")
        self.path = path
        self.captured = captured
    }

    public var from: Square { path[0] }
    public var to: Square { path[path.count - 1] }
    public var isCapture: Bool { !captured.isEmpty }

    public var description: String {
        path.map(\.description).joined(separator: isCapture ? "x" : "-")
    }
}
