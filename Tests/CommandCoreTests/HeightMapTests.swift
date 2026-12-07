import Testing
@testable import CommandCore

@Suite("HeightMap")
struct HeightMapTests {
    @Test func initialization() {
        let width = 5
        let depth = 5
        let cellSize = 1.0
        let initialValue = 0.0

        var heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize, initialValue: initialValue)

        #expect(heightMap.width == width)
        #expect(heightMap.depth == depth)
        #expect(heightMap.cellSize == cellSize)

        for i in 0..<width {
            for j in 0..<depth {
                #expect(heightMap[i, j] == initialValue)
            }
        }

        heightMap[2, 2] = 5.0
        #expect(heightMap[2, 2] == 5.0)
    }

    @Test func edgeCases() {
        let heightMap = HeightMap(width: 2, depth: 2, cellSize: 1.0, initialValue: 0.0)
        #expect(heightMap.width == 2)
        #expect(heightMap.depth == 2)
        #expect(heightMap.cellSize == 1.0)
    }

    @Test func heightAtCoordinate() {
        var randomGenerator = SplitMix64(seed: 0)
        
        let width = 10
        let depth = 10
        let cellSize = 1.0
        let heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize) { x, z in
            return randomGenerator.nextUnitDouble() * 10.0
        }

        for x in 0..<width {
            for z in 0..<depth {
                let (worldX, worldZ) = heightMap.worldCoordinate(i: x, j: z)
                let height = heightMap.height(at: worldX, z: worldZ)
                #expect(height == heightMap[x, z])
            }
        }
    }

    @Test func cellTrianglesCentroidConsistency() {
        var rng = SplitMix64(seed: 42)

        let width = 7
        let depth = 6
        let cellSize = 2.5
        let heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize) { _, _ in
            rng.nextUnitDouble() * 20.0 - 10.0
        }

        for ii in 0..<(width - 1) {
            for jj in 0..<(depth - 1) {
                for tri in HeightMap.cellTriangles {
                    let ci = Double(ii) + Double(tri[0].x + tri[1].x + tri[2].x) / 3.0
                    let cj = Double(jj) + Double(tri[0].y + tri[1].y + tri[2].y) / 3.0
                    let x = (ci - Double(width - 1) / 2.0) * cellSize
                    let z = (cj - Double(depth - 1) / 2.0) * cellSize

                    let expected = (
                        heightMap[ii + tri[0].x, jj + tri[0].y]
                        + heightMap[ii + tri[1].x, jj + tri[1].y]
                        + heightMap[ii + tri[2].x, jj + tri[2].y]
                    ) / 3.0

                    let sampled = heightMap.height(at: x, z: z)
                    #expect(abs(sampled - expected) < 1e-12,
                            "cell (\(ii), \(jj)) tri \(tri): sampled \(sampled), expected \(expected)")
                }
            }
        }
    }

    @Test func tiltedPlane() {
        let alpha = 0.37
        let beta = -1.25
        let width = 9
        let depth = 6
        let cellSize = 1.5

        func plane(_ x: Double, _ z: Double) -> Double { alpha * x + beta * z }

        let heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize) { i, j in
            let x = (Double(i) - Double(width - 1) / 2.0) * cellSize
            let z = (Double(j) - Double(depth - 1) / 2.0) * cellSize
            return plane(x, z)
        }

        let halfX = Double(width - 1) / 2.0 * cellSize
        let halfZ = Double(depth - 1) / 2.0 * cellSize
        var rng = SplitMix64(seed: 7)
        var samples: [(Double, Double)] = [
            (-halfX, -halfZ), (halfX, -halfZ), (-halfX, halfZ), (halfX, halfZ), (0, 0)
        ]
        for _ in 0..<1000 {
            let x = (rng.nextUnitDouble() * 2.0 - 1.0) * halfX
            let z = (rng.nextUnitDouble() * 2.0 - 1.0) * halfZ
            samples.append((x, z))
        }
        for (x, z) in samples {
            let sampled = heightMap.height(at: x, z: z)
            #expect(abs(sampled - plane(x, z)) < 1e-12,
                    "at (\(x), \(z)): sampled \(sampled), expected \(plane(x, z))")
        }

        let expectedNormal = SIMD3<Double>(-alpha, 1, -beta).normalized
        for i in 0..<width {
            for j in 0..<depth {
                let n = heightMap.vertexNormal(i: i, j: j)
                let error = (n - expectedNormal).length
                #expect(error < 1e-12, "normal at (\(i), \(j)): \(n), expected \(expectedNormal)")
            }
        }
    }

    @Test func outOfBoundsClamping() {
        let width = 5
        let depth = 5
        let cellSize = 1.0
        let heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize) { i, j in
            return Double(i + j)
        }

        let testCoordinates: [(Double, Double)] = [
            (-10.0, -10.0), (10.0, -10.0), (-10.0, 10.0), (10.0, 10.0),
            (-1.0, 2.0), (6.0, 3.0), (2.5, -5.0), (3.5, 7.0)
        ]

        for (x, z) in testCoordinates {
            let height = heightMap.height(at: x, z: z)
            let clampedX = max(-Double(width - 1) / 2.0 * cellSize,
                               min(Double(width - 1) / 2.0 * cellSize, x))
            let clampedZ = max(-Double(depth - 1) / 2.0 * cellSize,
                               min(Double(depth - 1) / 2.0 * cellSize, z))
            let (i, j) = heightMap.gridCoordinate(x: clampedX, z: clampedZ)
            let expectedHeight = heightMap[Int(i.rounded(.down)), Int(j.rounded(.down))]
            #expect(height == expectedHeight,
                    "at (\(x), \(z)): sampled \(height), expected \(expectedHeight)")
        }
    }

    @Test func coordinateConversionConsistency() {
        let width = 8
        let depth = 6
        let cellSize = 1.5
        let heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize, initialValue: 0.0)

        for i in 0..<width {
            for j in 0..<depth {
                let (x, z) = heightMap.worldCoordinate(i: i, j: j)
                let (ii, jj) = heightMap.gridCoordinate(x: x, z: z)
                #expect(Int(ii.rounded(.down)) == i && Int(jj.rounded(.down)) == j,
                        "grid (\(i), \(j)) -> world (\(x), \(z)) -> grid (\(ii), \(jj))")
            }
        }
    }

    @Test func originCoordinate() {
        let width = 5
        let depth = 5
        let cellSize = 1.0
        let heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize, initialValue: 0.0)

        let (x, z) = heightMap.worldCoordinate(i: width / 2, j: depth / 2)
        #expect(abs(x) < 1e-12 && abs(z) < 1e-12,
                "center grid coordinate should map to world origin, got (\(x), \(z))")
    }

    @Test func NormalTests() {
        let width = 5
        let depth = 5
        let cellSize = 1.0
        let heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize) { i, j in
            return Double(i + j)
        }

        for i in 0..<width {
            for j in 0..<depth {
                let normal = heightMap.vertexNormal(i: i, j: j)
                #expect(abs(normal.length - 1.0) < 1e-12, "normal at (\(i), \(j)) is not normalized: \(normal)")
            }
        }
    }

    @Test func highestAndLowestKnownPositions() {
        var map = HeightMap(width: 6, depth: 4, cellSize: 1.0, initialValue: 5.0)
        map[4, 1] = 9.0
        map[1, 3] = -2.0

        #expect(map.highestPoint() == GridPoint(i: 4, j: 1))
        #expect(map.lowestPoint() == GridPoint(i: 1, j: 3))
    }

    @Test(arguments: [(0, 0), (6, 0), (0, 3), (6, 3), (3, 0), (6, 2)])
    func extremesOnBoundary(i: Int, j: Int) {
        var high = HeightMap(width: 7, depth: 4, cellSize: 1.0, initialValue: 0.0)
        high[i, j] = 1.0
        #expect(high.highestPoint() == GridPoint(i: i, j: j))

        var low = HeightMap(width: 7, depth: 4, cellSize: 1.0, initialValue: 0.0)
        low[i, j] = -1.0
        #expect(low.lowestPoint() == GridPoint(i: i, j: j))
    }

    @Test func extremesTieBreakingIsFirstInRowMajorOrder() {
        var map = HeightMap(width: 5, depth: 5, cellSize: 1.0, initialValue: 0.0)
        map[1, 2] = 7.0
        map[3, 1] = 7.0
        map[2, 4] = -7.0
        map[4, 0] = -7.0
        #expect(map.highestPoint() == GridPoint(i: 3, j: 1))
        #expect(map.lowestPoint() == GridPoint(i: 4, j: 0))

        let flat = HeightMap(width: 3, depth: 3, cellSize: 1.0, initialValue: 2.0)
        #expect(flat.highestPoint() == GridPoint(i: 0, j: 0))
        #expect(flat.lowestPoint() == GridPoint(i: 0, j: 0))
    }

    @Test func extremesMatchSequenceMinMax() {
        var rng = SplitMix64(seed: 99)
        let map = HeightMap(width: 13, depth: 9, cellSize: 1.0) { _, _ in rng.nextUnitDouble() * 50 - 25 }

        let hi = map.highestPoint()
        let lo = map.lowestPoint()
        #expect(map[hi.i, hi.j] == map.max())
        #expect(map[lo.i, lo.j] == map.min())
    }

    @Test func extremesOfGeneratedTerrain() {
        let generator = TerrainGenerator(seed: 42, octaves: 4, baseFrequency: 0.08,
                                         persistence: 0.5, lacunarity: 2.0, maxHeight: 100.0)
        let map = generator.generate(width: 24, depth: 24, cellSize: 1.0)

        let hi = map.highestPoint()
        let lo = map.lowestPoint()
        #expect(map[hi.i, hi.j] == 100.0)
        #expect(map[lo.i, lo.j] == 0.0)
    }

    @Test(arguments: [0.0, 2.0, -0.5])
    func surfacePoint(height h: Double) {
        var rng = SplitMix64(seed: 23)
        let map = HeightMap(width: 7, depth: 5, cellSize: 10) { _, _ in rng.nextUnitDouble() * 120 }
        for j in 0..<map.depth {
            for i in 0..<map.width {
                let p = map.surfacePoint(at: GridPoint(i: i, j: j), height: h)
                let (x, z) = map.worldCoordinate(i: i, j: j)
                #expect(p.x == x && p.z == z, "(\(i), \(j)): \(p) vs world (\(x), \(z))")
                #expect(p.y == map[i, j] + h, "(\(i), \(j)): y \(p.y), ground \(map[i, j])")
            }
        }
    }
}