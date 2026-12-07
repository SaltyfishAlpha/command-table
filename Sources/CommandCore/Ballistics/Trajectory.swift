public struct BallisticModel: Sendable, Equatable {
    public let gravity: Double
    public let drag: Double // Friction k(1/s)
    public let wind: SIMD3<Double>

    public init(gravity: Double = 9.81, drag: Double = 0, wind: SIMD3<Double> = .zero) {
        precondition(drag >= 0 && gravity > 0 && gravity.isFinite && drag.isFinite && all(wind - wind .== 0), 
                    "drag must be at least 0, gravity must be positive, and all values must be finite")

        self.gravity = gravity
        self.drag = drag
        self.wind = wind
    }

    func acceleration(velocity: SIMD3<Double>) -> SIMD3<Double> {
        // a(v) = (0, −g, 0) − k · (v − wind)
        return SIMD3<Double>(0, -gravity, 0) - drag * (velocity - wind)
    }

    func step(_ s: ProjectileState, dt: Double) -> ProjectileState {
        let k1p = s.velocity
        let k1v = acceleration(velocity: s.velocity)

        let k2p = s.velocity + dt / 2 * k1v
        let k2v = acceleration(velocity: k2p)

        let k3p = s.velocity + dt / 2 * k2v
        let k3v = acceleration(velocity: k3p)

        let k4p = s.velocity + dt * k3v
        let k4v = acceleration(velocity: k4p)


        let v1 = s.velocity + dt / 6 * (k1v + 2 * k2v + 2 * k3v + k4v)
        let p1 = s.position + dt / 6 * (k1p + 2 * k2p + 2 * k3p + k4p)

        return ProjectileState(position: p1, velocity: v1)
    }
}

public struct ProjectileState: Sendable, Equatable {
    public let position: SIMD3<Double>
    public let velocity: SIMD3<Double>
}

public struct Trajectory: Sendable, Equatable { 
    public let dt: Double
    public let states: [ProjectileState]

    public static func simulate(from position: SIMD3<Double>, velocity: SIMD3<Double>, model: BallisticModel,
                        dt: Double, maxTime: Double, floorY: Double) -> Trajectory {
        precondition(dt > 0 && maxTime > 0, "dt and maxTime must be positive")

        let maxSteps: Int = Int((maxTime / dt - 1e-9).rounded(.up))
        var states: [ProjectileState] = []

        states.append(ProjectileState(position: position, velocity: velocity))

        for i in 0..<maxSteps {
            states.append(model.step(states[i], dt: dt))

            if states[i + 1].position.y < floorY {
                return Trajectory(dt: dt, states: states)
            }
        }

        return Trajectory(dt: dt, states: states)
    }
}
