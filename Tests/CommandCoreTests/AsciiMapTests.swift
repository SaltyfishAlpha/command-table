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
}
