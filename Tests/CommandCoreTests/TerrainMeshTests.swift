import Testing
@testable import CommandCore

@Suite("TerrainMesh")
struct TerrainMeshTests {
    static func randomMap(width: Int = 9, depth: Int = 7, seed: UInt64 = 11) -> HeightMap {
        TerrainGenerator(seed: seed, octaves: 4, baseFrequency: 0.08, persistence: 0.5, lacunarity: 2.0,
                         maxHeight: 120).generate(width: width, depth: depth, cellSize: 10)
    }

    @Test func vertexCount() {
        let mesh = TerrainMesh(map: HeightMap(width: 4, depth: 3, cellSize: 1, initialValue: 0))
        #expect(mesh.width == 4 && mesh.depth == 3)
        #expect(mesh.positions.count == 12 && mesh.normals.count == 12 && mesh.uvs.count == 12)
    }

    @Test func positionsAreRowMajorSurfacePoints() {
        let map = Self.randomMap()
        let mesh = TerrainMesh(map: map)
        var rng = SplitMix64(seed: 4)
        for _ in 0..<20 {
            let i = rng.nextInt(from: 0, to: map.width), j = rng.nextInt(from: 0, to: map.depth)
            let expected = SIMD3<Float>(map.surfacePoint(at: GridPoint(i: i, j: j), height: 0))
            #expect(mesh.positions[j * map.width + i] == expected, "(\(i), \(j))")
            #expect(mesh.normals[j * map.width + i] == SIMD3<Float>(map.vertexNormal(i: i, j: j)), "(\(i), \(j))")
        }
    }

    @Test func flatNormalsPointUp() {
        let mesh = TerrainMesh(map: HeightMap(width: 5, depth: 4, cellSize: 10, initialValue: 3))
        #expect(mesh.normals.allSatisfy { $0 == SIMD3<Float>(0, 1, 0) })
    }

    @Test func uvsSitOnPixelCentres() {
        let w = 4, d = 3
        let mesh = TerrainMesh(map: HeightMap(width: w, depth: d, cellSize: 1, initialValue: 0))
        #expect(mesh.uvs.first == SIMD2<Float>(0.5 / Float(w), 0.5 / Float(d)))
        #expect(mesh.uvs.last == SIMD2<Float>(1 - 0.5 / Float(w), 1 - 0.5 / Float(d)))
        #expect(mesh.uvs[1 * w + 2] == SIMD2<Float>(2.5 / Float(w), 1.5 / Float(d)))
    }

    @Test func indexCountAndRange() {
        let map = Self.randomMap()
        let mesh = TerrainMesh(map: map)
        #expect(mesh.indices.count == 6 * (map.width - 1) * (map.depth - 1))
        #expect(mesh.indices.allSatisfy { Int($0) < mesh.positions.count })
    }

    @Test func trianglesFaceUp() {
        let mesh = TerrainMesh(map: Self.randomMap(width: 16, depth: 13))
        for t in 0..<(mesh.indices.count / 3) {
            let p0 = mesh.positions[Int(mesh.indices[3 * t])]
            let p1 = mesh.positions[Int(mesh.indices[3 * t + 1])]
            let p2 = mesh.positions[Int(mesh.indices[3 * t + 2])]
            let n = (p1 - p0).cross(p2 - p0)
            #expect(n.y > 0, "triangle \(t): normal \(n)")
        }
    }

    @Test func bothTrianglesShareDiagonal() {
        let map = Self.randomMap()
        let mesh = TerrainMesh(map: map)
        let w = map.width
        for j in 0..<(map.depth - 1) {
            for i in 0..<(w - 1) {
                let c = 6 * (j * (w - 1) + i)
                let v00 = UInt32(j * w + i), v11 = UInt32((j + 1) * w + i + 1)
                for tri in [mesh.indices[c..<c + 3], mesh.indices[c + 3..<c + 6]] {
                    #expect(tri.contains(v00) && tri.contains(v11), "cell (\(i), \(j)): \(Array(tri))")
                }
            }
        }
    }

    @Test func meshTrianglesMatchHeightInterpolation() {
        let map = Self.randomMap(width: 12, depth: 10, seed: 99)
        let mesh = TerrainMesh(map: map)
        let w = map.width
        var rng = SplitMix64(seed: 8)

        func grid(_ v: UInt32) -> SIMD2<Double> { SIMD2(Double(Int(v) % w), Double(Int(v) / w)) }
        func height(_ v: UInt32) -> Double { map[Int(v) % w, Int(v) / w] }

        for _ in 0..<300 {
            let i = rng.nextInt(from: 0, to: w - 1), j = rng.nextInt(from: 0, to: map.depth - 1)
            let a = 0.001 + 0.998 * rng.nextUnitDouble(), b = 0.001 + 0.998 * rng.nextUnitDouble()
            let p = SIMD2(Double(i) + a, Double(j) + b)
            let c = 6 * (j * (w - 1) + i)

            var found: (tri: Int, h: Double)? = nil
            for tri in 0..<2 {
                let v = (0..<3).map { mesh.indices[c + 3 * tri + $0] }
                let q0 = grid(v[0]), q1 = grid(v[1]), q2 = grid(v[2])
                let e1 = q1 - q0, e2 = q2 - q0, r = p - q0
                let det = e1.x * e2.y - e1.y * e2.x
                let w1 = (r.x * e2.y - r.y * e2.x) / det
                let w2 = (e1.x * r.y - e1.y * r.x) / det
                let w0 = 1 - w1 - w2
                if w0 >= -1e-12 && w1 >= -1e-12 && w2 >= -1e-12 {
                    found = (tri, w0 * height(v[0]) + w1 * height(v[1]) + w2 * height(v[2]))
                    break
                }
            }
            guard let found else { Issue.record("cell (\(i), \(j)) point (\(a), \(b)) in neither triangle"); continue }

            let h00 = map[i, j], h10 = map[i + 1, j], h01 = map[i, j + 1], h11 = map[i + 1, j + 1]
            let formula = a >= b ? h00 + a * (h10 - h00) + b * (h11 - h10)
                                 : h00 + b * (h01 - h00) + a * (h11 - h01)
            #expect(found.tri == (a >= b ? 0 : 1), "cell (\(i), \(j)) (\(a), \(b)) fell in triangle \(found.tri)")

            let (x0, z0) = map.worldCoordinate(i: i, j: j)
            let sampled = map.height(at: x0 + a * map.cellSize, z: z0 + b * map.cellSize)
            #expect(abs(found.h - sampled) < 1e-9, "cell (\(i), \(j)) (\(a), \(b)): mesh \(found.h), map \(sampled)")
            #expect(abs(formula - sampled) < 1e-9, "cell (\(i), \(j)) (\(a), \(b)): formula \(formula), map \(sampled)")
        }
    }

    // MARK: - terrainColors

    static func rgba(_ c: SIMD3<Double>) -> SIMD4<UInt8> {
        SIMD4(UInt8((c.x * 255).rounded()), UInt8((c.y * 255).rounded()), UInt8((c.z * 255).rounded()), 255)
    }

    @Test func colorCountAndAlpha() {
        let map = Self.randomMap()
        let pixels = terrainColors(map: map, visibility: nil)
        #expect(pixels.count == map.width * map.depth)
        #expect(pixels.allSatisfy { $0.w == 255 })
    }

    @Test func lowestIsGreenHighestIsGrey() {
        let map = Self.randomMap()
        let pixels = terrainColors(map: map, visibility: nil)
        let lo = map.lowestPoint(), hi = map.highestPoint()
        #expect(pixels[lo.j * map.width + lo.i] == Self.rgba(SIMD3(0.29, 0.49, 0.25)))
        #expect(pixels[hi.j * map.width + hi.i] == Self.rgba(SIMD3(0.85, 0.85, 0.82)))
    }

    @Test func midHeightIsBrownAndRowMajor() {
        let map = HeightMap(width: 3, depth: 2, cellSize: 1) { i, _ in Double(i) }
        let pixels = terrainColors(map: map, visibility: nil)
        let green = Self.rgba(SIMD3(0.29, 0.49, 0.25)), brown = Self.rgba(SIMD3(0.55, 0.42, 0.28))
        let grey = Self.rgba(SIMD3(0.85, 0.85, 0.82))
        #expect(pixels == [green, brown, grey, green, brown, grey])
    }

    @Test func flatMapIsAllLowColor() {
        let pixels = terrainColors(map: HeightMap(width: 4, depth: 3, cellSize: 1, initialValue: 7), visibility: nil)
        #expect(pixels.allSatisfy { $0 == Self.rgba(SIMD3(0.29, 0.49, 0.25)) })
    }

    @Test func hiddenCellsAreDarkenedOnce() {
        let map = Self.randomMap()
        var rng = SplitMix64(seed: 21)
        let vis = Grid2D<Bool>(width: map.width, depth: map.depth) { _, _ in rng.next() % 3 != 0 }
        let plain = terrainColors(map: map, visibility: nil)
        let shaded = terrainColors(map: map, visibility: vis)
        let lo = map.min()!, hi = map.max()!
        var hidden = 0
        for j in 0..<map.depth {
            for i in 0..<map.width {
                let k = j * map.width + i
                if vis[i, j] {
                    #expect(shaded[k] == plain[k], "(\(i), \(j)) visible but changed")
                } else {
                    hidden += 1
                    let t = (map[i, j] - lo) / (hi - lo)
                    let low = SIMD3(0.29, 0.49, 0.25), mid = SIMD3(0.55, 0.42, 0.28), high = SIMD3(0.85, 0.85, 0.82)
                    let c = t < 0.5 ? low + (mid - low) * (t / 0.5) : mid + (high - mid) * ((t - 0.5) / 0.5)
                    #expect(shaded[k] == Self.rgba(c * 0.4), "(\(i), \(j))")
                }
            }
        }
        #expect(hidden > 0)
    }
}
