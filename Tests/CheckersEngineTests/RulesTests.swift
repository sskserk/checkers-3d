import Testing
@testable import CheckersEngine

@Suite struct RulesTests {
    @Test func openingPosition() {
        let state = GameState()
        let perSide = Board.startingRows * Board.columns / 2
        #expect(perSide == 24)
        #expect(state.board.count(of: .red) == perSide)
        #expect(state.board.count(of: .white) == perSide)
        #expect(state.turn == .red)
        // Front-row men: every one has two forward moves except the one on the left edge.
        #expect(state.legalMoves.count == Board.columns - 1)
        #expect(state.outcome == nil)
    }

    @Test func capturesAreMandatory() {
        let board = Board(pieces: [
            Square(2, 2): Piece(.red),
            Square(0, 6): Piece(.red),
            Square(3, 3): Piece(.white),
        ])
        let moves = board.legalMoves(for: .red)
        #expect(moves == [Move(path: [Square(2, 2), Square(4, 4)], captured: [Square(3, 3)])])
    }

    @Test func multiJumpMustBeCompleted() {
        let board = Board(pieces: [
            Square(0, 0): Piece(.red),
            Square(1, 1): Piece(.white),
            Square(3, 3): Piece(.white),
        ])
        let moves = board.legalMoves(for: .red)
        #expect(moves.count == 1)
        #expect(moves[0].path == [Square(0, 0), Square(2, 2), Square(4, 4)])
        #expect(moves[0].captured == [Square(1, 1), Square(3, 3)])
    }

    @Test func crowningEndsTheJump() {
        // After jumping onto the last row the new king could jump back, but crowning ends the turn.
        let top = Board.rows - 1
        let board = Board(pieces: [
            Square(top - 2, 1): Piece(.red),
            Square(top - 1, 2): Piece(.white),
            Square(top - 1, 4): Piece(.white),
        ])
        let moves = board.legalMoves(for: .red)
        #expect(moves.count == 1)
        #expect(moves[0].to == Square(top, 3))
        #expect(board.applying(moves[0])[Square(top, 3)]?.isKing == true)
    }

    @Test func kingsMoveBackwards() {
        let board = Board(pieces: [Square(4, 4): Piece(.red, king: true)])
        let targets = Set(board.legalMoves(for: .red).map(\.to))
        #expect(targets == [Square(5, 3), Square(5, 5), Square(3, 3), Square(3, 5)])
    }

    @Test func menDoNotMoveBackwards() {
        let board = Board(pieces: [Square(4, 4): Piece(.red)])
        let targets = Set(board.legalMoves(for: .red).map(\.to))
        #expect(targets == [Square(5, 3), Square(5, 5)])
    }

    @Test func sideWithoutMovesLoses() {
        let board = Board(pieces: [
            Square(0, 0): Piece(.red),
            Square(1, 1): Piece(.white),
            Square(2, 2): Piece(.white),
        ])
        // Red's only man is blocked and cannot jump (landing occupied).
        let state = GameState(board: board, turn: .red)
        #expect(state.outcome == .win(.white))
    }

    @Test func illegalMoveIsRejected() {
        var state = GameState()
        let bogus = Move(path: [Square(2, 0), Square(4, 2)])
        let applied = state.apply(bogus)
        #expect(applied == false)
        #expect(state.turn == .red)
    }

    @Test func aiTakesTheWinningCapture() {
        let board = Board(pieces: [
            Square(4, 4): Piece(.white),
            Square(3, 3): Piece(.red),
            Square(0, 0): Piece(.red, king: true),
            Square(Board.rows - 1, 1): Piece(.white),
        ])
        let state = GameState(board: board, turn: .white)
        let move = AIPlayer(difficulty: .hard).chooseMove(in: state)
        #expect(move?.isCapture == true)
    }

    @Test func aiOnlyPlaysLegalMoves() {
        var state = GameState()
        let ai = AIPlayer(difficulty: .easy)
        for _ in 0..<30 where state.outcome == nil {
            guard let move = ai.chooseMove(in: state) else { break }
            let applied = state.apply(move)
            #expect(applied)
        }
    }
}
