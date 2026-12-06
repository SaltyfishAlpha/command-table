public struct TerrainGenerator: Sendable, Equatable {
    public let seed: UInt64
    public let octaves: Int
    public let baseFrequency: Double
    public let persistence: Double
    public let lacunarity: Double
    public let maxHeight: Double

    public init(seed: UInt64, octaves: Int, baseFrequency: Double, persistence: Double, lacunarity: Double, maxHeight: Double) {
        precondition(octaves >= 1, "Octaves must be at least 1")
        precondition(baseFrequency > 0, "Base frequency must be positive")
        precondition(persistence > 0 && persistence < 1, "Persistence must be between 0 and 1")
        precondition(lacunarity >= 1, "Lacunarity must be at least 1")
        precondition(maxHeight > 0, "Max height must be positive")

        self.seed = seed
        self.octaves = octaves
        self.baseFrequency = baseFrequency
        self.persistence = persistence
        self.lacunarity = lacunarity
        self.maxHeight = maxHeight
    }

    func latticeValue(ix: Int, iz: Int, octave: Int) -> Double {
        var state = SplitMix64.mix(seed &+ 0x9E3779B97F4A7C15)
        state = SplitMix64.mix(state ^ UInt64(bitPattern: Int64(ix)) &* 0xBF58476D1CE4E5B9)
        state = SplitMix64.mix(state ^ UInt64(bitPattern: Int64(iz)) &* 0x94D049BB133111EB)
        state = SplitMix64.mix(state ^ UInt64(bitPattern: Int64(octave)) &* 0x9E3779B97F4A7C15)
        return Double(state >> 11) * 0x1p-53
    }

    func noise(px: Double, pz: Double, octave: Int) -> Double {
        let ix = Int(px.rounded(.down))
        let iz = Int(pz.rounded(.down))
        let fx = px - Double(ix)
        let fz = pz - Double(iz)

        let sx = fx * fx * (3.0 - 2.0 * fx)
        let sz = fz * fz * (3.0 - 2.0 * fz)

        let v00 = latticeValue(ix: ix, iz: iz, octave: octave)
        let v10 = latticeValue(ix: ix + 1, iz: iz, octave: octave)
        let v01 = latticeValue(ix: ix, iz: iz + 1, octave: octave)
        let v11 = latticeValue(ix: ix + 1, iz: iz + 1, octave: octave)

        let a = v00 + sx * (v10 - v00)
        let b = v01 + sx * (v11 - v01)

        return a + sz * (b - a)
    }

    func fBm(gx: Double, gz: Double) -> Double {
        var total: Double = 0.0
        var frequency = self.baseFrequency
        var amplitude: Double = 1.0
        var maxAmplitude: Double = 0.0

        for octave in 0..<self.octaves {
            let noiseValue = self.noise(px: gx * frequency, pz: gz * frequency, octave: octave)
            total += noiseValue * amplitude

            maxAmplitude += amplitude
            amplitude *= self.persistence
            frequency *= self.lacunarity
        }

        return total / maxAmplitude
    }

    public func generate(width: Int, depth: Int, cellSize: Double) -> HeightMap {
        precondition(width >= 2 && depth >= 2, "Width and depth must be at least 2")

        let height = Grid2D<Double>(width: width, depth: depth) { i, j in
            return self.fBm(gx: Double(i), gz: Double(j))
        }
        let minH = height.min()!
        let maxH = height.max()!

        let heightMap = HeightMap(width: width, depth: depth, cellSize: cellSize) { i, j in
            guard maxH != minH else { return 0.0 }
            return (height[i, j] - minH) / (maxH - minH) * self.maxHeight
        }
        return heightMap
    }
}