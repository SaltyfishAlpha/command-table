import Testing
@testable import CommandCore

@Suite("Autoplay")
struct AutoplayTests {
    static func replay(_ steps: [Autoplay.Step], in s: Scenario,
                       sourceLocation: SourceLocation = #_sourceLocation) -> GameState {
        var state = GameState.initial(for: s)
        for (k, step) in steps.enumerated() {
            let r = Rules.apply(step.action, to: state, in: s)
            #expect(r.events == step.events, "step \(k) events differ on replay", sourceLocation: sourceLocation)
            #expect(r.state == step.state, "step \(k) state differs on replay", sourceLocation: sourceLocation)
            state = r.state
            RulesTests.checkInvariants(step.state, s, turns: k + 1, sourceLocation: sourceLocation)
        }
        return steps.last?.state ?? state
    }

    static func isRejected(_ events: [Event]) -> Bool {
        if case .rejected? = events.first { true } else { false }
    }

    static let seed42: (scenario: Scenario, steps: [Autoplay.Step])? = {
        guard let s = Scenario.generate(seed: 42) else { return nil }
        return (s, Autoplay.play(s))
    }()

    @Test func seed42Wins() throws {
        let (s, steps) = try #require(Self.seed42)
        let final = Self.replay(steps, in: s)
        #expect(final.outcome == .won)
        #expect(s.config.ammo - final.ammo <= s.config.ammo)
        #expect(steps.last.map { $0.events.last == .won } == true)
    }
    
    @Test func seed42GoldenDigest() throws {
        let (s, steps) = try #require(Self.seed42)
        #expect(Self.replay(steps, in: s).digest() == 0x8fbb_a87e_75ce_1821)
    }

    @Test func seed42NeverRejected() throws {
        let (_, steps) = try #require(Self.seed42)
        for (k, step) in steps.enumerated() {
            #expect(!Self.isRejected(step.events), "step \(k): \(step.action) → \(step.events)")
        }
    }

    @Test func playIsDeterministic() throws {
        let (s, steps) = try #require(Self.seed42)
        let again = Autoplay.play(s)
        #expect(again.map(\.action) == steps.map(\.action))
        #expect(again.map(\.events) == steps.map(\.events))
        #expect(again.map(\.state) == steps.map(\.state))
    }

    @Test func stepStatesAdvanceOneTurnEach() throws {
        let (s, steps) = try #require(Self.seed42)
        #expect(steps.map(\.state.turn) == Array(1...steps.count))
        #expect(steps.last?.state.outcome == .won)
        #expect(steps.dropLast().allSatisfy { $0.state.outcome == .playing })
        var previous = GameState.initial(for: s)
        for step in steps {
            switch step.action {
            case .fire: #expect(step.state.ammo == previous.ammo - 1)
            case .moveObserver(let p):
                #expect(step.state.observer == p && step.state.observerMovesLeft == previous.observerMovesLeft - 1)
            }
            previous = step.state
        }
    }

    @Test func winsMostGeneratedScenarios() {
        var lost: [String] = []
        var played = 0
        for (seed, s) in ScenarioTests.generated {
            guard let s else { continue }
            played += 1
            let steps = Autoplay.play(s)
            #expect(steps.allSatisfy { !Self.isRejected($0.events) }, "seed \(seed) produced a rejected action")
            let final = Self.replay(steps, in: s)
            if final.outcome != .won {
                lost.append("seed \(seed): \(final.outcome), destroyed \(final.destroyed.sorted()), "
                            + "actions \(steps.map(\.action))")
            }
        }
        #expect(played - lost.count >= 7, "won \(played - lost.count) of \(played); lost:\n\(lost.joined(separator: "\n"))")
    }

    @Test func firesLowArcWhenItIsClear() {
        let s = RulesTests.scenario(targets: [RulesTests.far])
        #expect(Autoplay.nextAction(for: .initial(for: s), in: s) == .fire(at: 0, arc: .low))
    }

    @Test func firesHighArcWhenLowIsBlocked() {
        let s = RulesTests.scenario(wall: true, targets: [RulesTests.far])
        let moved = Rules.apply(.moveObserver(to: RulesTests.behindWall), to: .initial(for: s), in: s).state
        #expect(moved.revealed == [0])
        #expect(Autoplay.nextAction(for: moved, in: s) == .fire(at: 0, arc: .high))
    }

    @Test func skipsTargetsWithoutClearArc() {
        let s = RulesTests.scenario(targets: [RulesTests.far, GridPoint(i: 5, j: 2)]) { $0.speed = 25 }
        #expect(Autoplay.nextAction(for: .initial(for: s), in: s) == .fire(at: 1, arc: .low))
    }

    @Test func movesToFirstCellSeeingMostHiddenTargets() throws {
        let s = RulesTests.scenario(wall: true, targets: [RulesTests.far, GridPoint(i: 14, j: 0)])
        let state = GameState.initial(for: s)
        #expect(state.revealed.isEmpty)

        guard case .moveObserver(let c)? = Autoplay.nextAction(for: state, in: s) else {
            Issue.record("expected a move"); return
        }
        func seen(_ p: GridPoint) -> Int { s.targets.indices.filter { Rules.canSee(target: $0, from: p, in: s) }.count }
        let cells = (0..<s.map.depth).flatMap { j in (0..<s.map.width).map { i in GridPoint(i: i, j: j) } }
        let most = cells.map(seen).max()!
        #expect(most == 2)
        #expect(c == cells.first { seen($0) == most }, "moved to \(c)")
    }

    @Test func nilWhenNothingToDo() {
        let s = RulesTests.scenario(wall: true, targets: [RulesTests.far]) { $0.observerMoves = 0 }
        #expect(Autoplay.nextAction(for: .initial(for: s), in: s) == nil)
        #expect(Autoplay.play(s).isEmpty)
    }

    @Test func nilWhenGameIsOver() {
        let g = RulesTests.lostGame()
        #expect(Autoplay.nextAction(for: g.state, in: g.scenario) == nil)
    }

    @Test func playStopsAtMaxTurns() {
        let s = RulesTests.scenario(targets: [RulesTests.far, GridPoint(i: 17, j: 0)])
        let one = Autoplay.play(s, maxTurns: 1)
        #expect(one.count == 1)
        #expect(one.first?.state.outcome == .playing, "stopped by maxTurns, not by the game ending")
        #expect(Autoplay.play(s, maxTurns: 0).isEmpty)
    }
}
