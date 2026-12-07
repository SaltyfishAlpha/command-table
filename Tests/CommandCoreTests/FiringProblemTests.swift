import Testing
@testable import CommandCore

@Suite("FiringProblem")
struct FiringProblemTests {

    static let vacuum = BallisticModel(gravity: 9.81, drag: 0)

    /// 真空中，斜率 s、速度 v 发射后，水平走过 x 时相对炮口的高度：y = s·x − g(1+s²)x² / (2v²)。
    /// 上升段、下降段都用这一个式子。
    static func vacuumHeight(speed v: Double, slope s: Double, distance x: Double, g: Double = 9.81) -> Double {
        s * x - g * (1 + s * s) * x * x / (2 * v * v)
    }

    // MARK: - launchVelocity

    @Test(arguments: [0.0, 0.2043968585, 1.0, 4.8924431008, 60.0])
    func launchVelocityHasLengthSpeed(slope: Double) {
        let problem = FiringProblem(muzzle: SIMD3(3, 7, -2), target: SIMD3(-120, 40, 85), speed: 137.5,
                                    model: Self.vacuum, dt: 0.01)
        let v = problem.launchVelocity(slope: slope)
        #expect(abs(v.length - 137.5) < 1e-10, "slope \(slope): |v| = \(v.length)")

        let horizontal = SIMD3(v.x, 0, v.z)
        #expect(abs(v.y / horizontal.length - slope) < 1e-9 * Swift.max(1, slope))
        #expect((horizontal.normalized - problem.heading).length < 1e-12)
    }

    @Test func zeroSlopeIsHorizontal() {
        let problem = FiringProblem(muzzle: SIMD3(0, 10, 0), target: SIMD3(30, -5, -40), speed: 80,
                                    model: Self.vacuum, dt: 0.01)
        let v = problem.launchVelocity(slope: 0)
        #expect(v.y == 0)
        #expect((v - 80 * SIMD3(0.6, 0, -0.8)).length < 1e-12, "v = \(v)")
    }

    // MARK: - heightAtDistance / verticalMiss / clears

    /// brief 5.4 的解析低弧：v = 100、D = 400、同一高度，s = 0.2043968585 时刚好命中（verticalMiss ≈ 0）。
    /// 误差来自样本之间的线性插值，约 g·dt²/8 ≈ 1.2e-4 m。
    /// dy/ds 在这里约 368 m，所以 s ± 1e-4 的高度差约 ±0.037 m，clears 能分出两边。
    @Test func vacuumLowArcHitsAt400() {
        let problem = FiringProblem(muzzle: SIMD3(10, 5, -20), target: SIMD3(250, 5, 300), speed: 100,
                                    model: Self.vacuum, dt: 0.01)
        let miss = problem.verticalMiss(slope: 0.2043968585)
        #expect(miss != nil)
        if let miss { #expect(abs(miss) < 1e-3, "vertical miss \(miss)") }
        #expect(problem.clears(slope: 0.2043968585 + 1e-4))
        #expect(!problem.clears(slope: 0.2043968585 - 1e-4))
    }

    /// 真空中 heightAtDistance 等于公式，D 在最高点之前（上升段）或之后（下降段）都一样。
    /// s = 1 时最高点在 x = v²s / (g(1+s²)) ≈ 509.7 m；s = 60 是最陡的斜率，检查 maxSteps 够用。
    @Test(arguments: [(0.05, 300.0), (1.0, 200.0), (1.0, 800.0), (3.0, 150.0), (10.0, 400.0), (60.0, 400.0)])
    func vacuumHeightMatchesFormula(slope: Double, distance: Double) {
        let muzzle = SIMD3<Double>(5, 2, 5)
        let target = muzzle + SIMD3(-0.6 * distance, 17, 0.8 * distance)
        let problem = FiringProblem(muzzle: muzzle, target: target, speed: 100, model: Self.vacuum, dt: 0.01)
        let expected = muzzle.y + Self.vacuumHeight(speed: 100, slope: slope, distance: distance)

        let y = problem.heightAtDistance(slope: slope)
        #expect(y != nil, "slope \(slope), D \(distance): never reached D")
        guard let y else { return }
        #expect(abs(y - expected) < 1e-3 + 1e-9 * abs(expected), "slope \(slope), D \(distance): \(y), expected \(expected)")
        #expect(problem.verticalMiss(slope: slope) == y - target.y)
        #expect(problem.clears(slope: slope) == (y >= target.y))
    }

    /// 目标比最高点 v²/2g ≈ 509.7 m 还高：没有一个斜率 clears，但高度本身照样算得出来。
    @Test func targetAboveMaxHeightNeverClears() {
        let problem = FiringProblem(muzzle: .zero, target: SIMD3(100, 600, 0), speed: 100,
                                    model: Self.vacuum, dt: 0.01)
        for s in [0.0, 0.5, 1.0, 2.0, 10.0, 60.0] {
            let miss = problem.verticalMiss(slope: s)
            #expect(miss != nil, "slope \(s)")
            if let miss { #expect(miss < 0, "slope \(s): miss \(miss)") }
            #expect(!problem.clears(slope: s), "slope \(s)")
        }
    }

    /// 线性阻力下水平方向最多走 v_h0 / k。k = 1、v = 100、s = 0 时最多 100 m，D = 150 走不到 → nil。
    @Test func unreachableDistanceGivesNil() {
        let model = BallisticModel(gravity: 9.81, drag: 1.0)
        let problem = FiringProblem(muzzle: .zero, target: SIMD3(150, 0, 0), speed: 100, model: model, dt: 0.01)
        #expect(problem.heightAtDistance(slope: 0) == nil)
        #expect(problem.verticalMiss(slope: 0) == nil)
        #expect(!problem.clears(slope: 0))

        let near = FiringProblem(muzzle: .zero, target: SIMD3(80, 0, 0), speed: 100, model: model, dt: 0.01)
        #expect(near.heightAtDistance(slope: 0) != nil)
    }

    /// 阻力越大，同一斜率在同一距离上的高度越低。
    @Test func moreDragMeansLowerHeightAtDistance() {
        var last = Double.infinity
        for k in [0.0, 0.01, 0.05, 0.2] {
            let problem = FiringProblem(muzzle: .zero, target: SIMD3(0, 0, 250), speed: 100,
                                        model: BallisticModel(gravity: 9.81, drag: k), dt: 0.01)
            let y = problem.heightAtDistance(slope: 0.7)
            #expect(y != nil, "k \(k)")
            guard let y else { return }
            #expect(y < last, "k \(k): height \(y), previous \(last)")
            last = y
        }
    }
}
