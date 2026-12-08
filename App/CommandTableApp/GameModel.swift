import SwiftUI
import CommandCore

/// One shot being played back. `id` grows by one per shot, so TableScene can tell a new shot from the last one.
///
/// The report's polyline is in map world metres and simulated seconds. Playback speed is the App's
/// choice and lives only here: real seconds = simulated seconds / speed.
struct ShotPlayback: Equatable {
    let id: Int
    let report: ShotReport

    /// Simulated seconds played per real second. Every conversion goes through realSeconds / simulatedTime; the
    /// animation must use it too rather than its own copy of this number.
    static let speed = 4.0

    /// Simulated time t, in real seconds of playback.
    static func realSeconds(_ t: Float) -> Double { Double(t) / speed }

    /// The other way: simulated time reached after real seconds of playback, for position(at:) / lastIndex.
    static func simulatedTime(afterReal real: Double) -> Float { Float(real * speed) }

    /// How long the whole flight takes to play.
    var realDuration: Double { Self.realSeconds(report.polyline.duration) }
}

/// The only place that holds game state.
///
/// idle  ->  playing -> finishShot(id) -> idle
///
/// Moves and rejected actions never enter "playing": shownState follows state at once.
/// Invariant: shot == nil ⇒ shownState == state.
@MainActor @Observable
final class GameModel {
    let scenario: Scenario
    private(set) var state: GameState        // truth: what Rules computed
    private(set) var shownState: GameState   // what the scene and the panel read
    private(set) var shot: ShotPlayback?     // the shot being played; nil when idle
    private(set) var lastEvents: [Event] = []
    var selectedTarget: Int? = nil

    /// Whether the table's immersive space is open: UI state, not game state.
    var tableOpen = false
    private var shotCounter = 0

    var isBusy: Bool { shot != nil }

    init(seed: UInt64 = 42) {
        var config = GameConfig.standard
        config.observerMoves = 6
        config.speed = 60
        guard let scenario = Scenario.generate(seed: seed, config: config) else {
            fatalError("seed \(seed) cannot generate a scenario")
        }
        self.scenario = scenario
        let initial = GameState.initial(for: scenario)
        self.state = initial
        self.shownState = initial
    }

    /// Forwards to Rules.apply and makes no rule decisions of its own; rejected actions are stored too.
    /// Ignored while a shot is playing.
    func apply(_ action: Action) {
        guard !isBusy else { return }
        assert(shownState == state, "idle but shownState is behind state")
        let result = Rules.apply(action, to: state, in: scenario)
        state = result.state
        lastEvents = result.events
        if let report = ShotReport(events: result.events) {
            shotCounter += 1
            shot = ShotPlayback(id: shotCounter, report: report)
        } else {
            shownState = state
        }
    }

    /// Called when the shot's animation ends. An old animation's late callback cannot end a newer shot.
    func finishShot(id: Int) {
        guard shot?.id == id else { return }
        shownState = state
        shot = nil
        assert(shownState == state)
    }

    /// Same scenario, back to the opening state.
    func restart() {
        state = GameState.initial(for: scenario)
        shownState = state
        shot = nil
        lastEvents = []
        selectedTarget = nil
    }
}

extension GameModel {
    /// Plays the whole Autoplay.play game on the App's own scenario (6 observer moves), one step at a
    /// time, waiting for each shell to land. Started by the `-autoplay` launch argument.
    ///
    /// Waits by polling isBusy rather than a callback, so GameModel stays free of the animation layer.
    /// The digest differs from the CLI's golden value: the CLI uses the standard 3 moves.
    func runAutoplay(stepPause: Duration = .seconds(1.5)) async {
        restart()
        let steps = Autoplay.play(scenario)              // the whole game at once: pure computation
        for (n, step) in steps.enumerated() {
            if Task.isCancelled { return }
            // Only the table's animation ends a shot: with the table closed, a new shot would never finish.
            guard tableOpen else { return stopAutoplay() }
            if case .fire(let id, _) = step.action { selectedTarget = id }   // highlight the target first
            try? await Task.sleep(for: .milliseconds(600))
            apply(step.action)
            while isBusy {                               // wait for the shell to land
                if Task.isCancelled { return }
                guard tableOpen else { return stopAutoplay() }
                try? await Task.sleep(for: .milliseconds(100))
            }
            // Stepping through apply here must land exactly where core's one-shot replay did; this also
            // catches the App layer touching game state.
            assert(state == step.state, "autoplay step \(n) diverged from core replay")
            try? await Task.sleep(for: stepPause)
        }
        print("autoplay done, digest \(String(state.digest(), radix: 16))")
    }

    /// The table was closed mid-game. TableView's onDisappear already ends a shot in flight; this also
    /// covers a shot fired in the same moment, so the game is never left busy.
    private func stopAutoplay() {
        if let shot { finishShot(id: shot.id) }
        print("autoplay stopped: the table was closed")
    }
}
