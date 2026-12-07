public struct GridPoint: Hashable, Sendable, Equatable {
    public let i: Int
    public let j: Int 

    public init(i: Int, j: Int) {
        self.i = i
        self.j = j
    }

    static func -(_ lhs: Self, _ rhs: Self) -> Self {
        return Self(i: lhs.i - rhs.i, j: lhs.j - rhs.j)
    }

    var distance: Double {
        return Double(i * i + j * j).squareRoot()
    }

    var distanceChebyshev: Int {
        return Swift.max(abs(i), abs(j))
    }
}