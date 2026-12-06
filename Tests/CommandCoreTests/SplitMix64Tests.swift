import Testing
@testable import CommandCore

@Suite("SplitMix64")
final class SplitMix64Test {
    @Test func testNext() {
        var rng = SplitMix64(seed: 0)
        let expected: [UInt64] = [
            16294208416658607535,
            7960286522194355700,
            487617019471545679,
            17909611376780542444,
            1961750202426094747,
            6038094601263162090,
            3207296026000306913,
            14232521865600346940,
            4532161160992623299,
            17561866513979060390
        ]
        for value in expected {
            let nextValue = rng.next()
            #expect(nextValue == value)
        }
    }

    @Test func testNextUnitDouble() {
        var rng = SplitMix64(seed: 0)
        let expected: [Double] = [
            0.8833108082136426,
            0.43152799704850997,
            0.026433771592597743,
            0.9708819781538285,
            0.10634669156721244,
            0.32732576421812576,
            0.17386786595968284,
            0.771546556331567,
            0.24568894884013137,
            0.9520306913678265
        ]
        for value in expected {
            let nextValue = rng.nextUnitDouble()
            #expect(nextValue == value)
        }
    }
}