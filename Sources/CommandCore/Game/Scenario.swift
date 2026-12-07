public struct Scenario: Sendable, Equatable {
    public let seed: UInt64
    public let config: GameConfig
    public let map: HeightMap
    public let gun: GridPoint
    public let observerStart: GridPoint
    public let targets: [GridPoint]

    var muzzle: SIMD3<Double> {
        map.surfacePoint(at: gun, height: config.muzzleHeight)
    }

    public func aimPoint(of id: Int) -> SIMD3<Double> {
        map.surfacePoint(at: targets[id], height: 0)
    }

    static let placementSalt: UInt64 = 0x5CE7_A210_D3C0_FFEE

    public static func generate(seed: UInt64, config: GameConfig = .standard) -> Scenario? {
        config.validate()
        var rng = SplitMix64(seed: SplitMix64.mix(seed ^ placementSalt))

        let map = TerrainGenerator(seed: seed, octaves: config.octaves , baseFrequency: config.baseFrequency, 
                                persistence: config.persistence, lacunarity: config.lacunarity, maxHeight: config.maxHeight)
                                .generate(width: config.size, depth: config.size, cellSize: config.cellSize)

        let size = config.size

        let gun = GridPoint(i: rng.nextInt(from: 0, to: size / 4), j: rng.nextInt(from: 0, to: size))

        let observerStart: GridPoint = {
            let iRange = Swift.max(0, gun.i - 3)..<Swift.min(size, gun.i + 4)
            let jRange = Swift.max(0, gun.j - 3)..<Swift.min(size, gun.j + 4)
            while true {
                let p = GridPoint(i: rng.nextInt(from: iRange.lowerBound, to: iRange.upperBound),
                                  j: rng.nextInt(from: jRange.lowerBound, to: jRange.upperBound))
                if p != gun { return p }
            }
        }()

        var targets: [GridPoint] = []
        for _ in 0..<200 where targets.count < config.targetCount {
            let p = GridPoint(i: rng.nextInt(from: size / 2, to: size), j: rng.nextInt(from: 0, to: size))

            guard (p - gun).distance * config.cellSize >= config.minTargetDistance else { continue }

            guard targets.allSatisfy({ ($0 - p).distanceChebyshev >= config.minTargetSpacing }) else { continue }

            guard !Viewshed.hasLineOfSight(on: map, from: observerStart, eyeHeight: config.eyeHeight,
                                           to: p, targetHeight: config.targetHeight) else { continue }

            guard Rules.plan(map: map, config: config, gun: gun, aimed: targets.count, targets: targets + [p]).hasClearArc
            else { continue }

            targets.append(p)
        }

        guard targets.count == config.targetCount else { return nil }
        return Scenario(seed: seed, config: config, map: map, gun: gun,
                        observerStart: observerStart, targets: targets)
    }
}