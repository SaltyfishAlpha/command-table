import Testing
@testable import CommandCore

@Suite("SIMD3Geo")
final class SIMD3GeoTest {
    @Test func testSIMD3GeoDot() {
        let point1 = SIMD3<Double>(x: 1.0, y: 2.0, z: 3.0)
        let point2 = SIMD3<Double>(x: 4.0, y: 5.0, z: 6.0)

        let dotProduct = point1.dot(point2)
        #expect(dotProduct == 32.0)
    }

    @Test func testSIMD3GeoCross() {
        let point1 = SIMD3<Double>(x: 1.0, y: 2.0, z: 3.0)
        let point2 = SIMD3<Double>(x: 4.0, y: 5.0, z: 6.0)

        let crossProduct = point1.cross(point2)
        #expect(crossProduct == SIMD3<Double>(x: -3.0, y: 6.0, z: -3.0))
    }

    @Test func testSIMD3GeoLength() {
        let point = SIMD3<Double>(x: 3.0, y: 4.0, z: 0.0)

        let length = point.length
        #expect(length == 5.0)
    }

    @Test func testSIMD3GeoNormalized() {
        let point = SIMD3<Double>(x: 3.0, y: 4.0, z: 0.0)

        let normalizedPoint = point.normalized
        #expect(normalizedPoint == SIMD3<Double>(x: 0.6, y: 0.8, z: 0.0))
    }
}

@Suite("SIMD2Geo")
final class SIMD2GeoTest {
    @Test func testSIMD2GeoDot() {
        let point1 = SIMD2<Double>(x: 1.0, y: 2.0)
        let point2 = SIMD2<Double>(x: 3.0, y: 4.0)

        let dotProduct = point1.dot(point2)
        #expect(dotProduct == 11.0)
    }

    @Test func testSIMD2GeoCross() {
        let point1 = SIMD2<Double>(x: 1.0, y: 2.0)
        let point2 = SIMD2<Double>(x: 3.0, y: 4.0)

        let crossProduct = point1.cross(point2)
        #expect(crossProduct == -2.0)
    }

    @Test func testSIMD2GeoLength() {
        let point = SIMD2<Double>(x: 3.0, y: 4.0)

        let length = point.length
        #expect(length == 5.0)
    }

    @Test func testSIMD2GeoNormalized() {
        let point = SIMD2<Double>(x: 3.0, y: 4.0)

        let normalizedPoint = point.normalized
        #expect(normalizedPoint == SIMD2<Double>(x: 0.6, y: 0.8))
    }
}