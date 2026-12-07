public struct Impact: Sendable, Equatable {
    public let segment: Int
    public let point: SIMD3<Double>
    public let time: Double
}

extension HeightMap {
    public func firstImpact(of trajectory: Trajectory) -> Impact? {
        for k in trajectory.states.indices.dropLast() {
            let a = trajectory.states[k].position
            let b = trajectory.states[k + 1].position
            let len = (b - a).length
            if len == 0 { continue }
            let ray = Ray(from: a, to: b)
            if let d = firstHit(ray, maxDistance: len) {
                return Impact(segment: k, point: ray.point(at: d), time: trajectory.dt * (Double(k) + d / len))
            }
        }
        return nil
    }
}