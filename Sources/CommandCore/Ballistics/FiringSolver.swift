struct FiringProblem {
    let muzzle, target: SIMD3<Double>
    let speed: Double
    let model: BallisticModel
    let dt: Double

    let heading: SIMD3<Double>
    let distance: Double
    let maxSteps: Int

    init(muzzle: SIMD3<Double>, target: SIMD3<Double>, speed: Double, model: BallisticModel, dt: Double) {
        precondition(speed > 0 && dt > 0 &&
            all(muzzle - muzzle .== 0) && all(target - target .== 0) && speed.isFinite && dt.isFinite
        , "all values must be finite, speed and dt must be positive")

        self.muzzle = muzzle
        self.target = target
        self.speed = speed
        self.model = model
        self.dt = dt
        
        let h = SIMD3<Double>(target.x - muzzle.x, 0, target.z - muzzle.z)
        self.distance = h.length

        precondition(distance > 0, "muzzle and target must not the same")

        self.heading = h / distance

        let maxTime = distance * (1 + FiringSolver.maxSlope * FiringSolver.maxSlope).squareRoot() / speed + 10
        self.maxSteps = Int((maxTime / dt).rounded(.up))
    }

    func launchVelocity(slope: Double) -> SIMD3<Double> {
        speed / (1 + slope * slope).squareRoot() * (heading + slope * SIMD3<Double>(0, 1, 0))
    }

    func trajectory(slope: Double) -> Trajectory {
        return Trajectory.simulate(
            from: muzzle, velocity: launchVelocity(slope: slope), 
            model: model, dt: dt, maxTime: Double(maxSteps) * dt, 
            floorY: Swift.min(muzzle.y, target.y) - 1)
    }
    
    func heightAtDistance(slope: Double) -> Double? {
        var prev = ProjectileState(position: muzzle, velocity: launchVelocity(slope: slope))
        var uPrev: Double = 0

        for _ in 0..<maxSteps {
            let next = model.step(prev, dt: dt)
            let uNext = (next.position - muzzle).dot(heading)
            if uPrev < distance && distance <= uNext {
                let t = (distance - uPrev) / (uNext - uPrev)
                return prev.position.y + t * (next.position.y - prev.position.y)
            }
            prev = next
            uPrev = uNext
        }

        return nil
    }

    func verticalMiss(slope: Double) -> Double? {
        heightAtDistance(slope: slope).map { $0 - target.y }
    }

    func clears(slope: Double) -> Bool {
        guard let m = verticalMiss(slope: slope) else { return false }
        return m >= 0
    }
}

public struct FiringSolution: Sendable, Equatable { 
    public let slope: Double
    public let launchVelocity: SIMD3<Double>
    public let trajectory: Trajectory
}

public enum FiringSolver {
    public static let maxSlope = 60.0
    static let hitTolerance = 1e-3

    /// Solve Trajectory, two solution will be given: low and high
    public static func solve(from muzzle: SIMD3<Double>, to target: SIMD3<Double>, 
                            speed: Double, model: BallisticModel, dt: Double)
                            -> (low: FiringSolution?, high: FiringSolution?) {

        let problem = FiringProblem(muzzle: muzzle, target: target, speed: speed, model: model, dt: dt)

        let sStar = Search.goldenSectionMax(lo: 0, hi: maxSlope, iterations: 80) {
            problem.verticalMiss(slope: $0) ?? -.infinity
        }

        guard problem.clears(slope: sStar) else { return (nil, nil) }

        func verified(_ s: Double) -> Double? {
            guard let m = problem.verticalMiss(slope: s), abs(m) < hitTolerance else { return nil }
            return s
        }

        let sLow:  Double? = problem.clears(slope: 0) ? nil
                   : verified(Search.bisect(lo: 0, hi: sStar, iterations: 60) { problem.clears(slope: $0) })
                   
        let sHigh: Double? = problem.clears(slope: maxSlope) ? nil
                   : verified(Search.bisect(lo: sStar, hi: maxSlope, iterations: 60) { problem.clears(slope: $0) })

        func solution(_ s: Double) -> FiringSolution {
            FiringSolution(slope: s, launchVelocity: problem.launchVelocity(slope: s), trajectory: problem.trajectory(slope: s))
        }

        return (low: sLow.map(solution), high: sHigh.map(solution))
    }
}