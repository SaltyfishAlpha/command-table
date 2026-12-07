import Testing
@testable import CommandCore

@Suite("ArcPolyline")
struct ArcPolylineTests {
    static let map = HeightMap(width: 30, depth: 7, cellSize: 10, initialValue: 0)
    static let muzzle = map.surfacePoint(at: GridPoint(i: 3, j: 3), height: 2)

    static let shot: (traj: Trajectory, impact: Impact) = {
        let traj = Trajectory.simulate(from: muzzle, velocity: SIMD3(30, 15, 0), model: BallisticModel(),
                                       dt: 0.01, maxTime: 30, floorY: -1)
        return (traj, map.firstImpact(of: traj)!)
    }()

    static func level(count: Int, dt: Double = 0.1) -> Trajectory {
        Trajectory(dt: dt, states: (0..<count).map {
            ProjectileState(position: SIMD3(Double($0), 50, 0), velocity: SIMD3(10, 0, 0))
        })
    }

    static func strictlyIncreasing(_ t: [Float]) -> Bool { zip(t, t.dropFirst()).allSatisfy { $0 < $1 } }

    @Test func firstPointIsMuzzleAtTimeZero() {
        let line = ArcPolyline(trajectory: Self.shot.traj, impact: Self.shot.impact)
        #expect(line.points.first == SIMD3<Float>(Self.muzzle))
        #expect(line.times.first == 0)
    }

    @Test func lastPointIsImpact() {
        let (traj, impact) = Self.shot
        let line = ArcPolyline(trajectory: traj, impact: impact)
        #expect(line.points.last == SIMD3<Float>(impact.point))
        #expect(line.times.last == Float(impact.time))
        #expect(line.points.count == line.times.count)
    }

    @Test(arguments: [1, 2, 5, 7, 50])
    func timesStrictlyIncreasingAndCountMatches(stride: Int) {
        let (traj, impact) = Self.shot
        let line = ArcPolyline(trajectory: traj, impact: impact, stride: stride)
        #expect(Self.strictlyIncreasing(line.times), "stride \(stride): \(line.times)")
        let n = impact.segment / stride + 1
        #expect(line.points.count == n + 1, "stride \(stride): segment \(impact.segment)")
    }

    @Test func noImpactLastIsFinalState() {
        let traj = Self.level(count: 13)
        let line = ArcPolyline(trajectory: traj, impact: nil, stride: 5)
        #expect(line.points.count == 12 / 5 + 1 + 1)
        #expect(line.points.last == SIMD3<Float>(traj.states.last!.position))
        #expect(line.times.last == Float(12 * 0.1))
        #expect(Self.strictlyIncreasing(line.times))
    }

    @Test func noImpactOnStrideMultipleReplaces() {
        let traj = Self.level(count: 11)
        #expect(Self.map.firstImpact(of: traj) == nil)
        let line = ArcPolyline(trajectory: traj, impact: nil, stride: 5)
        #expect(line.points.count == 10 / 5 + 1)
        #expect(line.times == [0, Float(5 * 0.1), Float(10 * 0.1)])
        #expect(line.points.last == SIMD3<Float>(traj.states[10].position))
    }

    @Test func impactAtStartGivesSinglePoint() throws {
        let start = SIMD3<Double>(0, -0.5, 0)
        let traj = Trajectory.simulate(from: start, velocity: SIMD3(20, 5, 0), model: BallisticModel(),
                                       dt: 0.01, maxTime: 2, floorY: -10)
        let impact = try #require(Self.map.firstImpact(of: traj))
        #expect(impact.segment == 0 && impact.time == 0)

        let line = ArcPolyline(trajectory: traj, impact: impact)
        #expect(line.times == [0])
        #expect(line.points == [SIMD3<Float>(impact.point)])
    }

    @Test func strideOneMatchesStates() {
        let (traj, impact) = Self.shot
        let line = ArcPolyline(trajectory: traj, impact: impact, stride: 1)
        #expect(line.points.count == impact.segment + 2)
        for k in 0...impact.segment {
            #expect(line.points[k] == SIMD3<Float>(traj.states[k].position), "k = \(k)")
            #expect(line.times[k] == Float(Double(k) * traj.dt), "k = \(k)")
        }
    }
}
