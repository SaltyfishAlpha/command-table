import Foundation   // 只在测试里用 exp 算解析解；核心代码不依赖 Foundation
import Testing
@testable import CommandCore

@Suite("Trajectory")
struct TrajectoryTests {

    static func distance(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        let d = a - b
        return (d * d).sum().squareRoot()
    }

    ///   v_T = wind + (0, −g/k, 0)
    ///   v(t) = v_T + (v₀ − v_T)·e^(−kt)
    ///   p(t) = p₀ + v_T·t + (v₀ − v_T)·(1 − e^(−kt)) / k
    static func analyticDrag(p0: SIMD3<Double>, v0: SIMD3<Double>, model: BallisticModel, t: Double)
        -> (position: SIMD3<Double>, velocity: SIMD3<Double>)
    {
        let k = model.drag
        let vT = model.wind + SIMD3(0, -model.gravity / k, 0)
        let e = exp(-k * t)
        let v = vT + (v0 - vT) * e
        let p = p0 + vT * t + (v0 - vT) * ((1 - e) / k)
        return (p, v)
    }

    /// g = 9.81，k = 0.5，v₀ = +10，p₀ = 0，dt = 0.1
    /// a(v) = −9.81 − 0.5·v
    ///   1: 10            : −14.81
    ///   2: 9.2595        : −14.43975
    ///   3: 9.2780125     : −14.44900625
    ///   4: 8.555099375   : −14.0875496875
    /// v₁ = 8.5554156302，p₁ = 0.9271687396
    @Test func handWorkedSingleStep() {
        let model = BallisticModel(gravity: 9.81, drag: 0.5, wind: .zero)
        let s0 = ProjectileState(position: .zero, velocity: SIMD3(0, 10, 0))
        let s1 = model.step(s0, dt: 0.1)

        let a1 = -14.81, a2 = -14.43975, a3 = -14.44900625, a4 = -14.0875496875
        let expectedV = 10 + 0.1 / 6 * (a1 + 2 * a2 + 2 * a3 + a4)
        let expectedP = 0.1 / 6 * (10 + 2 * 9.2595 + 2 * 9.2780125 + 8.555099375)
        #expect(abs(expectedV - 8.5554156302) < 1e-10)
        #expect(abs(expectedP - 0.9271687396) < 1e-10)

        #expect(abs(s1.velocity.y - expectedV) < 1e-12, "v₁ = \(s1.velocity.y), expected \(expectedV)")
        #expect(abs(s1.position.y - expectedP) < 1e-12, "p₁ = \(s1.position.y), expected \(expectedP)")
        
        #expect(s1.velocity.x == 0 && s1.velocity.z == 0)
        #expect(s1.position.x == 0 && s1.position.z == 0)
    }

    @Test func handWorkedStageAccelerations() {
        let model = BallisticModel(gravity: 9.81, drag: 0.5, wind: .zero)
        let stages: [(v: Double, a: Double)] = [
            (10, -14.81), (9.2595, -14.43975), (9.2780125, -14.44900625), (8.555099375, -14.0875496875),
        ]
        for (v, a) in stages {
            let acc = model.acceleration(velocity: SIMD3(0, v, 0))
            #expect(abs(acc.y - a) < 1e-12, "a(\(v)) = \(acc.y), expected \(a)")
        }
    }

    @Test func noDragMatchesParabola() {
        let model = BallisticModel(gravity: 9.81, drag: 0, wind: SIMD3(5, 0, -3))
        let p0 = SIMD3<Double>(1, 2, 3)
        let v0 = SIMD3<Double>(30, 40, -10)
        let dt = 0.01
        let traj = Trajectory.simulate(from: p0, velocity: v0, model: model, dt: dt, maxTime: 10, floorY: -1e9)

        #expect(traj.dt == dt)
        #expect(traj.states.count > 100)
        let g = SIMD3<Double>(0, -9.81, 0)
        for (n, s) in traj.states.enumerated() {
            let t = Double(n) * dt
            let p = p0 + v0 * t + 0.5 * g * t * t
            let v = v0 + g * t
            #expect(Self.distance(s.position, p) < 1e-9, "n = \(n): position \(s.position), expected \(p)")
            #expect(Self.distance(s.velocity, v) < 1e-9, "n = \(n): velocity \(s.velocity), expected \(v)")
        }
    }

    /// k = 0.05、dt = 0.01
    @Test func dragMatchesExponentialSolution() {
        let model = BallisticModel(gravity: 9.81, drag: 0.05, wind: SIMD3(3, 0, -2))
        let p0 = SIMD3<Double>(0, 5, 0)
        let v0 = SIMD3<Double>(50, 60, 10)
        let dt = 0.01
        let traj = Trajectory.simulate(from: p0, velocity: v0, model: model, dt: dt, maxTime: 20, floorY: -1e9)

        #expect(traj.states.count > 100)
        for (n, s) in traj.states.enumerated() {
            let exact = Self.analyticDrag(p0: p0, v0: v0, model: model, t: Double(n) * dt)
            #expect(Self.distance(s.position, exact.position) < 1e-6, "n = \(n): position \(s.position) vs \(exact.position)")
            #expect(Self.distance(s.velocity, exact.velocity) < 1e-6, "n = \(n): velocity \(s.velocity) vs \(exact.velocity)")
        }
    }

    /// v_T = wind + (0, −g/k, 0)
    @Test func velocityApproachesTerminalVelocity() {
        let model = BallisticModel(gravity: 9.81, drag: 2.0, wind: SIMD3(4, 0, 1))
        let traj = Trajectory.simulate(from: SIMD3(0, 1e6, 0), velocity: SIMD3(-20, 30, 0), model: model,
                            dt: 0.01, maxTime: 20, floorY: -1e9)
        let vT = model.wind + SIMD3(0, -9.81 / 2.0, 0)
        // e^(−2·20) ≈ 4e-18
        #expect(Self.distance(traj.states.last!.velocity, vT) < 1e-9)
    }

    @Test func rk4IsFourthOrder() {
        let model = BallisticModel(gravity: 9.81, drag: 0.8, wind: SIMD3(3, 0, -2))
        let p0 = SIMD3<Double>.zero
        let v0 = SIMD3<Double>(20, 30, 5)
        let endTime = 4.0
        let exact = Self.analyticDrag(p0: p0, v0: v0, model: model, t: endTime)

        func endError(dt: Double) -> Double {
            let traj = Trajectory.simulate(from: p0, velocity: v0, model: model, dt: dt, maxTime: endTime, floorY: -1e9)
            let n = Int((endTime / dt).rounded())
            guard n < traj.states.count else {
                Issue.record("dt = \(dt): trajectory has \(traj.states.count) points, needs index \(n)")
                return .nan
            }
            return Self.distance(traj.states[n].position, exact.position)
        }

        let errors = [0.2, 0.1, 0.05].map(endError)
        for k in 0..<(errors.count - 1) {
            let ratio = errors[k] / errors[k + 1]
            #expect(ratio > 12 && ratio < 20, "errors \(errors): ratio \(ratio) at step \(k)")
        }
    }

    @Test func energyIsConservedWithoutDrag() {
        let g = 9.81
        let model = BallisticModel(gravity: g, drag: 0)
        let traj = Trajectory.simulate(from: SIMD3(0, 10, 0), velocity: SIMD3(25, 35, -15), model: model,
                            dt: 0.01, maxTime: 10, floorY: -1e9)

        func energy(_ s: ProjectileState) -> Double {
            0.5 * (s.velocity * s.velocity).sum() + g * s.position.y
        }
        #expect(traj.states.count > 100)
        let e0 = energy(traj.states[0])
        for (n, s) in traj.states.enumerated() {
            #expect(abs(energy(s) - e0) < 1e-9, "n = \(n): energy \(energy(s)), initial \(e0)")
        }
    }

    @Test(arguments: [0.0, 0.05, 0.5])
    func stopsRightAfterCrossingFloor(drag: Double) {
        let model = BallisticModel(gravity: 9.81, drag: drag, wind: SIMD3(2, 0, 0))
        let floorY = 3.0
        let traj = Trajectory.simulate(from: SIMD3(0, 3, 0), velocity: SIMD3(15, 25, 0), model: model,
                            dt: 0.01, maxTime: 100, floorY: floorY)

        let states = traj.states
        #expect(states.count >= 2)
        guard states.count >= 2 else { return }
        #expect(states.last!.position.y < floorY, "last point y = \(states.last!.position.y)")
        #expect(states[states.count - 2].position.y >= floorY, "second-to-last y = \(states[states.count - 2].position.y)")
        for (n, s) in states.dropLast().enumerated() {
            #expect(s.position.y >= floorY, "n = \(n) is below the floor before the end")
        }
        
        #expect(Double(states.count - 1) * traj.dt < 100)
    }

    @Test func firstStateIsInitialState() {
        let p0 = SIMD3<Double>(1, 2, 3)
        let v0 = SIMD3<Double>(4, 5, 6)
        let traj = Trajectory.simulate(from: p0, velocity: v0, model: BallisticModel(), dt: 0.01, maxTime: 1, floorY: -1e9)
        #expect(traj.states.first == ProjectileState(position: p0, velocity: v0))
    }

    /// maxTime / dt：
    ///   1 / 0.01 = 100.0、0.9 / 0.3 = 3.0 
    ///   0.7 / 0.1 = 6.999999999999999 
    ///   2.1 / 0.7 = 3.0000000000000004
    @Test(arguments: [(1.0, 0.01, 101), (0.9, 0.3, 4), (0.7, 0.1, 8), (2.1, 0.7, 4)])
    func exactStateCount(maxTime: Double, dt: Double, expectedCount: Int) {
        let traj = Trajectory.simulate(from: SIMD3(0, 100, 0), velocity: SIMD3(1, 0, 0), model: BallisticModel(),
                                       dt: dt, maxTime: maxTime, floorY: -1e9)
        #expect(traj.states.count == expectedCount, "maxTime \(maxTime), dt \(dt): \(traj.states.count) states")
        #expect(abs(Double(traj.states.count - 1) * dt - maxTime) < 1e-12)
    }
}
