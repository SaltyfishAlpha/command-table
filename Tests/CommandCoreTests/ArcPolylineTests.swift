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

    // MARK: - duration, lastIndex, position

    /// Uneven spacing so a wrong index or fraction shows up.
    static let hand = ArcPolyline(points: [SIMD3(0, 0, 0), SIMD3(1, 2, 0), SIMD3(3, 3, -1), SIMD3(4, 1, -2), SIMD3(6, 0, -2)],
                                  times: [0, 0.1, 0.25, 0.3, 0.7])

    /// Seed 42's first real shot, as autoplay fires it.
    static let seed42Shot: (line: ArcPolyline, impact: Impact, trajectory: Trajectory)? = {
        guard let s = Scenario.generate(seed: 42) else { return nil }
        for step in Autoplay.play(s) {
            for case .shotFired(_, _, let solution, let impact?) in step.events {
                return (ArcPolyline(trajectory: solution.trajectory, impact: impact), impact, solution.trajectory)
            }
        }
        return nil
    }()

    @Test func durationIsLastTime() {
        #expect(Self.hand.duration == 0.7)
    }

    @Test func positionAtSampleTimes() throws {
        let real = try #require(Self.seed42Shot).line
        for line in [Self.hand, real] {
            for k in line.times.indices {
                #expect(line.position(at: line.times[k]) == line.points[k], "k = \(k)")
            }
        }
    }

    @Test func positionAtMidpoints() {
        let line = Self.hand
        for k in 0..<(line.times.count - 1) {
            let t = (line.times[k] + line.times[k + 1]) / 2
            let expected = (line.points[k] + line.points[k + 1]) / 2
            let error = line.position(at: t) - expected
            #expect((error * error).sum().squareRoot() < 1e-5, "k = \(k): off by \(error)")
        }
    }

    @Test func clampsOutsideRange() {
        let line = Self.hand
        #expect(line.position(at: -1) == line.points[0])
        #expect(line.position(at: line.duration + 1) == line.points.last)
        #expect(line.lastIndex(atOrBefore: -1) == 0)
        #expect(line.lastIndex(atOrBefore: line.duration + 1) == line.times.count - 1)
    }

    @Test func lastIndexBoundaries() throws {
        let real = try #require(Self.seed42Shot).line
        for line in [Self.hand, real] {
            for k in line.times.indices {
                #expect(line.lastIndex(atOrBefore: line.times[k]) == k, "at times[\(k)]")
                if k + 1 < line.times.count {
                    #expect(line.lastIndex(atOrBefore: line.times[k].nextUp) == k, "just after times[\(k)]")
                    #expect(line.lastIndex(atOrBefore: line.times[k + 1].nextDown) == k, "just before times[\(k + 1)]")
                }
            }
        }
    }

    @Test func singlePointPolyline() {
        let p = SIMD3<Float>(4, 5, 6)
        let line = ArcPolyline(points: [p], times: [0])
        #expect(line.duration == 0)
        for t: Float in [-3, 0, 0.5, 100] {
            #expect(line.position(at: t) == p, "t = \(t)")
            #expect(line.lastIndex(atOrBefore: t) == 0, "t = \(t)")
        }
    }

    @Test func endsAtImpact() throws {
        let (line, impact, _) = try #require(Self.seed42Shot)
        #expect(line.duration == Float(impact.time))
        #expect(line.position(at: line.duration) == SIMD3<Float>(impact.point))
    }

    @Test func positionIsContinuous() throws {
        let (line, impact, trajectory) = try #require(Self.seed42Shot)
        let flown = trajectory.states[0...impact.segment + 1]
        let maxSpeed = Float(flown.map { ($0.velocity * $0.velocity).sum().squareRoot() }.max()!)
        let step: Float = 0.01
        var previous = line.position(at: 0), t: Float = 0, steps = 0
        while t < line.duration {
            t = Swift.min(t + step, line.duration)
            let p = line.position(at: t), d = p - previous
            #expect((d * d).sum().squareRoot() < maxSpeed * step * 1.01, "jump at t = \(t)")
            previous = p
            steps += 1
        }
        #expect(steps > 10)
    }

    // MARK: - properties every polyline keeps

    /// Checks the properties documented on ArcPolyline against the trajectory it came from.
    static func checkProperties(_ line: ArcPolyline, _ traj: Trajectory, _ impact: Impact?, stride: Int,
                                _ label: String, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(line.points.count == line.times.count && line.times.count >= 1, "\(label): counts", sourceLocation: sourceLocation)
        #expect(line.times.first == 0, "\(label): times[0]", sourceLocation: sourceLocation)
        #expect(strictlyIncreasing(line.times), "\(label): times not strictly increasing", sourceLocation: sourceLocation)
        let end = impact.map { SIMD3<Float>($0.point) } ?? SIMD3<Float>(traj.states.last!.position)
        let endTime = impact.map { Float($0.time) } ?? Float(Double(traj.states.count - 1) * traj.dt)
        #expect(line.points.last == end, "\(label): last point", sourceLocation: sourceLocation)
        #expect(line.duration == endTime, "\(label): duration", sourceLocation: sourceLocation)
        // Same space and time units as the trajectory: every sample before the end is state k·stride at k·stride·dt.
        for k in 0..<(line.points.count - 1) {
            #expect(line.points[k] == SIMD3<Float>(traj.states[k * stride].position), "\(label): point \(k)",
                    sourceLocation: sourceLocation)
            #expect(line.times[k] == Float(Double(k * stride) * traj.dt), "\(label): time \(k)",
                    sourceLocation: sourceLocation)
        }
    }

    @Test(arguments: [1, 5, 7])
    func propertiesHoldForEveryArcOfGeneratedScenarios(stride: Int) {
        var checked = 0
        for (seed, s) in ScenarioTests.generated {
            guard let s else { continue }
            // Starts at the muzzle, in surfacePoint's space.
            let muzzle = SIMD3<Float>(s.map.surfacePoint(at: s.gun, height: s.config.muzzleHeight))
            for id in s.targets.indices {
                let plan = Rules.plan(target: id, in: s)
                for (name, arc) in [("low", plan.low), ("high", plan.high)] {
                    guard let arc else { continue }
                    let line = ArcPolyline(trajectory: arc.solution.trajectory, impact: arc.impact, stride: stride)
                    let label = "seed \(seed) target \(id) \(name)"
                    Self.checkProperties(line, arc.solution.trajectory, arc.impact, stride: stride, label)
                    #expect(line.points.first == muzzle, "\(label): not at the muzzle")
                    checked += 1
                }
            }
        }
        #expect(checked >= 30, "only \(checked) arcs")
    }

    @Test(arguments: [1, 5, 7])
    func propertiesHoldWithoutImpact(stride: Int) {
        for count in [1, 2, 5, 6, 13] {
            let traj = Self.level(count: count)
            #expect(Self.map.firstImpact(of: traj) == nil)
            Self.checkProperties(ArcPolyline(trajectory: traj, impact: nil, stride: stride), traj, nil,
                                 stride: stride, "\(count) states")
        }
    }
}
