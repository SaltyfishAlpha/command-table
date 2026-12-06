import Testing
@testable import CommandCore

@Suite("TerrainGenerator")
struct TerrainGeneratorTests {

    static func makeGenerator(
        seed: UInt64 = 42,
        octaves: Int = 4,
        baseFrequency: Double = 0.1,
        persistence: Double = 0.5,
        lacunarity: Double = 2.0,
        maxHeight: Double = 10.0
    ) -> TerrainGenerator {
        TerrainGenerator(seed: seed, octaves: octaves, baseFrequency: baseFrequency,
                         persistence: persistence, lacunarity: lacunarity, maxHeight: maxHeight)
    }

    @Test func deterministic() {
        let a = Self.makeGenerator().generate(width: 33, depth: 21, cellSize: 1.0)
        let b = Self.makeGenerator().generate(width: 33, depth: 21, cellSize: 1.0)
        #expect(a == b)
    }

    @Test func differentSeedsDiffer() {
        let a = Self.makeGenerator(seed: 42).generate(width: 33, depth: 21, cellSize: 1.0)
        let b = Self.makeGenerator(seed: 43).generate(width: 33, depth: 21, cellSize: 1.0)
        #expect(a != b)
    }

    @Test func noiseEqualsLatticeAtIntegerPoints() {
        let generator = Self.makeGenerator()
        for octave in 0..<3 {
            for ix in -5...5 {
                for iz in -5...5 {
                    let n = generator.noise(px: Double(ix), pz: Double(iz), octave: octave)
                    let v = generator.latticeValue(ix: ix, iz: iz, octave: octave)
                    #expect(n == v, "octave \(octave), (\(ix), \(iz)): noise \(n) != lattice \(v)")
                }
            }
        }
    }

    @Test func latticeValueInUnitInterval() {
        let generator = Self.makeGenerator()
        for octave in 0..<4 {
            for ix in -20...20 {
                for iz in -20...20 {
                    let v = generator.latticeValue(ix: ix, iz: iz, octave: octave)
                    #expect(v >= 0 && v < 1)
                }
            }
        }
    }

    @Test func latticeHashIsAsymmetric() {
        let generator = Self.makeGenerator()

        #expect(generator.latticeValue(ix: 1, iz: 2, octave: 0) != generator.latticeValue(ix: 2, iz: 1, octave: 0))

        for a in -4...4 {
            for b in -4...4 where a != b {
                #expect(generator.latticeValue(ix: a, iz: b, octave: 0)
                        != generator.latticeValue(ix: b, iz: a, octave: 0),
                        "(\(a), \(b)) collides with (\(b), \(a))")
            }
        }

        for ix in -3...3 {
            for iz in -3...3 {
                let values = (0..<4).map { generator.latticeValue(ix: ix, iz: iz, octave: $0) }
                #expect(Set(values).count == values.count, "(\(ix), \(iz)) repeats across octaves: \(values)")
            }
        }
    }

    @Test func heightsAreNormalizedToRange() {
        let maxHeight = 37.5
        let width = 40
        let depth = 28
        let map = Self.makeGenerator(maxHeight: maxHeight).generate(width: width, depth: depth, cellSize: 1.0)

        var hasZero = false
        var hasMax = false
        for i in 0..<width {
            for j in 0..<depth {
                let h = map[i, j]
                #expect(h >= 0 && h <= maxHeight, "(\(i), \(j)) = \(h) out of range")
                if h == 0 { hasZero = true }
                if h == maxHeight { hasMax = true }
            }
        }
        #expect(hasZero)
        #expect(hasMax)
    }
    
    @Test func flatInputDoesNotDivideByZero() {
        let generator = Self.makeGenerator(octaves: 3, baseFrequency: 1e-200, lacunarity: 1.0)
        let width = 8
        let depth = 6

        let first = generator.fBm(gx: 0, gz: 0)
        for i in 0..<width {
            for j in 0..<depth {
                #expect(generator.fBm(gx: Double(i), gz: Double(j)) == first)
            }
        }

        let map = generator.generate(width: width, depth: depth, cellSize: 1.0)
        for i in 0..<width {
            for j in 0..<depth {
                #expect(!map[i, j].isNaN)
                #expect(map[i, j] == 0)
            }
        }
    }

    @Test(arguments: [
        (UInt64(42), 4, 0.1, 0.5, 2.0),
        (UInt64(7), 6, 0.05, 0.6, 2.0),
        (UInt64(123), 3, 0.3, 0.4, 1.7),
        (UInt64(9), 1, 0.25, 0.5, 2.0),
    ])
    func rawValuesAreLipschitz(
        seed: UInt64, octaves: Int, baseFrequency: Double, persistence: Double, lacunarity: Double
    ) {
        let generator = Self.makeGenerator(seed: seed, octaves: octaves, baseFrequency: baseFrequency,
                                           persistence: persistence, lacunarity: lacunarity)

        var weightedSlope = 0.0
        var amplitudeSum = 0.0
        var amplitude = 1.0
        var frequency = baseFrequency
        for _ in 0..<octaves {
            weightedSlope += amplitude * 1.5 * frequency
            amplitudeSum += amplitude
            amplitude *= persistence
            frequency *= lacunarity
        }
        let bound = weightedSlope / amplitudeSum + 1e-12

        let width = 48
        let depth = 48
        let raw = Grid2D<Double>(width: width, depth: depth) { i, j in
            generator.fBm(gx: Double(i), gz: Double(j))
        }

        for i in 0..<width {
            for j in 0..<depth {
                if i + 1 < width {
                    let d = abs(raw[i + 1, j] - raw[i, j])
                    #expect(d <= bound, "x-step at (\(i), \(j)): \(d) > \(bound)")
                }
                if j + 1 < depth {
                    let d = abs(raw[i, j + 1] - raw[i, j])
                    #expect(d <= bound, "z-step at (\(i), \(j)): \(d) > \(bound)")
                }
            }
        }
    }
}