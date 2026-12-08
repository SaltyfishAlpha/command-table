import SwiftUI
import CommandCore

@MainActor @Observable
final class GameModel {
    let scenario: Scenario
    private(set) var state: GameState
    private(set) var lastEvents: [Event] = []
    var selectedTarget: Int? = nil

    init(seed: UInt64 = 42) {
        var config = GameConfig.standard
        config.observerMoves = 6
        guard let scenario = Scenario.generate(seed: seed, config: config) else {
            fatalError("seed \(seed) cannot generate a scenario")
        }
        self.scenario = scenario
        self.state = GameState.initial(for: scenario)
    }

    func apply(_ action: Action) {
        let result = Rules.apply(action, to: state, in: scenario)
        state = result.state
        lastEvents = result.events
    }

    /// Same scenario, back to the opening state.
    func restart() {
        state = GameState.initial(for: scenario)
        lastEvents = []
        selectedTarget = nil
    }
}
