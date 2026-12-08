public struct TerrainMesh: Sendable, Equatable {
    public let width: Int, depth: Int
    public let positions: [SIMD3<Float>]
    public let normals: [SIMD3<Float>]
    /// Centre of pixel (i, j) of `terrainColors`, whose row 0 is the image's top row.
    /// RealityKit puts v = 0 at the image's bottom edge, so v counts from the bottom: v = 1 − (j + 0.5) / depth.
    public let uvs: [SIMD2<Float>]
    public let indices: [UInt32]

    public init(map: HeightMap) {
        let w = map.width, d = map.depth
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], uvs: [SIMD2<Float>] = []
        positions.reserveCapacity(w * d); normals.reserveCapacity(w * d); uvs.reserveCapacity(w * d)
        for j in 0..<d {
            for i in 0..<w {
                positions.append(SIMD3<Float>(map.surfacePoint(at: GridPoint(i: i, j: j), height: 0)))
                normals.append(SIMD3<Float>(map.vertexNormal(i: i, j: j)))
                uvs.append(SIMD2<Float>((Float(i) + 0.5) / Float(w), (Float(d - j) - 0.5) / Float(d)))
            }
        }

        var indices: [UInt32] = []
        indices.reserveCapacity(6 * (w - 1) * (d - 1))
        for j in 0..<(d - 1) {
            for i in 0..<(w - 1) {
                let v00 = UInt32(j * w + i), v10 = UInt32(j * w + i + 1)
                let v01 = UInt32((j + 1) * w + i), v11 = UInt32((j + 1) * w + i + 1)
                indices += [v00, v11, v10]
                indices += [v00, v01, v11]
            }
        }

        self.width = w
        self.depth = d
        self.positions = positions
        self.normals = normals
        self.uvs = uvs
        self.indices = indices
    }
}

/// Colors one pixel per cell: palette by normalized height, times hillshade (relative to flat ground),
/// then fog (desaturate, then dim) where `visibility` hides the cell.
public func terrainColors(map: HeightMap, visibility: Grid2D<Bool>?, hillshade: Bool = true) -> [SIMD4<UInt8>] {
    if let visibility {
        precondition(visibility.width == map.width && visibility.depth == map.depth,
                     "visibility \(visibility.width)×\(visibility.depth) does not match map \(map.width)×\(map.depth)")
    }
    let lo = map.min() ?? 0, hi = map.max() ?? 0

    var pixels: [SIMD4<UInt8>] = []
    pixels.reserveCapacity(map.width * map.depth)
    for j in 0..<map.depth {
        for i in 0..<map.width {
            let t = hi > lo ? (map[i, j] - lo) / (hi - lo) : 0
            var c = TerrainPalette.color(at: t)
            if hillshade { c *= TerrainPalette.shade(map.vertexNormal(i: i, j: j)) }
            if let visibility, !visibility[i, j] { c = TerrainPalette.fog(c) }
            pixels.append(TerrainPalette.rgba8(c))
        }
    }
    return pixels
}

enum TerrainPalette {
    static let low = SIMD3<Double>(0.29, 0.49, 0.25)
    static let mid = SIMD3<Double>(0.55, 0.42, 0.28)
    static let high = SIMD3<Double>(0.85, 0.85, 0.82)

    /// Light in map coordinates: from above the north-west (−x, −z), i.e. from our own (west) side.
    static let light = SIMD3<Double>(-1, 2, -1).normalized
    static let ambient = 0.55

    static let hiddenDesaturation = 0.85
    static let hiddenDim = 0.7

    static func color(at t: Double) -> SIMD3<Double> {
        t < 0.5 ? low + (mid - low) * (t / 0.5) : mid + (high - mid) * ((t - 0.5) / 0.5)
    }

    /// Brightness relative to flat ground: exactly 1 for n = (0, 1, 0), > 1 facing the light, < 1 facing away.
    static func shade(_ n: SIMD3<Double>) -> Double {
        let lambert = Swift.max(0, n.dot(light))
        let raw = ambient + (1 - ambient) * lambert
        let flat = ambient + (1 - ambient) * light.y
        return raw / flat
    }

    /// Desaturate toward the luminance gray, then dim.
    static func fog(_ c: SIMD3<Double>) -> SIMD3<Double> {
        let lum = 0.299 * c.x + 0.587 * c.y + 0.114 * c.z
        let gray = SIMD3<Double>(repeating: lum)
        return (c + (gray - c) * hiddenDesaturation) * hiddenDim
    }

    /// Clamps each channel to 0…1 first: a sunlit steep slope can push shade above 1.
    static func rgba8(_ c: SIMD3<Double>) -> SIMD4<UInt8> {
        func byte(_ x: Double) -> UInt8 { UInt8((Swift.min(Swift.max(x, 0), 1) * 255).rounded()) }
        return SIMD4(byte(c.x), byte(c.y), byte(c.z), 255)
    }
}
