import Testing
@testable import CommandCore

@Suite("AsciiMap")
struct AsciiMapTests {
    static let gradient = Array(" .:-=+*#%@")

    @Test func dimensionsAndCellLayout() {
        var rng = SplitMix64(seed: 3)
        let map = HeightMap(width: 11, depth: 7, cellSize: 1.0) { _, _ in rng.nextUnitDouble() }
        let rows = asciiMap(map)

        #expect(rows.count == map.depth)
        for row in rows {
            let chars = Array(row)
            #expect(chars.count == 2 * map.width)
            for (k, c) in chars.enumerated() {
                if k % 2 == 0 {
                    #expect(Self.gradient.contains(c), "unexpected char '\(c)' in \"\(row)\"")
                } else {
                    #expect(c == " ")
                }
            }
        }
    }

    @Test func linearRampCoversWholeGradient() {
        let map = HeightMap(width: 10, depth: 2, cellSize: 1.0) { i, _ in Double(i) }
        let rows = asciiMap(map)
        let expected = Self.gradient.map { "\($0) " }.joined()
        #expect(rows == [expected, expected])
    }

    @Test(arguments: [(0.0, 1.0), (-50.0, -10.0), (1000.0, 1000.5)])
    func extremesMapToGradientEnds(low: Double, high: Double) {
        var map = HeightMap(width: 4, depth: 3, cellSize: 1.0, initialValue: (low + high) / 2)
        map[0, 0] = low
        map[3, 2] = high
        let rows = asciiMap(map).map(Array.init)

        #expect(rows[0][0] == Self.gradient.first!)
        #expect(rows[2][6] == Self.gradient.last!)
    }

    @Test func rowsAreZColumnsAreX() {
        var map = HeightMap(width: 5, depth: 3, cellSize: 1.0, initialValue: 0.0)
        map[3, 1] = 1.0
        let rows = asciiMap(map).map(Array.init)

        for z in 0..<map.depth {
            for x in 0..<map.width {
                let expected: Character = (x == 3 && z == 1) ? "@" : " "
                #expect(rows[z][2 * x] == expected, "cell (\(x), \(z))")
            }
        }
    }

    @Test func characterIndexIsMonotonicInHeight() {
        var rng = SplitMix64(seed: 17)
        let map = HeightMap(width: 16, depth: 16, cellSize: 1.0) { _, _ in rng.nextUnitDouble() * 30 }
        let rows = asciiMap(map).map(Array.init)

        var cells: [(h: Double, index: Int)] = []
        for z in 0..<map.depth {
            for x in 0..<map.width {
                let index = Self.gradient.firstIndex(of: rows[z][2 * x])!
                cells.append((map[x, z], index))
            }
        }
        cells.sort { $0.h < $1.h }
        for k in 1..<cells.count {
            #expect(cells[k].index >= cells[k - 1].index)
        }
    }

    @Test func flatMapIsAllLowest() {
        let map = HeightMap(width: 4, depth: 3, cellSize: 1.0, initialValue: 7.0)
        let row = String(repeating: "\(Self.gradient.first!) ", count: 4)
        #expect(asciiMap(map) == [row, row, row])
    }

    @Test func renderFormat() {
        var cells = Grid2D<Character>(width: 2, depth: 2, initialValue: ".")
        cells[0, 0] = "a"; cells[1, 0] = "b"
        cells[0, 1] = "c"; cells[1, 1] = "d"
        #expect(render(cells) == ["a b ", "c d "])
    }

    @Test func asciiMapIsCellsThenRender() {
        let map = TerrainGenerator(seed: 42, octaves: 4, baseFrequency: 0.08, persistence: 0.5,
                                   lacunarity: 2.0, maxHeight: 120).generate(width: 17, depth: 11, cellSize: 10)
        #expect(render(asciiCells(map)) == asciiMap(map))
    }

    @Test func overlayHiddenTouchesOnlyHiddenCells() {
        var rng = SplitMix64(seed: 5)
        let map = HeightMap(width: 9, depth: 6, cellSize: 1) { _, _ in rng.nextUnitDouble() }
        let before = asciiCells(map)
        let vis = Grid2D<Bool>(width: 9, depth: 6) { _, _ in rng.next() % 3 != 0 }

        var cells = before
        overlayHidden(&cells, visibility: vis)
        var hidden = 0
        for j in 0..<6 {
            for i in 0..<9 {
                if vis[i, j] {
                    #expect(cells[i, j] == before[i, j], "(\(i), \(j)) is visible but changed")
                } else {
                    #expect(cells[i, j] == "~", "(\(i), \(j)) is hidden but shows '\(cells[i, j])'")
                    hidden += 1
                }
            }
        }
        #expect(hidden > 0 && hidden < 54, "hidden \(hidden)")
    }
    
    @Test func overlayPathAlongX() throws {
        let map = HeightMap(width: 30, depth: 7, cellSize: 10, initialValue: 0)
        let start = GridPoint(i: 3, j: 4)

        let traj = Trajectory.simulate(from: map.surfacePoint(at: start, height: 2), velocity: SIMD3(30, 15, 0),
                                       model: BallisticModel(), dt: 0.01, maxTime: 30, floorY: -1)
        let impact = try #require(map.firstImpact(of: traj))

        var cells = Grid2D<Character>(width: 30, depth: 7, initialValue: " ")
        overlayPath(&cells, map: map, trajectory: traj, until: impact)

        var marked: [GridPoint] = []
        for j in 0..<7 {
            for i in 0..<30 where cells[i, j] == "o" { marked.append(GridPoint(i: i, j: j)) }
        }
        #expect(marked.count >= 5, "only \(marked.count) cells marked")
        #expect(marked.allSatisfy { $0.j == start.j }, "marked cells off row \(start.j): \(marked)")
        let columns = marked.map(\.i).sorted()
        #expect(columns.first == start.i, "path does not start at the gun: \(columns)")
        #expect(columns == Array(columns.first!...columns.last!), "columns not contiguous: \(columns)")

        let impactColumn = Int(map.gridCoordinate(x: impact.point.x, z: impact.point.z).i.rounded())
        #expect(abs(columns.last! - impactColumn) <= 1, "last column \(columns.last!), impact column \(impactColumn)")
    }

    @Test func markDrawnAfterPathWins() {
        let map = HeightMap(width: 20, depth: 5, cellSize: 10, initialValue: 0)
        let gun = GridPoint(i: 2, j: 2)
        let traj = Trajectory.simulate(from: map.surfacePoint(at: gun, height: 2), velocity: SIMD3(50, 20, 0),
                                       model: BallisticModel(), dt: 0.01, maxTime: 30, floorY: -1)
        var cells = Grid2D<Character>(width: 20, depth: 5, initialValue: ".")
        overlayPath(&cells, map: map, trajectory: traj, until: map.firstImpact(of: traj))
        #expect(cells[gun.i, gun.j] == "o")
        mark(&cells, at: gun, "A")
        #expect(cells[gun.i, gun.j] == "A")
        #expect(cells[gun.i + 1, gun.j] == "o")
    }
}
