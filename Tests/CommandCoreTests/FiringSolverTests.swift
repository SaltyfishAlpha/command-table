import Testing
@testable import CommandCore

@Suite("FiringSolver")
struct FiringSolverTests {

    static let vacuum = BallisticModel(gravity: 9.81, drag: 0)
    static let drag = BallisticModel(gravity: 9.81, drag: 0.05)

    static let muzzle = SIMD3<Double>(10, 5, -20)
    static let target = muzzle + SIMD3<Double>(240, 0, 320)

    static func solveReference() -> (low: FiringSolution?, high: FiringSolution?) {
        FiringSolver.solve(from: muzzle, to: target, speed: 100, model: vacuum, dt: 0.01)
    }

    static func crossing(_ traj: Trajectory, muzzle: SIMD3<Double>, heading: SIMD3<Double>, distance: Double)
        -> (position: SIMD3<Double>, velocity: SIMD3<Double>)?
    {
        let st = traj.states
        guard st.count >= 2 else { return nil }
        for k in 0..<(st.count - 1) {
            let u0 = (st[k].position - muzzle).dot(heading)
            let u1 = (st[k + 1].position - muzzle).dot(heading)
            if u0 < distance && distance <= u1 {
                let f = (distance - u0) / (u1 - u0)
                return (st[k].position + f * (st[k + 1].position - st[k].position),
                        st[k].velocity + f * (st[k + 1].velocity - st[k].velocity))
            }
        }
        return nil
    }

    static func hit(_ sol: FiringSolution, muzzle: SIMD3<Double>, target: SIMD3<Double>)
        -> (position: SIMD3<Double>, velocity: SIMD3<Double>)?
    {
        let h = SIMD3(target.x - muzzle.x, 0, target.z - muzzle.z)
        return crossing(sol.trajectory, muzzle: muzzle, heading: h / h.length, distance: h.length)
    }

    static func range(_ traj: Trajectory, muzzle: SIMD3<Double>, heading: SIMD3<Double>) -> Double? {
        let st = traj.states
        for k in 0..<(st.count - 1) where st[k].position.y >= muzzle.y && st[k + 1].position.y < muzzle.y {
            let f = (st[k].position.y - muzzle.y) / (st[k].position.y - st[k + 1].position.y)
            return (st[k].position + f * (st[k + 1].position - st[k].position) - muzzle).dot(heading)
        }
        return nil
    }

    static func apex(_ traj: Trajectory) -> Double {
        traj.states.map(\.position.y).max()!
    }

    @Test func analyticFormulaMatchesBriefConstants() {
        let v = 100.0, g = 9.81, r = 400.0
        let root = (v * v * v * v - g * g * r * r).squareRoot()
        #expect(abs((v * v - root) / (g * r) - 0.2043968585) < 1e-10)
        #expect(abs((v * v + root) / (g * r) - 4.8924431008) < 1e-10)
    }

    @Test func vacuumSlopesMatchFormula() throws {
        let (low, high) = Self.solveReference()
        let lowSlope = try #require(low?.slope, "no low arc")
        let highSlope = try #require(high?.slope, "no high arc")
        #expect(abs(lowSlope - 0.2043968585) < 1e-4, "low slope \(lowSlope)")
        #expect(abs(highSlope - 4.8924431008) < 1e-4, "high slope \(highSlope)")
    }

    @Test func slopeProductIsOne() throws {
        let (low, high) = Self.solveReference()
        let lowSlope = try #require(low?.slope, "no low arc")
        let highSlope = try #require(high?.slope, "no high arc")
        #expect(abs(lowSlope * highSlope - 1) < 1e-3, "product \(lowSlope * highSlope)")
    }

    @Test func apexHeights() throws {
        let (low, high) = Self.solveReference()
        let lowSol = try #require(low, "no low arc")
        let highSol = try #require(high, "no high arc")

        let lowApex = Self.apex(lowSol.trajectory) - Self.muzzle.y
        let highApex = Self.apex(highSol.trajectory) - Self.muzzle.y
        #expect(abs(lowApex - 400 * 0.2043968585 / 4) < 0.05, "low apex \(lowApex)")
        #expect(abs(highApex - 400 * 4.8924431008 / 4) < 0.05, "high apex \(highApex)")
        #expect(abs(lowApex - 20.44) < 0.01 && abs(highApex - 489.24) < 0.05)
    }

    @Test func solutionFieldsAreConsistent() throws {
        let (low, high) = Self.solveReference()
        for sol in [try #require(low), try #require(high)] {
            #expect(abs(sol.launchVelocity.length - 100) < 1e-10)
            #expect(sol.trajectory.dt == 0.01)
            #expect(sol.trajectory.states.first == ProjectileState(position: Self.muzzle, velocity: sol.launchVelocity))
            let h = SIMD3(sol.launchVelocity.x, 0, sol.launchVelocity.z)
            #expect(abs(sol.launchVelocity.y / h.length - sol.slope) < 1e-9)
        }
    }

    @Test(arguments: [[-200.0, 30.0, 350.0], [300.0, 30.0, 0.0]])
    func dragForwardCheck(offset: [Double]) throws {
        let muzzle = SIMD3<Double>(0, 12, 0)
        let target = muzzle + SIMD3(offset[0], offset[1], offset[2])
        let (low, high) = FiringSolver.solve(from: muzzle, to: target, speed: 100, model: Self.drag, dt: 0.01)
        let lowSol = try #require(low, "no low arc for \(offset)")
        let highSol = try #require(high, "no high arc for \(offset)")
        #expect(lowSol.slope < highSol.slope, "low \(lowSol.slope), high \(highSol.slope)")

        for (name, sol) in [("low", lowSol), ("high", highSol)] {
            let p = try #require(Self.hit(sol, muzzle: muzzle, target: target), "\(name): trajectory never reaches D")
            #expect((p.position - target).length < 0.05,
                    "\(name) arc at D: \(p.position), target \(target), miss \((p.position - target).length)")
            #expect(p.velocity.y < 0, "\(name) arc should hit while descending, v.y = \(p.velocity.y)")
        }
    }

    @Test(arguments: [[150.0, 30.0, -150.0], [-100.0, 60.0, 50.0]])
    func lowArcHitsOnAscent(offset: [Double]) throws {
        let muzzle = SIMD3<Double>(0, 12, 0)
        let target = muzzle + SIMD3(offset[0], offset[1], offset[2])
        let (low, high) = FiringSolver.solve(from: muzzle, to: target, speed: 100, model: Self.drag, dt: 0.01)
        let lowSol = try #require(low, "no low arc for \(offset)")
        let highSol = try #require(high, "no high arc for \(offset)")

        let pLow = try #require(Self.hit(lowSol, muzzle: muzzle, target: target), "low: trajectory never reaches D")
        let pHigh = try #require(Self.hit(highSol, muzzle: muzzle, target: target), "high: trajectory never reaches D")
        #expect((pLow.position - target).length < 0.05, "low arc at D: \(pLow.position), target \(target)")
        #expect((pHigh.position - target).length < 0.05, "high arc at D: \(pHigh.position), target \(target)")
        #expect(pLow.velocity.y > 0, "low arc should still be rising at the target, v.y = \(pLow.velocity.y)")
        #expect(pHigh.velocity.y < 0, "high arc should be falling at the target, v.y = \(pHigh.velocity.y)")
    }

    @Test func beyondMaxRangeIsUnreachable() {
        let (low, high) = FiringSolver.solve(from: .zero, to: SIMD3(0, 0, 1100), speed: 100, model: Self.vacuum, dt: 0.01)
        #expect(low == nil)
        #expect(high == nil)
    }

    @Test func aboveMaxHeightIsUnreachable() {
        let (low, high) = FiringSolver.solve(from: .zero, to: SIMD3(100, 600, 0), speed: 100, model: Self.vacuum, dt: 0.01)
        #expect(low == nil)
        #expect(high == nil)
    }

    @Test(arguments: [0.0, 0.01, 0.05, 0.2])
    func dragShortensRangeAndLowersOptimum(k: Double) {
        let model = BallisticModel(gravity: 9.81, drag: k)
        let problem = FiringProblem(muzzle: .zero, target: SIMD3(0, 0, 1), speed: 100, model: model, dt: 0.01)
        func range(_ s: Double) -> Double {
            let traj = Trajectory.simulate(from: .zero, velocity: problem.launchVelocity(slope: s), model: model,
                                           dt: 0.01, maxTime: 100, floorY: -1)
            return Self.range(traj, muzzle: .zero, heading: problem.heading) ?? -.infinity
        }
        let sStar = Search.goldenSectionMax(lo: 0, hi: FiringSolver.maxSlope, iterations: 80, range)
        let maxRange = range(sStar)
        let vacuumMax = 100.0 * 100.0 / 9.81

        if k == 0 {
            #expect(abs(sStar - 1) < 1e-3, "vacuum s* = \(sStar)")
            #expect(abs(maxRange - vacuumMax) < 0.05, "vacuum max range \(maxRange)")
        } else {
            #expect(sStar < 1, "k \(k): s* = \(sStar)")
            #expect(maxRange < vacuumMax - 1, "k \(k): max range \(maxRange) vs vacuum \(vacuumMax)")
        }
    }

    @Test func dragMakesVacuumReachableTargetUnreachable() {
        let target = SIMD3<Double>(600, 0, 800)
        let vac = FiringSolver.solve(from: .zero, to: target, speed: 100, model: Self.vacuum, dt: 0.01)
        let drg = FiringSolver.solve(from: .zero, to: target, speed: 100, model: Self.drag, dt: 0.01)
        #expect(vac.low != nil && vac.high != nil)
        #expect(drg.low == nil && drg.high == nil)
    }

    @Test(arguments: [[100.0, 0.0, 100.0], [100.0, 30.0, 100.0], [-300.0, -20.0, 250.0], [0.0, 50.0, 600.0]])
    func verticalMissIsUnimodal(offset: [Double]) {
        let problem = FiringProblem(muzzle: .zero, target: SIMD3(offset[0], offset[1], offset[2]), speed: 100,
                                    model: Self.drag, dt: 0.01)
        let n = 200
        let values = (0..<n).map { i -> Double in
            let s = FiringSolver.maxSlope * Double(i) / Double(n - 1)
            return problem.verticalMiss(slope: s) ?? -.infinity
        }

        var descending = false
        var turns = 0
        for i in 1..<n {
            if values[i] < values[i - 1], !descending {
                descending = true
                turns += 1
            } else if values[i] > values[i - 1], descending {
                Issue.record("vertical miss rises again at i = \(i): \(values[i - 1]) → \(values[i])")
                turns += 1
            }
        }
        #expect(turns <= 1, "\(turns) turns")
        #expect(turns == 1, "vertical miss never decreases; the scan does not cover the peak")
        #expect(values.contains { $0.isFinite }, "every height is nil")
    }

    @Test func solveIsDeterministic() {
        let muzzle = SIMD3<Double>(3, 20, -4)
        let target = SIMD3<Double>(-250, 45, 310)
        let a = FiringSolver.solve(from: muzzle, to: target, speed: 100, model: Self.drag, dt: 0.01)
        let b = FiringSolver.solve(from: muzzle, to: target, speed: 100, model: Self.drag, dt: 0.01)
        #expect(a.low != nil && a.high != nil, "test target should have both arcs")
        #expect(a.low == b.low)
        #expect(a.high == b.high)
        if let la = a.low, let lb = b.low { #expect(la.slope.bitPattern == lb.slope.bitPattern) }
        if let ha = a.high, let hb = b.high { #expect(ha.slope.bitPattern == hb.slope.bitPattern) }
    }
}
