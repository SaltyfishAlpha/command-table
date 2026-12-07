import Testing
@testable import CommandCore

@Suite("Search")
struct SearchTests {

    @Test(arguments: [(1.3, 0.0, 4.0), (0.0001, 0.0, 1.0), (59.5, 0.0, 60.0), (-7.25, -20.0, 3.0)])
    func goldenSectionFindsParabolaMaximum(peak: Double, lo: Double, hi: Double) {
        let x = Search.goldenSectionMax(lo: lo, hi: hi, iterations: 80) { 5 - ($0 - peak) * ($0 - peak) }
        #expect(abs(x - peak) < 1e-6, "peak \(peak) on [\(lo), \(hi)]: got \(x)")
    }

    @Test func goldenSectionMonotonicGoesToEndpoint() {
        let up = Search.goldenSectionMax(lo: 2, hi: 9, iterations: 80) { $0 }
        let down = Search.goldenSectionMax(lo: 2, hi: 9, iterations: 80) { -$0 }
        #expect(abs(up - 9) < 1e-6, "increasing: \(up)")
        #expect(abs(down - 2) < 1e-6, "decreasing: \(down)")
    }
    
    /// 右侧一段是 −∞ 的单峰函数（FiringSolver 里 nil 当作 −∞ 就是这种形状）：
    /// [0, 10] 上 x < 3 时 f = −(x−1)²，否则 −∞。两个探测点都落在 −∞ 时 fc < fd 为 false，
    /// 区间要往左收（b = d），最后仍然收敛到峰值 1。
    @Test func goldenSectionWithNegativeInfinityTail() {
        let x = Search.goldenSectionMax(lo: 0, hi: 10, iterations: 80) { x in
            x < 3 ? -(x - 1) * (x - 1) : -.infinity
        }
        #expect(abs(x - 1) < 1e-6, "got \(x)")
    }

    @Test func bisectSqrt2FalseToTrue() {
        let x = Search.bisect(lo: 0, hi: 2, iterations: 60) { $0 * $0 >= 2 }
        #expect(abs(x - 2.0.squareRoot()) < 1e-12, "got \(x)")
    }
    
    @Test func bisectSqrt2TrueToFalse() {
        let x = Search.bisect(lo: 0, hi: 2, iterations: 60) { $0 * $0 <= 2 }
        #expect(abs(x - 2.0.squareRoot()) < 1e-12, "got \(x)")
    }
    
    @Test func goldenSectionIsBitReproducible() {
        func f(_ x: Double) -> Double { 3 - (x - 0.7) * (x - 0.7) * (x + 2) }
        let a = Search.goldenSectionMax(lo: 0, hi: 2, iterations: 80, f)
        let b = Search.goldenSectionMax(lo: 0, hi: 2, iterations: 80, f)
        #expect(a.bitPattern == b.bitPattern, "\(a) vs \(b)")
    }

    @Test func bisectIsBitReproducible() {
        let a = Search.bisect(lo: 0, hi: 2, iterations: 60) { $0 * $0 * $0 >= 3 }
        let b = Search.bisect(lo: 0, hi: 2, iterations: 60) { $0 * $0 * $0 >= 3 }
        #expect(a.bitPattern == b.bitPattern, "\(a) vs \(b)")
    }
    
    @Test(arguments: [0, 1, 17, 80])
    func evaluationCountDependsOnlyOnIterations(iterations: Int) {
        var calls = 0
        _ = Search.goldenSectionMax(lo: 0, hi: 1, iterations: iterations) { calls += 1; return $0 }
        #expect(calls == iterations + 2, "golden section on x: \(calls) calls")

        calls = 0
        _ = Search.goldenSectionMax(lo: -5, hi: 5, iterations: iterations) { calls += 1; return -$0 * $0 }
        #expect(calls == iterations + 2, "golden section on −x²: \(calls) calls")

        calls = 0
        _ = Search.bisect(lo: 0, hi: 2, iterations: iterations) { calls += 1; return $0 * $0 >= 2 }
        #expect(calls == iterations + 1, "bisect on x² ≥ 2: \(calls) calls")

        calls = 0
        _ = Search.bisect(lo: 0, hi: 1, iterations: iterations) { calls += 1; return $0 >= 0.5 }
        #expect(calls == iterations + 1, "bisect on x ≥ 0.5: \(calls) calls")
    }
}
