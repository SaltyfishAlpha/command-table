import Testing
@testable import CommandCore

@Suite("Scenario")
struct ScenarioTests {
    static let generated: [(seed: UInt64, scenario: Scenario?)] = (0..<10).map { ($0, Scenario.generate(seed: $0)) }

    @Test func deterministic() {
        let a = Scenario.generate(seed: 42)
        let b = Scenario.generate(seed: 42)
        #expect(a != nil)
        #expect(a == b)
    }

    @Test func differentSeedsDiffer() throws {
        let one = try #require(Self.generated[1].scenario)
        let two = try #require(Self.generated[2].scenario)
        #expect(one != two)
        #expect(one.gun != two.gun || one.observerStart != two.observerStart || one.targets != two.targets)
    }

    @Test func mostSeedsGenerate() {
        let failed = Self.generated.filter { $0.scenario == nil }.map(\.seed)
        #expect(failed.count <= 2, "seeds that failed: \(failed)")
    }

    @Test func constraintsHold() {
        for (seed, s) in Self.generated {
            guard let s else { continue }
            let c = s.config
            #expect(s.seed == seed && s.config == .standard)
            #expect(s.targets.count == c.targetCount, "seed \(seed)")

            #expect(s.gun.i < c.size / 4 && (0..<c.size).contains(s.gun.j), "seed \(seed): gun \(s.gun)")
            let off = s.observerStart - s.gun
            #expect(Swift.max(abs(off.i), abs(off.j)) <= 3 && s.observerStart != s.gun,
                    "seed \(seed): observer \(s.observerStart), gun \(s.gun)")
            #expect((0..<c.size).contains(s.observerStart.i) && (0..<c.size).contains(s.observerStart.j))

            for (id, t) in s.targets.enumerated() {
                #expect(t.i >= c.size / 2 && t.i < c.size && (0..<c.size).contains(t.j), "seed \(seed): target \(t)")
                // a
                let (gx, gz) = s.map.worldCoordinate(i: s.gun.i, j: s.gun.j)
                let (tx, tz) = s.map.worldCoordinate(i: t.i, j: t.j)
                let d = ((tx - gx) * (tx - gx) + (tz - gz) * (tz - gz)).squareRoot()
                #expect(d >= c.minTargetDistance, "seed \(seed): target \(id) only \(d) m from gun")
                // b
                for other in s.targets[..<id] {
                    #expect(Swift.max(abs(t.i - other.i), abs(t.j - other.j)) >= c.minTargetSpacing,
                            "seed \(seed): targets \(other) and \(t) too close")
                }
                // c
                #expect(!Viewshed.hasLineOfSight(on: s.map, from: s.observerStart, eyeHeight: c.eyeHeight,
                                                 to: t, targetHeight: c.targetHeight),
                        "seed \(seed): target \(id) visible at start")
                // d
                #expect(Rules.plan(target: id, in: s).hasClearArc, "seed \(seed): target \(id) has no clear arc")
            }
        }
    }

    @Test func aimPointAndMuzzle() throws {
        let s = try #require(Self.generated.lazy.compactMap(\.scenario).first)
        #expect(s.muzzle == s.map.surfacePoint(at: s.gun, height: s.config.muzzleHeight))
        for id in s.targets.indices {
            #expect(s.aimPoint(of: id) == s.map.surfacePoint(at: s.targets[id], height: 0))
        }
    }

    @Test(arguments: [0, 1, 42, UInt64.max])
    func placementStreamIsIndependentOfTerrain(seed: UInt64) {
        var terrain = SplitMix64(seed: seed)
        var placement = SplitMix64(seed: SplitMix64.mix(seed ^ Scenario.placementSalt))
        #expect(terrain.next() != placement.next())
    }

    @Test func chebyshevDistance() {
        #expect((GridPoint(i: 5, j: 1) - GridPoint(i: 2, j: 3)).distanceChebyshev == 3)
        #expect((GridPoint(i: 1, j: 1) - GridPoint(i: 2, j: 2)).distanceChebyshev == 1)
        #expect((GridPoint(i: 4, j: 4) - GridPoint(i: 4, j: 4)).distanceChebyshev == 0)
    }

    @Test func impossibleConfigGivesNil() {
        var c = GameConfig()
        c.minTargetDistance = 10_000
        #expect(Scenario.generate(seed: 0, config: c) == nil)
    }
}
