import Testing
@testable import CommandCore

@Suite("Ray")
struct RayTests {
    static func isClose(_ a: SIMD3<Double>, _ b: SIMD3<Double>, tolerance: Double = 1e-12) -> Bool {
        (a - b).length <= tolerance
    }

    static func vec(_ c: [Double]) -> SIMD3<Double> { SIMD3(c[0], c[1], c[2]) }

    @Test(arguments: [
        [1.0, 0, 0],
        [0, -3, 0],
        [1, 2, 2],
        [-0.3, 7.1, 1e-3],
        [1e-9, 0, 2e-9],
        [1e9, -2e9, 5e8],
    ])
    func directionIsNormalized(components: [Double]) {
        let direction = Self.vec(components)
        let origin = SIMD3<Double>(4, -1, 2.5)
        let ray = Ray(origin: origin, direction: direction)

        #expect(ray.origin == origin)
        #expect(abs(ray.direction.length - 1) < 1e-12)
        #expect(Self.isClose(ray.direction, direction / direction.length))
    }

    @Test func directionScaleDoesNotMatter() {
        let origin = SIMD3<Double>(0, 1, 0)
        let a = Ray(origin: origin, direction: SIMD3(1, 2, 2))
        let b = Ray(origin: origin, direction: SIMD3(10, 20, 20))
        #expect(Self.isClose(a.direction, b.direction))
        #expect(Self.isClose(a.direction, SIMD3(1, 2, 2) / 3))
    }

    @Test(arguments: [0.0, 1.0, 2.5, 100.0, -3.0])
    func pointAtParameter(t: Double) {
        let origin = SIMD3<Double>(1, 2, 3)
        let ray = Ray(origin: origin, direction: SIMD3(0, 3, 4))
        let p = ray.point(at: t)

        #expect(abs((p - origin).length - abs(t)) < 1e-12)
        #expect(Self.isClose(p, origin + t * SIMD3(0, 0.6, 0.8)))
    }

    @Test func pointAtZeroIsOrigin() {
        let origin = SIMD3<Double>(-7, 0.5, 12)
        let ray = Ray(origin: origin, direction: SIMD3(3, -1, 2))
        #expect(ray.point(at: 0) == origin)
    }

    @Test(arguments: [
        ([0.0, 0, 0], [3.0, 4, 0]),
        ([1.0, 1, 1], [-2.0, 5, 0.5]),
        ([-10.0, 20, 3], [-10.0, 20, -3]),
    ])
    func fromToReachesTarget(aComponents: [Double], bComponents: [Double]) {
        let a = Self.vec(aComponents)
        let b = Self.vec(bComponents)
        let ray = Ray(from: a, to: b)
        let distance = (b - a).length

        #expect(ray.origin == a)
        #expect(Self.isClose(ray.point(at: distance), b))
        #expect(Self.isClose(ray.point(at: distance / 2), (a + b) / 2))
    }

    @Test func equatable() {
        let a = SIMD3<Double>(1, 2, 3)
        let b = SIMD3<Double>(4, 6, 3)
        #expect(Ray(from: a, to: b) == Ray(origin: a, direction: b - a))
        #expect(Ray(from: a, to: b) != Ray(from: b, to: a))
        #expect(Ray(origin: a, direction: SIMD3(1, 0, 0)) != Ray(origin: b, direction: SIMD3(1, 0, 0)))
    }

    @Test func zeroDirectionTraps() async {
        await #expect(processExitsWith: .failure) {
            _ = Ray(origin: SIMD3(0, 0, 0), direction: SIMD3(0, 0, 0))
        }
        await #expect(processExitsWith: .failure) {
            let p = SIMD3<Double>(1, 2, 3)
            _ = Ray(from: p, to: p)
        }
    }
}
