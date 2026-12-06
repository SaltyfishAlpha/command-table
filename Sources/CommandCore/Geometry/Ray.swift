public struct Ray {
    public let origin: SIMD3<Double>
    public let direction: SIMD3<Double>

    public init(origin: SIMD3<Double>, direction: SIMD3<Double>) {
        precondition(direction.length > 0 && direction.length.isFinite, "Direction must be non-zero and finite")

        self.origin = origin
        self.direction = direction.normalized
    }

    public init(from a: SIMD3<Double>, to b: SIMD3<Double>) {
        self.init(origin: a, direction: b-a)
    }

    public func point(at t: Double) -> SIMD3<Double> {
        return origin + t * direction
    }
}

extension Ray: Sendable, Equatable {}