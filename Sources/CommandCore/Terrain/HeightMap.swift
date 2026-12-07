public struct HeightMap: Sendable, Equatable {
    public static let cellTriangles: [[SIMD2<Int>]] = [
        [SIMD2<Int>(x: 0, y: 0), SIMD2<Int>(x: 1, y: 0), SIMD2<Int>(x: 1, y: 1)],
        [SIMD2<Int>(x: 0, y: 0), SIMD2<Int>(x: 1, y: 1), SIMD2<Int>(x: 0, y: 1)]
    ]

    private var grid: Grid2D<Double>
    public let cellSize: Double

    public init(width: Int, depth: Int, cellSize: Double, initialValue: Double) {
        precondition(width >= 2 && depth >= 2, "Width and depth must be at least 2")
        precondition(cellSize > 0, "Cell size must be positive")

        self.grid = Grid2D(width: width, depth: depth, initialValue: initialValue)
        self.cellSize = cellSize
    }

    public init(width: Int, depth: Int, cellSize: Double, elementClosure: (Int, Int) -> Double) {
        precondition(width >= 2 && depth >= 2, "Width and depth must be at least 2")
        precondition(cellSize > 0, "Cell size must be positive")

        self.grid = Grid2D(width: width, depth: depth, elementClosure: elementClosure)
        self.cellSize = cellSize
    }

    public subscript(x: Int, z: Int) -> Double {
        get {
            return grid[x, z]
        }
        set {
            grid[x, z] = newValue
        }
    }

    public var width: Int {
        return grid.width
    }

    public var depth: Int {
        return grid.depth
    }

    public func worldCoordinate(i: Int, j: Int) -> (x: Double, z: Double) {
        precondition(i >= 0 && i < width, "i index out of bounds")
        precondition(j >= 0 && j < depth, "j index out of bounds")

        let worldX = (Double(i) - Double(width-1) / 2.0) * cellSize
        let worldZ = (Double(j) - Double(depth-1) / 2.0) * cellSize
        return (worldX, worldZ)
    }

    /// 格点 p 上方离地 height 米的世界坐标：x、z 来自 `worldCoordinate`，y = map[i, j] + height。
    /// 观察者的眼睛、炮口、瞄准点都用它换算。
    public func surfacePoint(at p: GridPoint, height: Double) -> SIMD3<Double> {
        let (x, z) = worldCoordinate(i: p.i, j: p.j)
        return SIMD3(x, self[p.i, p.j] + height, z)
    }

    public func gridCoordinate(x: Double, z: Double) -> (i: Double, j: Double) {
        precondition(x.isFinite && z.isFinite, "Coordinates must be finite numbers")

        let i = (x / cellSize) + Double(width - 1) / 2.0
        let j = (z / cellSize) + Double(depth - 1) / 2.0

        return (i, j)
    }

    private static func barycentric(_ p: SIMD2<Double>, _ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> SIMD3<Double> {
        let v0 = b - a, v1 = c - a, v2 = p - a
        let d = v0.cross(v1)
        let w1 = v2.cross(v1) / d
        let w2 = v0.cross(v2) / d
        return SIMD3<Double>(1 - w1 - w2, w1, w2)
    }

    private func triangleInterpolation(i: Double, j: Double) -> Double {
        let ii = Swift.min(Int(i.rounded(.down)), width - 2)
        let jj = Swift.min(Int(j.rounded(.down)), depth - 2)
        let p = SIMD2<Double>(i - Double(ii), j - Double(jj))

        func interpolate(_ tri: [SIMD2<Int>], _ w: SIMD3<Double>) -> Double {
            w.x * grid[ii + tri[0].x, jj + tri[0].y]
            + w.y * grid[ii + tri[1].x, jj + tri[1].y]
            + w.z * grid[ii + tri[2].x, jj + tri[2].y]
        }

        func weights(_ tri: [SIMD2<Int>]) -> SIMD3<Double> {
            Self.barycentric(p, SIMD2<Double>(tri[0]), SIMD2<Double>(tri[1]), SIMD2<Double>(tri[2]))
        }

        let first = Self.cellTriangles[0]
        let w = weights(first)
        if w.min() >= 0 {
            return interpolate(first, w)
        }

        let second = Self.cellTriangles[1]
        return interpolate(second, weights(second))
    }

    /// if out of bounds, clamp to nearest edge
    public func height(at x: Double, z: Double) -> Double {
        var (i, j) = gridCoordinate(x: x, z: z)

        i = Swift.max(0, Swift.min(Double(width - 1), i))
        j = Swift.max(0, Swift.min(Double(depth - 1), j))

        let height = triangleInterpolation(i: i, j: j)

        return height
    }

    public func vertexNormal(i: Int, j: Int) -> SIMD3<Double> {
        let iL = Swift.max(i - 1, 0), iR = Swift.min(i + 1, width - 1)
        let jD = Swift.max(j - 1, 0), jU = Swift.min(j + 1, depth - 1)
        let hL = grid[iL, j]
        let hR = grid[iR, j]
        let hD = grid[i, jD]
        let hU = grid[i, jU]

        let normalX = (hL - hR) / (cellSize * Double(iR - iL))
        let normalZ = (hD - hU) / (cellSize * Double(jU - jD))

        let normal = SIMD3<Double>(normalX, 1, normalZ)
        return normal.normalized
    }

    public func highestPoint() -> GridPoint {
        var highest = GridPoint(i: 0, j: 0)
        for j in 0..<depth {
            for i in 0..<width {
                if grid[i, j] > grid[highest.i, highest.j] { highest = GridPoint(i: i, j: j) }
            }
        }
        return highest
    }

    public func lowestPoint() -> GridPoint {
        var lowest = GridPoint(i: 0, j: 0)
        for j in 0..<depth {
            for i in 0..<width {
                if grid[i, j] < grid[lowest.i, lowest.j] { lowest = GridPoint(i: i, j: j) }
            }
        }
        return lowest
    }
}

extension HeightMap: Sequence {
    public func makeIterator() -> IndexingIterator<[Double]> {
        return grid.makeIterator()
    }
}