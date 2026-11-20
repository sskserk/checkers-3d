import SceneKit
import CheckersEngine

/// Geometry of the strip of board frame around the playing area, in board space.
/// Creatures (rabbits, wolves) stand on it, pick random spots on it and walk along it.
enum FrameTrack {
    enum Edge: CaseIterable { case near, right, far, left }

    /// Middle of the frame strip.
    static var x: CGFloat { BoardNode.halfWidth + 0.27 }
    static var z: CGFloat { BoardNode.halfDepth + 0.27 }
    /// Creatures stand on the frame top.
    static let groundY: CGFloat = -0.02

    static func edge(of p: SCNVector3) -> Edge {
        if abs(abs(p.x) - x) < abs(abs(p.z) - z) { return p.x < 0 ? .left : .right }
        return p.z > 0 ? .near : .far
    }

    static func opposite(_ edge: Edge) -> Edge {
        switch edge {
        case .near: .far
        case .far: .near
        case .left: .right
        case .right: .left
        }
    }

    static func randomSpot(on edge: Edge) -> SCNVector3 {
        // Keep away from the very ends so creatures don't hang off the corners.
        let along = { (half: CGFloat) in CGFloat.random(in: -(half - 0.3)...(half - 0.3)) }
        switch edge {
        case .near: return SCNVector3(along(x), groundY, z)
        case .far: return SCNVector3(along(x), groundY, -z)
        case .left: return SCNVector3(-x, groundY, along(z))
        case .right: return SCNVector3(x, groundY, along(z))
        }
    }

    /// A random spot at least `spacing` away from `others` (best effort). With `oppositeTo`, the spot is on
    /// the edge across the board from that point, so getting there means crossing the board.
    static func randomSpot(avoiding others: [SCNVector3], oppositeTo origin: SCNVector3? = nil,
                           spacing: CGFloat = 2.5 * BoardNode.scaleFactor) -> SCNVector3 {
        let edges: [Edge]
        if let origin {
            edges = [opposite(edge(of: origin))]
        } else {
            // Weight edges by length so spots spread evenly around the frame.
            edges = Array(repeating: .near, count: Board.columns) + Array(repeating: .far, count: Board.columns)
                + Array(repeating: .left, count: Board.rows) + Array(repeating: .right, count: Board.rows)
        }
        var best = randomSpot(on: edges.randomElement()!)
        var bestGap: CGFloat = -1
        for _ in 0..<40 {
            let candidate = randomSpot(on: edges.randomElement()!)
            let gap = others.map { hypot($0.x - candidate.x, $0.z - candidate.z) }.min() ?? .infinity
            if gap >= spacing { return candidate }
            if gap > bestGap { best = candidate; bestGap = gap }
        }
        return best
    }

    // MARK: Walking around the perimeter

    /// Total length of the loop.
    static var perimeter: CGFloat { 4 * x + 4 * z }

    /// Distance along the loop, starting at the near-left corner and going counter-clockwise seen from above
    /// (near edge left→right, right edge near→far, far edge right→left, left edge far→near).
    static func arcLength(of p: SCNVector3) -> CGFloat {
        switch edge(of: p) {
        case .near: return (p.x + x)
        case .right: return 2 * x + (z - p.z)
        case .far: return 2 * x + 2 * z + (x - p.x)
        case .left: return 4 * x + 2 * z + (p.z + z)
        }
    }

    static func point(atArcLength s: CGFloat) -> SCNVector3 {
        var s = s.truncatingRemainder(dividingBy: perimeter)
        if s < 0 { s += perimeter }
        if s <= 2 * x { return SCNVector3(-x + s, groundY, z) }
        s -= 2 * x
        if s <= 2 * z { return SCNVector3(x, groundY, z - s) }
        s -= 2 * z
        if s <= 2 * x { return SCNVector3(x - s, groundY, -z) }
        s -= 2 * x
        return SCNVector3(-x, groundY, -z + s)
    }

    /// Signed shortest distance along the loop from `a` to `b`.
    static func shortestDelta(from a: CGFloat, to b: CGFloat) -> CGFloat {
        var d = (b - a).truncatingRemainder(dividingBy: perimeter)
        if d > perimeter / 2 { d -= perimeter }
        if d < -perimeter / 2 { d += perimeter }
        return d
    }

    /// Waypoints walking along the frame from arc length `from` by `delta` (sign = direction), including corners.
    static func path(from: CGFloat, delta: CGFloat) -> [SCNVector3] {
        let corners: [CGFloat] = [0, 2 * x, 2 * x + 2 * z, 4 * x + 2 * z].map { $0 }
        var points: [SCNVector3] = []
        let end = from + delta
        // Corners crossed on the way, in walking order.
        var crossings: [CGFloat] = []
        for k in -1...2 {
            for c in corners {
                let s = c + CGFloat(k) * perimeter
                if delta > 0 ? (s > from && s < end) : (s < from && s > end) { crossings.append(s) }
            }
        }
        crossings.sort { delta > 0 ? $0 < $1 : $0 > $1 }
        points = crossings.map { point(atArcLength: $0) }
        points.append(point(atArcLength: end))
        return points
    }
}
