public struct ArcOutcome: Sendable, Equatable {
    public let solution: FiringSolution
    public let impact: Impact?
    public let hits: [Int]
}

public struct FirePlan: Sendable, Equatable {
    public let low: ArcOutcome?
    public let high: ArcOutcome?
    public let aimed: Int

    public var hasClearArc: Bool {
        low?.hits.contains(aimed) == true || high?.hits.contains(aimed) == true
    }
}

public enum Rules {
    // TODO: apply(_:to:in:)
    // outOfBounds 用 scenario.map.width / depth 判断，不要用 config.size

    public static func plan(target id: Int, in scenario: Scenario) -> FirePlan {
        plan(map: scenario.map, config: scenario.config, gun: scenario.gun,
             aimed: id, targets: scenario.targets)
    }

    static func plan(map: HeightMap, config: GameConfig, gun: GridPoint,
                     aimed: Int, targets: [GridPoint]) -> FirePlan {
        precondition(targets.indices.contains(aimed), "aimed \(aimed) is not an index of targets")

        let muzzle = map.surfacePoint(at: gun, height: config.muzzleHeight)
        let aimPoints = targets.map { map.surfacePoint(at: $0, height: 0) }

        let (low, high) = FiringSolver.solve(from: muzzle, to: aimPoints[aimed], speed: config.speed,
                                             model: BallisticModel(drag: config.drag), dt: config.dt)

        func outcome(_ solution: FiringSolution?) -> ArcOutcome? {
            guard let solution else { return nil }
            let impact = map.firstImpact(of: solution.trajectory)
            let hits = impact.map { impact in
                aimPoints.indices.filter { id in
                    let dx = aimPoints[id].x - impact.point.x, dz = aimPoints[id].z - impact.point.z
                    return (dx * dx + dz * dz).squareRoot() <= config.hitRadius
                }
            } ?? []
            return ArcOutcome(solution: solution, impact: impact, hits: hits)
        }

        return FirePlan(low: outcome(low), high: outcome(high), aimed: aimed)
    }
}
