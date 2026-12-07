import Testing
@testable import CommandCore

@Suite("Viewshed")
struct ViewshedTests {

    static func randomTerrain(seed: UInt64, width: Int, depth: Int, amplitude: Double = 10) -> HeightMap {
        var rng = SplitMix64(seed: seed)
        return HeightMap(width: width, depth: depth, cellSize: 1.0) { _, _ in rng.nextUnitDouble() * amplitude }
    }

    static func generatedTerrain(seed: UInt64, size: Int = 25) -> HeightMap {
        TerrainGenerator(seed: seed, octaves: 4, baseFrequency: 0.15, persistence: 0.5, lacunarity: 2.0, maxHeight: 30)
            .generate(width: size, depth: size, cellSize: 1.0)
    }

    static func count(_ vis: Grid2D<Bool>) -> (visible: Int, hidden: Int) {
        let visible = vis.filter { $0 }.count
        return (visible, vis.width * vis.depth - visible)
    }
    
    @Test(arguments: [(0, 0), (20, 0), (0, 14), (20, 14), (10, 7)])
    func flatGroundIsFullyVisible(i: Int, j: Int) {
        let map = HeightMap(width: 21, depth: 15, cellSize: 1.0, initialValue: 3.0)
        let vis = Viewshed.compute(on: map, observer: GridPoint(i: i, j: j), eyeHeight: 2, targetHeight: 1)
        #expect(vis.width == map.width && vis.depth == map.depth)
        #expect(Self.count(vis).hidden == 0)
    }

    @Test func wallBlocksEverythingBehindIt() {
        var map = HeightMap(width: 21, depth: 21, cellSize: 1.0, initialValue: 0.0)
        for j in 0..<21 { map[10, j] = 50 }

        let vis = Viewshed.compute(on: map, observer: GridPoint(i: 2, j: 10), eyeHeight: 2, targetHeight: 1)
        for j in 0..<21 {
            for i in 0..<21 {
                if i <= 10 {
                    #expect(vis[i, j], "(\(i), \(j)) should be visible")
                } else {
                    #expect(!vis[i, j], "(\(i), \(j)) should be hidden behind the wall")
                }
            }
        }
    }

    @Test(arguments: [(UInt64(1), 15, 11), (UInt64(2), 21, 21), (UInt64(3), 9, 17)])
    func pointSymmetricTerrainGivesPointSymmetricViewshed(seed: UInt64, width: Int, depth: Int) {
        let r = Self.randomTerrain(seed: seed, width: width, depth: depth)
        let map = HeightMap(width: width, depth: depth, cellSize: 1.0) { i, j in
            r[i, j] + r[width - 1 - i, depth - 1 - j]
        }
        let center = GridPoint(i: width / 2, j: depth / 2)
        let vis = Viewshed.compute(on: map, observer: center, eyeHeight: 2, targetHeight: 1)

        for j in 0..<depth {
            for i in 0..<width {
                #expect(vis[i, j] == vis[width - 1 - i, depth - 1 - j], "(\(i), \(j)) vs its point mirror")
            }
        }
        let (visible, hidden) = Self.count(vis)
        #expect(visible > 0 && hidden > 0, "visible \(visible), hidden \(hidden)")
    }

    @Test(arguments: [UInt64(7), 8, 9])
    func raisingEyeNeverHidesVisibleCells(seed: UInt64) {
        let map = Self.generatedTerrain(seed: seed)
        var rng = SplitMix64(seed: seed &+ 77)

        for _ in 0..<4 {
            let observer = GridPoint(i: Int(rng.next() % UInt64(map.width)), j: Int(rng.next() % UInt64(map.depth)))
            let low = Viewshed.compute(on: map, observer: observer, eyeHeight: 2, targetHeight: 1)
            let high = Viewshed.compute(on: map, observer: observer, eyeHeight: 50, targetHeight: 1)

            for j in 0..<map.depth {
                for i in 0..<map.width where low[i, j] {
                    #expect(high[i, j], "observer \(observer): (\(i), \(j)) visible at 2 m but hidden at 50 m")
                }
            }
            #expect(Self.count(high).visible >= Self.count(low).visible)
        }
    }

    @Test(arguments: [UInt64(11), 12])
    func singleQueryMatchesCompute(seed: UInt64) {
        let map = Self.generatedTerrain(seed: seed)
        let observer = GridPoint(i: 6, j: 17)
        let vis = Viewshed.compute(on: map, observer: observer, eyeHeight: 1.8, targetHeight: 0.5)

        var rng = SplitMix64(seed: seed &* 31)
        var seen = (visible: 0, hidden: 0)
        for _ in 0..<200 {
            let target = GridPoint(i: Int(rng.next() % UInt64(map.width)), j: Int(rng.next() % UInt64(map.depth)))
            let single = Viewshed.hasLineOfSight(on: map, from: observer, eyeHeight: 1.8, to: target, targetHeight: 0.5)
            #expect(single == vis[target.i, target.j], "target \(target)")
            if single { seen.visible += 1 } else { seen.hidden += 1 }
        }
        #expect(seen.visible > 0 && seen.hidden > 0, "sampled only one outcome: \(seen)")
    }

    // MARK: - 6. 同一格

    /// 观察点所在的格可见：eyeHeight ≠ targetHeight（竖直线段）和 eyeHeight == targetHeight（零长度线段）。
    @Test(arguments: [(2.0, 1.0), (1.0, 2.0), (1.5, 1.5), (0.0, 0.0)])
    func observerCellIsVisible(eyeHeight: Double, targetHeight: Double) {
        let map = Self.generatedTerrain(seed: 5)
        for observer in [GridPoint(i: 0, j: 0), GridPoint(i: 12, j: 12), GridPoint(i: 24, j: 3)] {
            #expect(Viewshed.hasLineOfSight(on: map, from: observer, eyeHeight: eyeHeight, to: observer, targetHeight: targetHeight),
                    "observer \(observer), eye \(eyeHeight), target \(targetHeight)")
            let vis = Viewshed.compute(on: map, observer: observer, eyeHeight: eyeHeight, targetHeight: targetHeight)
            #expect(vis[observer.i, observer.j])
        }
    }
}
