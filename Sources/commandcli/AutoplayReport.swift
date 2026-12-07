import CommandCore
import Foundation

func runAutoplay(seed: UInt64, config: GameConfig) {
    guard let scenario = Scenario.generate(seed: seed, config: config) else {
        FileHandle.standardError.write(Data("error: seed \(seed) cannot generate a scenario; try another seed\n".utf8))
        exit(1)
    }
    print("seed: \(seed)  size: \(config.size)×\(config.size)  cell: \(format(config.cellSize)) m"
          + "  targets: \(scenario.targets.count)  ammo: \(config.ammo)  observer moves: \(config.observerMoves)")
    print("gun \(cell(scenario.gun))  observer \(cell(scenario.observerStart))  targets hidden in the fog")
    print("")

    let steps = Autoplay.play(scenario)
    for (k, step) in steps.enumerated() {
        print("turn \(k + 1): \(text(step.action))")
        step.events.forEach { print("  \(text($0, scenario: scenario))") }
        print("")
        autoplayMap(scenario, state: step.state, events: step.events).forEach { print($0) }
        print("")
    }

    let state = steps.last?.state ?? GameState.initial(for: scenario)
    let maxTurns = Autoplay.defaultMaxTurns
    let stopped = state.outcome != .playing ? ""
        : (steps.count == maxTurns ? " (stopped at \(maxTurns) turns)" : " (no action left)")
    print("result: \(state.outcome)\(stopped)  destroyed \(state.destroyed.count)/\(scenario.targets.count)"
          + "  ammo left \(state.ammo)/\(config.ammo)  moves left \(state.observerMovesLeft)/\(config.observerMoves)"
          + "  turns \(state.turn)")
    print("digest: 0x\(String(state.digest(), radix: 16))")
    print("")
    print(autoplayLegend)
}

func autoplayMap(_ scenario: Scenario, state: GameState, events: [Event]) -> [String] {
    var cells = asciiCells(scenario.map)
    for case .shotFired(_, _, let solution, let impact) in events {
        overlayPath(&cells, map: scenario.map, trajectory: solution.trajectory, until: impact)
        if let impact, let c = nearestCell(impact.point, on: scenario.map) { mark(&cells, at: c, "X") }
    }
    mark(&cells, at: scenario.gun, "A")
    for (id, t) in scenario.targets.enumerated() {
        if state.destroyed.contains(id) { mark(&cells, at: t, "x") }
        else if state.revealed.contains(id) { mark(&cells, at: t, "T") }
    }
    mark(&cells, at: state.observer, "O")
    return render(cells)
}

func cell(_ p: GridPoint) -> String { "\(p.i),\(p.j)" }

func text(_ action: Action) -> String {
    switch action {
    case .moveObserver(let p): "move observer to \(cell(p))"
    case .fire(let id, let arc): "fire at target \(id), \(arc) arc"
    }
}

func text(_ event: Event, scenario: Scenario) -> String {
    switch event {
    case .observerMoved(let p, let left):
        return "observer moved to \(cell(p)), \(left) move\(left == 1 ? "" : "s") left"
    case .targetsRevealed(let ids):
        return "revealed " + ids.map { "target \($0) at \(cell(scenario.targets[$0]))" }.joined(separator: ", ")
    case .shotFired(let id, let arc, let solution, let impact):
        let degrees = format(atan(solution.slope) * 180 / Double.pi, 2)
        let landing = impact.map { "impact \(format($0.point)) after \(format($0.time, 2)) s" } ?? "no impact"
        return "shot at target \(id), \(arc) arc, elevation \(degrees)°, \(landing)"
    case .targetDestroyed(let id):
        return "target \(id) at \(cell(scenario.targets[id])) destroyed"
    case .shotBlocked(let p):
        let where_ = nearestCell(p, on: scenario.map).map { " (cell \(cell($0)))" } ?? ""
        return "shot blocked by terrain at \(format(p))\(where_)"
    case .shotMissed:
        return "shot left the map"
    case .rejected(let action, let reason):
        return "rejected \(text(action)): \(reason)"
    case .won:
        return "all targets destroyed: won"
    case .lost:
        return "out of ammo: lost"
    }
}

let autoplayLegend = """
    legend: terrain ' .:-=+*#%@' low → high
            A gun   O observer   T revealed target   x destroyed target   (hidden targets are not drawn)
            o shell path this turn   X impact this turn
    """
