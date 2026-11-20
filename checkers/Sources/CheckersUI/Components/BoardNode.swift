import SceneKit
import CheckersEngine

/// Highlight styles a board square can show. Higher raw value wins when several apply.
public enum SquareHighlight: Int, Comparable {
    case lastMove, movable, selected, target

    public static func < (a: SquareHighlight, b: SquareHighlight) -> Bool { a.rawValue < b.rawValue }
}

/// A single board square. Hit-testing a tile (or its children) resolves to its `square`.
public final class TileNode: SCNNode {
    public let square: Square
    private let overlay = SCNNode()
    private let overlayMaterial: SCNMaterial
    private let theme: Theme

    public var highlight: SquareHighlight? {
        didSet { if highlight != oldValue { applyHighlight() } }
    }

    init(square: Square, geometry: SCNGeometry, thickness: CGFloat, theme: Theme) {
        self.square = square
        self.theme = theme
        overlayMaterial = Materials.flat(.clear)
        super.init()
        self.geometry = geometry

        let plane = SCNPlane(width: 0.9, height: 0.9)
        plane.cornerRadius = 0.08
        plane.materials = [overlayMaterial]
        overlay.geometry = plane
        overlay.eulerAngles.x = -.pi / 2
        overlay.position.y = thickness / 2 + 0.004
        overlay.isHidden = true
        overlay.renderingOrder = 5
        addChildNode(overlay)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    private func applyHighlight() {
        overlay.stopPulsing()
        guard let highlight else {
            overlay.isHidden = true
            return
        }
        overlay.isHidden = false
        overlayMaterial.diffuse.contents = switch highlight {
        case .lastMove: theme.highlightLastMove
        case .movable: theme.highlightMovable
        case .selected: theme.highlightSelected
        case .target: theme.highlightTarget
        }
        if highlight == .target { overlay.startPulsing(min: 0.5) }
    }
}

/// Wooden 8×8 board with a frame, coordinate labels and per-square highlights.
/// Board space: one unit per square, centered at the origin, playing surface at y = 0,
/// row 0 nearest +z (toward the default camera).
public final class BoardNode: SCNNode {
    public static let squareSize: CGFloat = 1
    /// How much bigger the board is than a classic 8×8 one; cameras and effects scale by this.
    public static var scaleFactor: CGFloat { CGFloat(max(Board.columns, Board.rows)) / 8 }
    /// Half-extents of the playing area (to the outer edge of the squares).
    public static var halfWidth: CGFloat { CGFloat(Board.columns) * squareSize / 2 }
    public static var halfDepth: CGFloat { CGFloat(Board.rows) * squareSize / 2 }
    private static let tileThickness: CGFloat = 0.12

    private var tiles: [Square: TileNode] = [:]
    private let theme: Theme

    public init(theme: Theme = .current, showCoordinates: Bool = true) {
        self.theme = theme
        super.init()
        name = "board"
        buildFrame()
        buildTiles()
        if showCoordinates { buildLabels() }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    /// Center of `square` on the playing surface, in this node's coordinate space.
    public func position(for square: Square) -> SCNVector3 {
        let halfCols = CGFloat(Board.columns) / 2 - 0.5
        let halfRows = CGFloat(Board.rows) / 2 - 0.5
        return SCNVector3((CGFloat(square.col) - halfCols) * Self.squareSize, 0,
                          (halfRows - CGFloat(square.row)) * Self.squareSize)
    }

    /// Resolves hit-test results (nearest first) to a board square, looking through pieces and tiles.
    public func square(from hits: [SCNHitTestResult]) -> Square? {
        for hit in hits {
            if let piece = hit.node.firstAncestor(of: PieceNode.self) { return piece.square }
            if let tile = hit.node.firstAncestor(of: TileNode.self), tile.parent === self { return tile.square }
        }
        return nil
    }

    /// Replaces all highlights with the given map.
    public func setHighlights(_ highlights: [Square: SquareHighlight]) {
        for (square, tile) in tiles {
            tile.highlight = highlights[square]
        }
    }

    // MARK: Building

    private func buildFrame() {
        let border: CGFloat = 0.55
        let frame = SCNBox(width: Self.halfWidth * 2 + border * 2, height: 0.45,
                           length: Self.halfDepth * 2 + border * 2, chamferRadius: 0.12)
        frame.materials = [Materials.glossy(theme.boardFrame, shininess: 25)]
        let frameNode = SCNNode(geometry: frame)
        frameNode.position.y = -0.225 - 0.02
        addChildNode(frameNode)
    }

    private func buildTiles() {
        let light = SCNBox(width: Self.squareSize, height: Self.tileThickness, length: Self.squareSize, chamferRadius: 0)
        light.materials = [Materials.glossy(theme.boardLight, shininess: 15)]
        let dark = SCNBox(width: Self.squareSize, height: Self.tileThickness, length: Self.squareSize, chamferRadius: 0)
        dark.materials = [Materials.glossy(theme.boardDark, shininess: 15)]

        for row in 0..<Board.rows {
            for col in 0..<Board.columns {
                let square = Square(row, col)
                let tile = TileNode(square: square, geometry: square.isDark ? dark : light,
                                    thickness: Self.tileThickness, theme: theme)
                var p = position(for: square)
                p.y = -Self.tileThickness / 2
                tile.position = p
                addChildNode(tile)
                tiles[square] = tile
            }
        }
    }

    private func buildLabels() {
        let files = Array("abcdefghijklmnopqrstuvwxyz")
        for col in 0..<Board.columns {
            let file = TextNode(String(files[col]), height: 0.34, color: theme.boardLabel, depth: 0.01)
            file.eulerAngles.x = -.pi / 2
            var p = position(for: Square(0, col))
            p.z = Self.halfDepth + 0.28
            file.position = p
            addChildNode(file)
        }
        for row in 0..<Board.rows {
            let rank = TextNode("\(row + 1)", height: 0.34, color: theme.boardLabel, depth: 0.01)
            rank.eulerAngles.x = -.pi / 2
            var p = position(for: Square(row, 0))
            p.x = -Self.halfWidth - 0.28
            rank.position = p
            addChildNode(rank)
        }
    }
}
