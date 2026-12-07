public struct SplitMix64 : RandomNumberGenerator, Sendable, Equatable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    public static func mix(_ state: UInt64) -> UInt64 {
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        return SplitMix64.mix(state)
    }

    public mutating func nextUnitDouble() -> Double {
        return Double(next() >> 11) * 0x1p-53
    }

    /// generate in [a, b)
    mutating func nextInt(from a: Int, to b: Int) -> Int {
        precondition(b > a, "b must bigger than a")
        return Int(next() % UInt64(b - a)) + a
    }
}