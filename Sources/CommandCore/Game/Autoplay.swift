public enum Autoplay {
    public static func nextAction(for state: GameState, in scenario: Scenario) -> Action? {
        guard state.outcome == .playing else { return nil }

        if state.ammo > 0 {
            for id in scenario.targets.indices where state.revealed.contains(id) && !state.destroyed.contains(id) {
                let plan = Rules.plan(target: id, in: scenario)
                if plan.low?.hits.contains(id) == true { return .fire(at: id, arc: .low) }
                if plan.high?.hits.contains(id) == true { return .fire(at: id, arc: .high) }
            }
        }

        if state.observerMovesLeft > 0 {
            let hidden = scenario.targets.indices.filter { !state.revealed.contains($0) && !state.destroyed.contains($0) }
            var best: (cell: GridPoint, count: Int)? = nil
            for j in 0..<scenario.map.depth {
                for i in 0..<scenario.map.width {
                    let c = GridPoint(i: i, j: j)
                    let count = hidden.filter { Rules.canSee(target: $0, from: c, in: scenario) }.count
                    if count > (best?.count ?? 0) { best = (c, count) }
                }
            }

            if let best { return .moveObserver(to: best.cell) }
        }

        return nil
    }

    public typealias Step = (action: Action, events: [Event], state: GameState)

    public static let defaultMaxTurns = 20

    public static func play(_ scenario: Scenario, maxTurns: Int = defaultMaxTurns) -> [Step] {
        var state = GameState.initial(for: scenario)
        var steps: [Step] = []
        while steps.count < maxTurns, state.outcome == .playing,
              let action = nextAction(for: state, in: scenario) {
            let result = Rules.apply(action, to: state, in: scenario)
            state = result.state
            steps.append((action, result.events, state))
        }
        return steps
    }
}
