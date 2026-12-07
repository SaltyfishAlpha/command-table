import Testing
@testable import CommandCore

@Suite("Clearance")
struct ClearanceTests {

    static let vacuum = BallisticModel(gravity: 9.81, drag: 0)

    static func horizontalDistance(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        SIMD2(a.x - b.x, a.z - b.z).length
    }

    static func clears(_ impact: Impact?, target: SIMD3<Double>, radius: Double = 5) -> Bool {
        guard let impact else { return false }
        return horizontalDistance(impact.point, target) <= radius
    }

    static func wallMap() -> HeightMap {
        HeightMap(width: 61, depth: 5, cellSize: 10) { i, _ in i == 30 ? 40 : 0 }
    }

    static func generatedTerrain(seed: UInt64) -> HeightMap {
        TerrainGenerator(seed: seed, octaves: 4, baseFrequency: 0.1, persistence: 0.5, lacunarity: 2.0, maxHeight: 60)
            .generate(width: 40, depth: 40, cellSize: 5)
    }

    static func isInside(_ map: HeightMap, _ p: SIMD3<Double>) -> Bool {
        let halfX = Double(map.width - 1) / 2 * map.cellSize
        let halfZ = Double(map.depth - 1) / 2 * map.cellSize
        return abs(p.x) <= halfX && abs(p.z) <= halfZ
    }

    static func randomImpacts(seed: UInt64, count: Int)
        -> [(map: HeightMap, traj: Trajectory, impact: Impact)]
    {
        var rng = SplitMix64(seed: seed)
        var out: [(HeightMap, Trajectory, Impact)] = []
        for n in 0..<count {
            let map = generatedTerrain(seed: seed &+ UInt64(n % 3))
            let half = Double(map.width - 1) / 2 * map.cellSize
            let start = SIMD3((rng.nextUnitDouble() * 2 - 1) * half * 0.8,
                              65,
                              (rng.nextUnitDouble() * 2 - 1) * half * 0.8)
            let angle = rng.nextUnitDouble()
            
            let dir = SIMD3(angle * 2 - 1, 0, rng.nextUnitDouble() * 2 - 1).normalized
            let speed = 20 + rng.nextUnitDouble() * 60
            let slope = -0.3 + rng.nextUnitDouble() * 0.4
            let v = speed / (1 + slope * slope).squareRoot() * (dir + SIMD3(0, slope, 0))
            let model = BallisticModel(gravity: 9.81, drag: n % 2 == 0 ? 0 : 0.1)
            let traj = Trajectory.simulate(from: start, velocity: v, model: model, dt: 0.02, maxTime: 30, floorY: -10)
            if let impact = map.firstImpact(of: traj) {
                out.append((map, traj, impact))
            }
        }
        return out
    }

    @Test(arguments: [0.0, 0.05])
    func flatGroundBothArcsHitTarget(drag: Double) throws {
        let map = HeightMap(width: 61, depth: 61, cellSize: 10, initialValue: 0)
        let muzzle = SIMD3<Double>(-200, 0, -100)
        let target = SIMD3<Double>(150, 0, 120)
        let (low, high) = FiringSolver.solve(from: muzzle, to: target, speed: 100,
                                             model: BallisticModel(gravity: 9.81, drag: drag), dt: 0.01)

        for (name, sol) in [("low", try #require(low, "no low arc")), ("high", try #require(high, "no high arc"))] {
            let impact = try #require(map.firstImpact(of: sol.trajectory), "\(name) arc never hits the ground")
            #expect((impact.point - target).length < 0.1, "\(name) arc impact \(impact.point), target \(target)")
            #expect(Self.clears(impact, target: target))
        }
    }

    @Test func wallBlocksLowArcHighArcClears() throws {
        let map = Self.wallMap()
        let muzzle = SIMD3<Double>(-200, 0, 0)   // i = 10, j = 2
        let target = SIMD3<Double>(200, 0, 0)    // i = 50, j = 2
        #expect(map.worldCoordinate(i: 10, j: 2) == (x: -200, z: 0))
        #expect(map.worldCoordinate(i: 50, j: 2) == (x: 200, z: 0))

        let (low, high) = FiringSolver.solve(from: muzzle, to: target, speed: 100, model: Self.vacuum, dt: 0.01)
        let lowSol = try #require(low, "no low arc")
        let highSol = try #require(high, "no high arc")
        #expect(abs(lowSol.slope - 0.2044) < 1e-4)

        let lowImpact = try #require(map.firstImpact(of: lowSol.trajectory), "low arc never hits")
        #expect(abs(lowImpact.point.x - (-4.893)) < 0.01, "low arc impact x = \(lowImpact.point.x)")
        #expect(abs(lowImpact.point.y - 20.427) < 0.05, "low arc impact y = \(lowImpact.point.y)")
        #expect(abs(lowImpact.point.y - 4 * (lowImpact.point.x + 10)) < 1e-6, "impact not on the wall slope")
        #expect(abs(lowImpact.point.z) < 1e-9)
        #expect(!Self.clears(lowImpact, target: target))

        let st = highSol.trajectory.states
        let k = try #require(st.indices.dropLast().first { st[$0].position.x < 0 && st[$0 + 1].position.x >= 0 })
        let f = (0 - st[k].position.x) / (st[k + 1].position.x - st[k].position.x)
        let yOverWall = st[k].position.y + f * (st[k + 1].position.y - st[k].position.y)
        #expect(yOverWall > 488 && yOverWall < 489.5, "high arc over the wall at y = \(yOverWall)")

        let highImpact = try #require(map.firstImpact(of: highSol.trajectory), "high arc never hits")
        #expect(Self.horizontalDistance(highImpact.point, target) < 5, "high arc impact \(highImpact.point)")
        #expect(Self.clears(highImpact, target: target))
    }

    @Test(arguments: [400.0, -450.0])
    func targetOutsideMapGivesNil(targetX: Double) throws {
        let map = HeightMap(width: 61, depth: 5, cellSize: 10, initialValue: 0)
        let muzzle = SIMD3<Double>(targetX > 0 ? -200 : 100, 0, 0)
        let target = SIMD3<Double>(targetX, 0, 0)
        let (low, high) = FiringSolver.solve(from: muzzle, to: target, speed: 100, model: Self.vacuum, dt: 0.01)
        for sol in [try #require(low), try #require(high)] {
            #expect(map.firstImpact(of: sol.trajectory) == nil, "slope \(sol.slope)")
        }
    }

    @Test func shrinkingMapLosesImpact() throws {
        let muzzle = SIMD3<Double>(-20, 0, 0)
        let target = SIMD3<Double>(150, 0, 0)
        let (low, _) = FiringSolver.solve(from: muzzle, to: target, speed: 60, model: Self.vacuum, dt: 0.01)
        let traj = try #require(low).trajectory

        let big = HeightMap(width: 41, depth: 5, cellSize: 10, initialValue: 0)     // x in [−200, 200]
        let small = HeightMap(width: 11, depth: 5, cellSize: 10, initialValue: 0)   // x in [−50, 50]
        #expect(big.firstImpact(of: traj) != nil)
        #expect(small.firstImpact(of: traj) == nil)
    }

    @Test(arguments: [UInt64(1), 2, 3])
    func impactPointIsOnTheGround(seed: UInt64) {
        let cases = Self.randomImpacts(seed: seed, count: 60)
        #expect(cases.count >= 20, "only \(cases.count) impacts")
        for (map, _, impact) in cases {
            let ground = map.height(at: impact.point.x, z: impact.point.z)
            #expect(abs(impact.point.y - ground) < 1e-6, "impact \(impact.point), ground \(ground)")
            #expect(Self.isInside(map, impact.point))
        }
    }

    @Test(arguments: [UInt64(4), 5, 6])
    func noEarlierImpact(seed: UInt64) {
        let cases = Self.randomImpacts(seed: seed, count: 60)
        #expect(cases.count >= 20, "only \(cases.count) impacts")
        for (map, traj, impact) in cases {
            let st = traj.states
            for k in 0...impact.segment where Self.isInside(map, st[k].position) {
                let p = st[k].position
                #expect(p.y >= map.height(at: p.x, z: p.z) - 1e-9, "state \(k) of \(impact.segment) is underground")
            }
            for k in 0...impact.segment {
                let a = st[k].position, b = st[k + 1].position
                let end = k < impact.segment ? 1.0 : ((impact.point - a).length / (b - a).length)
                for m in 0..<16 {
                    let p = a + (end * Double(m) / 16) * (b - a)
                    guard Self.isInside(map, p) else { continue }
                    #expect(p.y >= map.height(at: p.x, z: p.z) - 1e-9, "segment \(k) at \(m)/16 is underground before the impact")
                }
            }
        }
    }

    @Test(arguments: [UInt64(7), 8])
    func impactLiesOnItsSegment(seed: UInt64) {
        let cases = Self.randomImpacts(seed: seed, count: 60)
        #expect(cases.count >= 20, "only \(cases.count) impacts")
        for (_, traj, impact) in cases {
            let a = traj.states[impact.segment].position
            let b = traj.states[impact.segment + 1].position
            let ab = b - a
            let u = (impact.point - a).dot(ab) / ab.dot(ab)
            #expect(u >= -1e-12 && u <= 1 + 1e-12, "segment \(impact.segment): u = \(u)")
            let offLine = (impact.point - (a + u * ab)).length
            #expect(offLine < 1e-9, "segment \(impact.segment): impact is \(offLine) m off the segment")
        }
    }

    @Test(arguments: [UInt64(9), 10])
    func impactTimeIsWithinSegment(seed: UInt64) {
        let cases = Self.randomImpacts(seed: seed, count: 60)
        #expect(cases.count >= 20, "only \(cases.count) impacts")
        for (_, traj, impact) in cases {
            let dt = traj.dt
            let k = Double(impact.segment)
            #expect(impact.time >= k * dt - 1e-12 && impact.time <= (k + 1) * dt + 1e-12,
                    "segment \(impact.segment): time \(impact.time)")

            let a = traj.states[impact.segment].position
            let b = traj.states[impact.segment + 1].position
            let u = (impact.point - a).length / (b - a).length
            #expect(abs(impact.time - (k + u) * dt) < 1e-9, "time \(impact.time), expected \((k + u) * dt)")
        }
    }

    @Test func zeroLengthSegmentIsSkipped() throws {
        let map = HeightMap(width: 11, depth: 11, cellSize: 1, initialValue: 0)
        let a = SIMD3<Double>(-2, 3, 0)
        let b = SIMD3<Double>(2, -1, 0)
        let still = ProjectileState(position: a, velocity: .zero)
        let traj = Trajectory(dt: 0.1, states: [still, still, ProjectileState(position: b, velocity: .zero)])

        let impact = try #require(map.firstImpact(of: traj))
        #expect(impact.segment == 1)
        #expect((impact.point - SIMD3(1, 0, 0)).length < 1e-9, "impact \(impact.point)")
        #expect(abs(impact.time - 0.1 * 1.75) < 1e-12, "time \(impact.time)")
    }
}
