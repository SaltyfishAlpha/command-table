public struct GameConfig: Sendable, Equatable {
    public var size = 32, cellSize = 10.0, maxHeight = 120.0
    public var octaves = 4, baseFrequency = 0.08, persistence = 0.5, lacunarity = 2.0

    public var speed = 100.0, drag = 0.0, dt = 0.02

    public var targetCount = 3, ammo = 5, observerMoves = 3
    public var eyeHeight = 2.0, targetHeight = 1.0, muzzleHeight = 2.0, hitRadius = 5.0
    public var minTargetDistance = 80.0, minTargetSpacing = 2

    public static let standard = GameConfig()

    public init() {}

    public func validate() {
        // TODO: precondition
        precondition(size >= 8, "map too small (at least 8)")
        precondition(cellSize > 0 && maxHeight > 0 && cellSize.isFinite && maxHeight.isFinite, "cellsize and maxHeight must be positive and finite")
        precondition(octaves >= 1, "octave must be at least 1")
        precondition(baseFrequency > 0 && baseFrequency.isFinite
                    && persistence > 0 && persistence.isFinite
                    && lacunarity > 0 && lacunarity.isFinite,
                    "base frequency, persistence and lacunarity must be positive and finite")
        precondition(speed > 0 && speed.isFinite && drag >= 0 && drag.isFinite && dt > 0 && dt.isFinite,
                    "speed and dt must be positive, drag non-negative, all finite")
        precondition(targetCount >= 1, "at least 1 target")
        precondition(ammo >= 1, "ammo must be at least 1")
        precondition(observerMoves >= 0, "observer moves is illegal")
        precondition(eyeHeight >= 0 && eyeHeight.isFinite 
                    && targetHeight >= 0 && targetHeight.isFinite
                    && muzzleHeight >= 0 && muzzleHeight.isFinite,
                    "eye, target and muzzle height must at least 0 and finite")
        precondition(hitRadius > 0 && hitRadius.isFinite, "radius must non-negitive and finite")
        precondition(minTargetSpacing >= 0 && minTargetDistance >= 0 && minTargetDistance.isFinite,
                    "minTargetSpacing must be non-negitive and minTargetDistance must be finite and non-negitive")
    }
}