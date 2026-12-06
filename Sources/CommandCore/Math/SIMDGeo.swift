extension SIMD3 where Scalar: FloatingPoint {
    func dot(_ other: Self) -> Scalar {
        (self * other).sum()
    }

    var length: Scalar {
        dot(self).squareRoot()
    }

    /// Returns the normalized vector.
    /// return 0 when the length is 0.
    var normalized: Self {
        let len = length
        return len > 0 ? self / len : Self.zero
    }

    func cross(_ other: Self) -> Self {
        return Self(
            self.y * other.z - self.z * other.y,
            self.z * other.x - self.x * other.z,
            self.x * other.y - self.y * other.x
        )
    }
}

extension SIMD2 where Scalar: FloatingPoint {
    func dot(_ other: Self) -> Scalar {
        (self * other).sum()
    }

    var length: Scalar {
        dot(self).squareRoot()
    }

    /// Returns the normalized vector.
    /// return 0 when the length is 0.
    var normalized: Self {
        let len = length
        return len > 0 ? self / len : Self.zero
    }

    func cross(_ other: Self) -> Scalar {
        return self.x * other.y - self.y * other.x
    }
}
