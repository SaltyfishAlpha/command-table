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
    public static func apply(_ action: Action, to state: GameState, in scenario: Scenario)
        -> (state: GameState, events: [Event])
    {
        switch action {
        case .moveObserver(let p): return moveObserver(to: p, action, state, scenario)
        case .fire(let id, let arc): return fire(at: id, arc: arc, action, state, scenario)
        }
    }

    static func visibleTargets(from p: GridPoint, in scenario: Scenario) -> [Int] {
        scenario.targets.indices.filter { canSee(target: $0, from: p, in: scenario) }
    }

    static func canSee(target id: Int, from p: GridPoint, in scenario: Scenario) -> Bool {
        Viewshed.hasLineOfSight(on: scenario.map, from: p, eyeHeight: scenario.config.eyeHeight,
                                to: scenario.targets[id], targetHeight: scenario.config.targetHeight)
    }

    private static func moveObserver(to p: GridPoint, _ action: Action,
                                     _ state: GameState, _ scenario: Scenario) -> (state: GameState, events: [Event]) {
        func reject(_ reason: RejectReason) -> (state: GameState, events: [Event]) {
            (state, [.rejected(action, reason)])
        }
        let map = scenario.map

        guard state.outcome == .playing else { return reject(.gameOver) }
        guard state.observerMovesLeft > 0 else { return reject(.noMovesLeft) }
        guard (0..<map.width).contains(p.i), (0..<map.depth).contains(p.j) else { return reject(.outOfBounds) }
        guard p != state.observer else { return reject(.sameCell) }

        var next = state
        next.observer = p
        next.observerMovesLeft -= 1
        next.turn += 1
        var events: [Event] = [.observerMoved(to: p, movesLeft: next.observerMovesLeft)]

        let newly = visibleTargets(from: p, in: scenario).filter { !next.revealed.contains($0) }
        if !newly.isEmpty {
            next.revealed.formUnion(newly)
            events.append(.targetsRevealed(newly))
        }
        return (next, events)
    }

    private static func fire(at id: Int, arc: Arc, _ action: Action,
                             _ state: GameState, _ scenario: Scenario) -> (state: GameState, events: [Event]) {
        func reject(_ reason: RejectReason) -> (state: GameState, events: [Event]) {
            (state, [.rejected(action, reason)])
        }

        guard state.outcome == .playing else { return reject(.gameOver) }
        guard state.ammo > 0 else { return reject(.noAmmo) }
        guard scenario.targets.indices.contains(id) else { return reject(.unknownTarget) }
        guard !state.destroyed.contains(id) else { return reject(.alreadyDestroyed) }
        guard state.revealed.contains(id) else { return reject(.notRevealed) }

        let plan = plan(target: id, in: scenario)
        guard let chosen = (arc == .low) ? plan.low : plan.high else { return reject(.noSolution) }

        var next = state
        next.ammo -= 1
        next.turn += 1
        var events: [Event] = [.shotFired(target: id, arc: arc, solution: chosen.solution, impact: chosen.impact)]

        let newly = chosen.hits.filter { !next.destroyed.contains($0) }
        if !newly.isEmpty {
            for t in newly {
                next.destroyed.insert(t)
                next.revealed.insert(t)
                events.append(.targetDestroyed(t))
            }
        } else if let impact = chosen.impact {
            events.append(.shotBlocked(at: impact.point))
        } else {
            events.append(.shotMissed)
        }

        if next.destroyed.count == scenario.targets.count {
            next.outcome = .won
            events.append(.won)
        } else if next.ammo == 0 {
            next.outcome = .lost
            events.append(.lost)
        }
        return (next, events)
    }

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
