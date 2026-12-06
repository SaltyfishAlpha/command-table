import Testing
@testable import CommandCore

@Suite("TerrainRaycast")
struct TerrainRaycastTests {

    static func flat(width: Int = 41, depth: Int = 41, cellSize: Double = 1.0, height: Double = 0.0) -> HeightMap {
        HeightMap(width: width, depth: depth, cellSize: cellSize, initialValue: height)
    }

    static func randomTerrain(seed: UInt64, size: Int = 17, cellSize: Double = 1.0, amplitude: Double = 10.0) -> HeightMap {
        randomTerrain(seed: seed, width: size, depth: size, cellSize: cellSize, amplitude: amplitude)
    }

    static func randomTerrain(seed: UInt64, width: Int, depth: Int, cellSize: Double = 1.0, amplitude: Double = 10.0) -> HeightMap {
        var rng = SplitMix64(seed: seed)
        return HeightMap(width: width, depth: depth, cellSize: cellSize) { _, _ in rng.nextUnitDouble() * amplitude }
    }

    static func gap(_ map: HeightMap, _ ray: Ray, _ t: Double) -> Double {
        let p = ray.point(at: t)
        return p.y - map.height(at: p.x, z: p.z)
    }

    static func isInside(_ map: HeightMap, _ p: SIMD3<Double>, tolerance: Double = 0) -> Bool {
        let halfX = Double(map.width - 1) / 2 * map.cellSize
        let halfZ = Double(map.depth - 1) / 2 * map.cellSize
        return abs(p.x) <= halfX + tolerance && abs(p.z) <= halfZ + tolerance
    }

    @Test func flatHorizontalRayAboveGroundMisses() {
        let map = Self.flat()
        let ray = Ray(origin: SIMD3(-5, 1, 3), direction: SIMD3(1, 0, 0.4))
        #expect(map.firstHit(ray, maxDistance: 100) == nil)
    }

    @Test func flatDiagonalRayHitsAtTenRootTwo() {
        let map = Self.flat()
        let ray = Ray(origin: SIMD3(0, 10, 0), direction: SIMD3(1, -1, 0))
        let t = map.firstHit(ray, maxDistance: 100)
        let expected = 10 * 2.0.squareRoot()
        #expect(t != nil)
        if let t { #expect(abs(t - expected) < 1e-9, "t = \(t), expected \(expected)") }
    }

    @Test func flatDiagonalRayBeyondMaxDistanceMisses() {
        let map = Self.flat()
        let ray = Ray(origin: SIMD3(0, 10, 0), direction: SIMD3(1, -1, 0))
        #expect(map.firstHit(ray, maxDistance: 14) == nil)   // 10√2 ≈ 14.142
    }

    @Test func wallIsHitWhereSlopeReachesRayHeight() {
        var map = Self.flat(width: 21, depth: 5)
        for j in 0..<5 { map[10, j] = 50 }

        let fromLeft = Ray(origin: SIMD3(-10, 2, 0), direction: SIMD3(1, 0, 0))
        let tLeft = map.firstHit(fromLeft, maxDistance: 30)
        #expect(tLeft != nil)
        if let tLeft {
            #expect(abs(tLeft - 9.04) < 1e-9)
            #expect(abs(fromLeft.point(at: tLeft).x - (-0.96)) < 1e-9)
        }

        let fromRight = Ray(origin: SIMD3(10, 2, 0), direction: SIMD3(-1, 0, 0))
        let tRight = map.firstHit(fromRight, maxDistance: 30)
        #expect(tRight != nil)
        if let tRight {
            #expect(abs(tRight - 9.04) < 1e-9)
            #expect(abs(fromRight.point(at: tRight).x - 0.96) < 1e-9)
        }

        let offRow = Ray(origin: SIMD3(-10, 2, 0.37), direction: SIMD3(1, 0, 0))
        if let t = map.firstHit(offRow, maxDistance: 30) {
            #expect(abs(t - 9.04) < 1e-9)
        } else {
            Issue.record("off-row ray missed the wall")
        }
    }

    static func ridgeMap() -> HeightMap {
        var map = HeightMap(width: 3, depth: 3, cellSize: 1.0, initialValue: 0.0)
        map[1, 1] = 2
        return map
    }

    @Test func handWorkedRidgeHeightsAtBreakpoints() {
        let map = Self.ridgeMap()
        let breakpoints = [0.0, 0.5, 1.0, 1.5, 2.0]
        let expectedHeights = [0.0, 1.0, 1.0, 0.0, 0.0]
        for (t, h) in zip(breakpoints, expectedHeights) {
            let sampled = map.height(at: -1 + t, z: -0.5)
            #expect(abs(sampled - h) < 1e-12, "t = \(t): h = \(sampled), expected \(h)")
        }
    }

    @Test func handWorkedRidgeGrazingMisses() {
        let map = Self.ridgeMap()
        let ray = Ray(origin: SIMD3(-1, 1, -0.5), direction: SIMD3(1, 0, 0))
        #expect(map.firstHit(ray, maxDistance: 2) == nil)
    }

    @Test func handWorkedRidgeHitAtPointFour() {
        let map = Self.ridgeMap()
        let ray = Ray(origin: SIMD3(-1, 0.8, -0.5), direction: SIMD3(1, 0, 0))
        let t = map.firstHit(ray, maxDistance: 2)
        #expect(t != nil)
        if let t {
            #expect(abs(t - 0.4) < 1e-12, "t = \(t)")
            let p = ray.point(at: t)
            #expect(abs(p.x - (-0.6)) < 1e-12)
            #expect(abs(map.height(at: p.x, z: p.z) - 0.8) < 1e-12) 
        }
    }

    @Test func rayPointingAwayFromMapMisses() {
        let map = Self.flat(height: 5)
        #expect(map.firstHit(Ray(origin: SIMD3(-30, 10, 0), direction: SIMD3(-1, -1, 0)), maxDistance: 100) == nil)
        #expect(map.firstHit(Ray(origin: SIMD3(0, 1, 30), direction: SIMD3(0, 0, 1)), maxDistance: 100) == nil)
        #expect(map.firstHit(Ray(origin: SIMD3(25, 1, 25), direction: SIMD3(1, -0.2, 1)), maxDistance: 100) == nil)
    }

    @Test func rayLeavingMapAboveGroundMisses() {
        let map = Self.flat()
        let ray = Ray(origin: SIMD3(0, 5, 0), direction: SIMD3(1, -0.1, 0))  // 走 20 米只下降约 2 米
        #expect(map.firstHit(ray, maxDistance: 100) == nil)
    }

    @Test func rayStartingOutsideEnteringMapHits() {
        let map = Self.flat()   // x ∈ [−20, 20]
        let ray = Ray(origin: SIMD3(-30, 15, 0), direction: SIMD3(1, -1, 0))
        let t = map.firstHit(ray, maxDistance: 100)
        let expected = 15 * 2.0.squareRoot()   // 落在 x = −15
        #expect(t != nil)
        if let t { #expect(abs(t - expected) < 1e-9) }
    }

    @Test func rayCrossingOverMapMisses() {
        let map = Self.flat()
        let ray = Ray(origin: SIMD3(-30, 5, 0), direction: SIMD3(1, 0, 0))
        #expect(map.firstHit(ray, maxDistance: 100) == nil)
    }

    @Test func parallelRayOutsideShortAxisMisses() {
        let map = Self.flat(width: 21, depth: 5, height: 5)
        // v = z + 2 = 8：在 [0, depth−1] = [0, 4] 之外，但在 [0, width−1] = [0, 20] 之内
        let ray = Ray(origin: SIMD3(-15, 1, 6), direction: SIMD3(1, 0, 0))
        #expect(map.firstHit(ray, maxDistance: 100) == nil)
    }

    @Test(arguments: [[1.0, 0, 0], [0, 1, 0], [0.3, -0.5, -0.8], [-1, 2, 0.1]])
    func buriedOriginReturnsZero(components: [Double]) {
        let direction = SIMD3(components[0], components[1], components[2])

        let map = Self.flat(height: 5)
        #expect(map.firstHit(Ray(origin: SIMD3(3, 2, -4), direction: direction), maxDistance: 50) == 0)

        let rough = Self.randomTerrain(seed: 11)
        let origin = SIMD3<Double>(1.3, rough.height(at: 1.3, z: -2.7) - 0.5, -2.7)
        #expect(rough.firstHit(Ray(origin: origin, direction: direction), maxDistance: 50) == 0)
    }

    @Test func lowSideEntryReturnsEnterDistance() {
        let map = Self.flat(height: 5)   // x ∈ [−20, 20]

        let straight = Ray(origin: SIMD3(-30, 1, 0), direction: SIMD3(1, 0, 0))
        let t1 = map.firstHit(straight, maxDistance: 100)
        #expect(t1 != nil)
        if let t1 { #expect(abs(t1 - 10) < 1e-9) }

        let diagonal = Ray(origin: SIMD3(-30, 1, -40), direction: SIMD3(1, 0.01, 2))
        let tEnterX = 10 / diagonal.direction.x       // x = −20
        let tEnterZ = 20 / diagonal.direction.z       // z = −20
        let tEnter = max(tEnterX, tEnterZ)
        let t2 = map.firstHit(diagonal, maxDistance: 100)
        #expect(t2 != nil)
        if let t2 { #expect(abs(t2 - tEnter) < 1e-9, "t = \(t2), t_enter = \(tEnter)") }
    }

    @Test func verticalTranslationInvariance() {
        let base = Self.randomTerrain(seed: 5)
        let shifted = HeightMap(width: base.width, depth: base.depth, cellSize: base.cellSize) { i, j in base[i, j] - 100 }
        #expect(shifted.max()! < 0)

        var rng = SplitMix64(seed: 500)
        var hits = 0
        for _ in 0..<200 {
            let origin = SIMD3(rng.nextUnitDouble() * 24 - 12, rng.nextUnitDouble() * 15, rng.nextUnitDouble() * 24 - 12)
            let direction = SIMD3(rng.nextUnitDouble() * 2 - 1, -rng.nextUnitDouble() - 0.05, rng.nextUnitDouble() * 2 - 1)

            let a = base.firstHit(Ray(origin: origin, direction: direction), maxDistance: 40)
            let b = shifted.firstHit(Ray(origin: origin - SIMD3(0, 100, 0), direction: direction), maxDistance: 40)

            switch (a, b) {
            case (nil, nil): break
            case let (a?, b?):
                hits += 1
                #expect(abs(a - b) < 1e-9, "origin \(origin), direction \(direction): \(a) vs \(b)")
            default:
                Issue.record("origin \(origin), direction \(direction): \(String(describing: a)) vs \(String(describing: b))")
            }
        }
        #expect(hits > 20)
    }

    /// 暴力对照：用 maxDistance/4096 的步长逐点采样 d = y − h 作为参考答案。
    ///   1. firstHit 返回 nil 时，地图内所有采样点 d ≥ −1e-9。
    ///   2. 返回 t* 时，交点在地表上：|y − h| < 1e-9
    ///      （例外：进入地图的一刻就在地下，此时 t* 必须是起点或地图边界）。
    ///   3. t* 之前地图内的所有采样点 d ≥ −1e-9：t* 确实是第一个交点。
    /// 把三角形对角线那一族 t 值从 u − v 换成 u + v，这个测试会失败。
    static func checkAgainstBruteForce(
        map: HeightMap, rng: inout SplitMix64, rays: Int, maxDistance: Double, label: String
    ) -> (hits: Int, misses: Int) {
        let halfX = Double(map.width - 1) / 2 * map.cellSize
        let halfZ = Double(map.depth - 1) / 2 * map.cellSize
        let steps = 4096
        let tolerance = 1e-9
        var hits = 0, misses = 0

        for _ in 0..<rays {
            // 起点在地图周围（含地图外），方向大多朝下
            let origin = SIMD3(
                (rng.nextUnitDouble() * 2 - 1) * (halfX + 4),
                rng.nextUnitDouble() * 14 - 1,
                (rng.nextUnitDouble() * 2 - 1) * (halfZ + 4)
            )
            let direction = SIMD3(rng.nextUnitDouble() * 2 - 1, rng.nextUnitDouble() * 1.2 - 0.9, rng.nextUnitDouble() * 2 - 1)
            guard direction.length > 1e-3 else { continue }
            let ray = Ray(origin: origin, direction: direction)

            let result = map.firstHit(ray, maxDistance: maxDistance)
            let limit = result ?? maxDistance

            for k in 0...steps {
                let t = maxDistance * Double(k) / Double(steps)
                guard t < limit || (result == nil && t <= limit) else { break }
                guard isInside(map, ray.point(at: t)) else { continue }
                let d = gap(map, ray, t)
                if d < -tolerance {
                    Issue.record("\(label), origin \(origin), dir \(ray.direction): sample t = \(t) has d = \(d) before result \(String(describing: result))")
                    break
                }
            }

            guard let tStar = result else { misses += 1; continue }

            #expect(tStar >= 0 && tStar <= maxDistance)
            let p = ray.point(at: tStar)
            #expect(isInside(map, p, tolerance: 1e-9), "\(label): hit point \(p) outside map")

            let d = gap(map, ray, tStar)
            if abs(d) < tolerance {
                hits += 1
            } else if d < 0 {
                let onBoundary = abs(abs(p.x) - halfX) < 1e-9 || abs(abs(p.z) - halfZ) < 1e-9
                #expect(tStar == 0 || onBoundary,
                        "\(label), origin \(origin): underground hit at t = \(tStar) is neither origin nor map entry")
            } else {
                Issue.record("\(label), origin \(origin), dir \(ray.direction): t* = \(tStar) is above surface, d = \(d)")
            }
        }
        return (hits, misses)
    }

    @Test(arguments: [UInt64(1), 2, 3, 42, 2026])
    func bruteForceAgreement(seed: UInt64) {
        let map = Self.randomTerrain(seed: seed, cellSize: 1.25)
        var rng = SplitMix64(seed: seed &* 7919 &+ 1)
        let (hits, misses) = Self.checkAgainstBruteForce(map: map, rng: &rng, rays: 120, maxDistance: 40, label: "seed \(seed)")

        // 测试不是空转：命中、未命中都要有足够多
        #expect(hits >= 20, "only \(hits) surface hits")
        #expect(misses >= 10, "only \(misses) misses")
    }

    /// 非正方形地图的暴力对照：宽和深不同，u/v 写反、width/depth 用错都会被抓到。
    @Test(arguments: [
        (UInt64(7), 23, 9, 1.0),
        (UInt64(8), 7, 19, 0.8),
        (UInt64(9), 31, 4, 1.5),
        (UInt64(10), 2, 13, 1.0),
    ])
    func bruteForceAgreementNonSquare(seed: UInt64, width: Int, depth: Int, cellSize: Double) {
        let map = Self.randomTerrain(seed: seed, width: width, depth: depth, cellSize: cellSize)
        var rng = SplitMix64(seed: seed &* 104729 &+ 3)
        let (hits, misses) = Self.checkAgainstBruteForce(map: map, rng: &rng, rays: 400, maxDistance: 40,
                                                         label: "\(width)×\(depth) seed \(seed)")
        // 2×13 这种窄条地图上随机射线很少落进来，门槛放低一些
        #expect(hits >= 5, "only \(hits) surface hits")
        #expect(misses >= 10, "only \(misses) misses")
    }

    // MARK: - 同一格内的短线段
    // 线段完全落在一个格子里时，u、v、u − v 三族可能一个断点都没有，t 值只剩 [t_enter, t_exit]。

    /// 格点坐标 → 世界坐标
    static func world(_ map: HeightMap, u: Double, v: Double) -> (x: Double, z: Double) {
        ((u - Double(map.width - 1) / 2) * map.cellSize, (v - Double(map.depth - 1) / 2) * map.cellSize)
    }

    /// 同一个三角形内（不跨格线、不跨对角线）：d 在整段上线性，t* = d₀ / (d₀ − d₁) · L。
    @Test func shortSegmentInsideOneTriangle() {
        let map = Self.randomTerrain(seed: 21, cellSize: 1.25)
        // cell (5, 3) 的第一个三角形 (0,0)-(1,0)-(1,1)，即局部 u − v ≥ 0 的那一半
        let a = Self.world(map, u: 5.6, v: 3.2)
        let b = Self.world(map, u: 5.9, v: 3.5)
        let ha = map.height(at: a.x, z: a.z)
        let hb = map.height(at: b.x, z: b.z)

        let start = SIMD3(a.x, ha + 0.3, a.z)
        let end = SIMD3(b.x, hb - 0.2, b.z)
        let length = (end - start).length
        let expected = 0.3 / (0.3 + 0.2) * length

        let ray = Ray(from: start, to: end)
        if let t = map.firstHit(ray, maxDistance: length) {
            #expect(abs(t - expected) < 1e-9, "t = \(t), expected \(expected)")
            #expect(abs(Self.gap(map, ray, t)) < 1e-9)
        } else {
            Issue.record("segment crossing the surface inside one triangle missed")
        }
        if let t = map.firstHit(from: start, to: end) {
            #expect(abs(t - expected) < 1e-9)
        } else {
            Issue.record("firstHit(from:to:) missed")
        }

        // 整段都在地表上方 → nil；起点就在地下 → 0
        #expect(map.firstHit(from: SIMD3(a.x, ha + 0.3, a.z), to: SIMD3(b.x, hb + 0.1, b.z)) == nil)
        #expect(map.firstHit(from: SIMD3(a.x, ha - 0.1, a.z), to: SIMD3(b.x, hb + 0.5, b.z)) == 0)
    }

    /// 同一格内但跨过对角线：只有 u − v 一族有断点。
    @Test func shortSegmentCrossingCellDiagonal() {
        var map = HeightMap(width: 3, depth: 3, cellSize: 1.0, initialValue: 0.0)
        map[1, 1] = 2
        // cell (0, 0)：三角形 0（u ≥ v）内 h = 2v，三角形 1（u ≤ v）内 h = 2u。
        // 从 (u, v) = (0.7, 0.1) 到 (0.2, 0.8)，在 u = v = 0.45 处穿过对角线（那里 h = 0.9）。
        let a = Self.world(map, u: 0.7, v: 0.1)
        let b = Self.world(map, u: 0.2, v: 0.8)

        // y = 0.35：三角形 0 内 d = 0.35 − 2v，v = 0.1 + 0.7s，交点 s = 0.075 / 0.7（仍在三角形 0 内）
        let start = SIMD3(a.x, 0.35, a.z)
        let end = SIMD3(b.x, 0.35, b.z)
        let length = (end - start).length
        let expected = (0.075 / 0.7) * length

        let ray = Ray(from: start, to: end)
        if let t = map.firstHit(ray, maxDistance: length) {
            #expect(abs(t - expected) < 1e-9, "t = \(t), expected \(expected)")
            #expect(abs(Self.gap(map, ray, t)) < 1e-9)
        } else {
            Issue.record("segment crossing the cell diagonal missed")
        }

        // y = 1：d 在对角线处最小（1 − 0.9 = 0.1），始终为正，不能误报
        let high = Ray(from: SIMD3(a.x, 1.0, a.z), to: SIMD3(b.x, 1.0, b.z))
        #expect(map.firstHit(high, maxDistance: length) == nil)

        // y = 0.85：两端都在地表上方（d = 0.65 和 d = 0.45），只有对角线附近低于地表。
        // 如果漏掉对角线断点，只看两端会得到 nil。
        let dip = Ray(from: SIMD3(a.x, 0.85, a.z), to: SIMD3(b.x, 0.85, b.z))
        if let t = map.firstHit(dip, maxDistance: length) {
            // 三角形 0 内 2v = 0.85 → v = 0.425 → s = 0.325 / 0.7
            #expect(abs(t - (0.325 / 0.7) * length) < 1e-9, "t = \(t)")
        } else {
            Issue.record("dip below the diagonal ridge missed")
        }
    }

    /// 随机短线段（长度 ≤ 0.4 格）对照暴力采样。
    @Test(arguments: [UInt64(31), 32, 33])
    func shortSegmentsAgreeWithSampling(seed: UInt64) {
        let map = Self.randomTerrain(seed: seed, width: 9, depth: 6, cellSize: 1.0)
        var rng = SplitMix64(seed: seed &+ 1000)
        var hits = 0

        for _ in 0..<300 {
            let u0 = 1 + rng.nextUnitDouble() * Double(map.width - 3)
            let v0 = 1 + rng.nextUnitDouble() * Double(map.depth - 3)
            let du = (rng.nextUnitDouble() * 2 - 1) * 0.4
            let dv = (rng.nextUnitDouble() * 2 - 1) * 0.4
            let a = Self.world(map, u: u0, v: v0)
            let b = Self.world(map, u: u0 + du, v: v0 + dv)
            let ha = map.height(at: a.x, z: a.z)
            let start = SIMD3(a.x, ha + rng.nextUnitDouble() * 0.5, a.z)
            let end = SIMD3(b.x, ha + rng.nextUnitDouble() * 2 - 1.5, b.z)
            let length = (end - start).length
            guard length > 1e-6 else { continue }

            let ray = Ray(from: start, to: end)
            let result = map.firstHit(ray, maxDistance: length)
            let limit = result ?? length
            for k in 0...512 {
                let t = length * Double(k) / 512
                guard t < limit || (result == nil && t <= limit) else { break }
                let d = Self.gap(map, ray, t)
                if d < -1e-9 {
                    Issue.record("seed \(seed): sample t = \(t) has d = \(d) before result \(String(describing: result))")
                    break
                }
            }
            if let t = result {
                hits += 1
                #expect(abs(Self.gap(map, ray, t)) < 1e-9, "seed \(seed): t* = \(t) not on surface")
            }
        }
        #expect(hits >= 30, "only \(hits) hits")
    }

    // MARK: - maxDistance = 0

    /// maxDistance = 0 时只看起点本身。
    @Test func zeroMaxDistance() {
        let map = Self.randomTerrain(seed: 4)
        let x = 1.7, z = -3.2
        let h = map.height(at: x, z: z)
        let down = SIMD3<Double>(0.3, -1, 0.2)

        // 起点在地表上方：即使方向朝下、地面就在眼前，也不命中
        #expect(map.firstHit(Ray(origin: SIMD3(x, h + 0.01, z), direction: down), maxDistance: 0) == nil)
        // 起点在地下：0
        #expect(map.firstHit(Ray(origin: SIMD3(x, h - 0.01, z), direction: down), maxDistance: 0) == 0)
        // 起点正好在格点上（u、v、u − v 都是整数，断点与 t = 0 重合）
        let (gx, gz) = map.worldCoordinate(i: 6, j: 9)
        #expect(map.firstHit(Ray(origin: SIMD3(gx, map[6, 9] + 1, gz), direction: down), maxDistance: 0) == nil)
        #expect(map.firstHit(Ray(origin: SIMD3(gx, map[6, 9] - 1, gz), direction: down), maxDistance: 0) == 0)
        // 起点在地图外（即使低于地面）：要 t > 0 才进入地图，nil
        #expect(map.firstHit(Ray(origin: SIMD3(-30, -5, 0), direction: SIMD3(1, 0, 0)), maxDistance: 0) == nil)
        // 起点在地图外、方向平行于边界：nil
        #expect(map.firstHit(Ray(origin: SIMD3(0, -5, 30), direction: SIMD3(1, 0, 0)), maxDistance: 0) == nil)
    }
}
