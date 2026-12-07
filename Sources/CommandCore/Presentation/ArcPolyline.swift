public struct ArcPolyline: Sendable, Equatable {
    public let points: [SIMD3<Float>]
    public let times: [Float]

    public init(trajectory: Trajectory, impact: Impact?, stride: Int = 5) {
        precondition(stride >= 1, "stride must be at least 1")
        let states = trajectory.states
        let end = impact?.segment ?? (states.count - 1)

        var points: [SIMD3<Float>] = []
        var times: [Float] = []
        for k in Swift.stride(from: 0, through: end, by: stride) {
            points.append(SIMD3<Float>(states[k].position))
            times.append(Float(Double(k) * trajectory.dt))
        }

        let (lastPoint, lastTime): (SIMD3<Float>, Float) = if let impact {
            (SIMD3<Float>(impact.point), Float(impact.time))
        } else {
            (SIMD3<Float>(states[states.count - 1].position), Float(Double(states.count - 1) * trajectory.dt))
        }
        if lastTime == times.last {
            points[points.count - 1] = lastPoint
            times[times.count - 1] = lastTime
        } else {
            points.append(lastPoint)
            times.append(lastTime)
        }

        self.points = points
        self.times = times
    }
}
