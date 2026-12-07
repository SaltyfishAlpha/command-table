import Testing
@testable import CommandCore

@Suite("Rules")
struct RulesTests {
    static func scenario(wall: Bool = false, targets: [GridPoint],
                         configure: (inout GameConfig) -> Void = { _ in }) -> Scenario {
        var map = HeightMap(width: 21, depth: 5, cellSize: 10, initialValue: 0)
        if wall { for j in 0..<5 { map[10, j] = 40 } }
        var config = GameConfig()
        config.size = 21
        config.dt = 0.05
        configure(&config)
        return Scenario(seed: 0, config: config, map: map, gun: GridPoint(i: 2, j: 2),
                        observerStart: GridPoint(i: 3, j: 2), targets: targets)
    }

    static let far = GridPoint(i: 17, j: 2)
    static let behindWall = GridPoint(i: 12, j: 2)

    static func checkInvariants(_ s: GameState, _ scenario: Scenario, turns: Int,
                                sourceLocation: SourceLocation = #_sourceLocation) {
        let c = scenario.config, n = scenario.targets.count
        #expect((0...c.ammo).contains(s.ammo), "ammo \(s.ammo)", sourceLocation: sourceLocation)
        #expect((0...c.observerMoves).contains(s.observerMovesLeft),
                "moves \(s.observerMovesLeft)", sourceLocation: sourceLocation)
        #expect(s.destroyed.isSubset(of: s.revealed), "destroyed \(s.destroyed) ⊄ revealed \(s.revealed)",
                sourceLocation: sourceLocation)
        #expect(s.revealed.allSatisfy { (0..<n).contains($0) }, "revealed \(s.revealed)", sourceLocation: sourceLocation)
        #expect((s.outcome == .won) == (s.destroyed.count == n), "outcome \(s.outcome), destroyed \(s.destroyed)",
                sourceLocation: sourceLocation)
        if s.outcome == .lost {
            #expect(s.ammo == 0 && s.destroyed.count < n, "lost with ammo \(s.ammo)", sourceLocation: sourceLocation)
        }
        #expect(s.turn == turns, "turn \(s.turn), successful actions \(turns)", sourceLocation: sourceLocation)
    }

    struct Game {
        let scenario: Scenario
        var state: GameState
        var turns = 0
        var log: [Event] = []

        init(_ scenario: Scenario, state: GameState? = nil) {
            self.scenario = scenario
            self.state = state ?? GameState.initial(for: scenario)
        }

        @discardableResult
        mutating func apply(_ action: Action, sourceLocation: SourceLocation = #_sourceLocation) -> [String] {
            let (next, events) = Rules.apply(action, to: state, in: scenario)
            if case .rejected(let a, _)? = events.first {
                #expect(events.count == 1 && a == action, "\(events)", sourceLocation: sourceLocation)
                #expect(next == state, "rejected action changed the state", sourceLocation: sourceLocation)
            } else {
                turns += 1
            }
            state = next
            log += events
            RulesTests.checkInvariants(state, scenario, turns: turns, sourceLocation: sourceLocation)
            return events.map(RulesTests.describe)
        }
    }

    static func describe(_ e: Event) -> String {
        switch e {
        case .observerMoved(let p, let left): "moved \(p.i),\(p.j) left \(left)"
        case .targetsRevealed(let ids):       "revealed \(ids)"
        case .shotFired(let t, let arc, _, _): "fired \(t) \(arc)"
        case .targetDestroyed(let t):         "destroyed \(t)"
        case .shotBlocked:                    "blocked"
        case .shotMissed:                     "missed"
        case .rejected(_, let reason):        "rejected \(reason)"
        case .won:                            "won"
        case .lost:                           "lost"
        }
    }

    static func lostGame() -> Game {
        var g = Game(scenario(wall: true, targets: [far]) { $0.ammo = 1 })
        g.apply(.moveObserver(to: behindWall))
        g.apply(.fire(at: 0, arc: .low))
        return g
    }

    @Test func moveRejectedWhenGameOver() {
        var g = Self.lostGame()
        #expect(g.state.outcome == .lost)
        #expect(g.apply(.moveObserver(to: GridPoint(i: 5, j: 1))) == ["rejected gameOver"])
    }

    @Test func moveRejectedWithNoMovesLeft() {
        var g = Game(Self.scenario(targets: [Self.far]) { $0.observerMoves = 0 })
        #expect(g.apply(.moveObserver(to: GridPoint(i: 5, j: 1))) == ["rejected noMovesLeft"])
    }

    @Test(arguments: [(21, 2), (-1, 2), (4, -1), (4, 5), (3, 7)])
    func moveRejectedOutOfBounds(i: Int, j: Int) {
        var g = Game(Self.scenario(targets: [Self.far]))
        #expect(g.apply(.moveObserver(to: GridPoint(i: i, j: j))) == ["rejected outOfBounds"])
    }

    @Test func moveRejectedSameCell() {
        var g = Game(Self.scenario(targets: [Self.far]))
        #expect(g.apply(.moveObserver(to: GridPoint(i: 3, j: 2))) == ["rejected sameCell"])
    }

    @Test func moveRejectReasonPriority() {
        var g = Game(Self.scenario(targets: [Self.far]) { $0.observerMoves = 0 })
        #expect(g.apply(.moveObserver(to: GridPoint(i: 99, j: 99))) == ["rejected noMovesLeft"])
        var h = Game(Self.scenario(targets: [Self.far]))
        #expect(h.apply(.moveObserver(to: GridPoint(i: 99, j: 2))) == ["rejected outOfBounds"])
    }

    @Test func moveRevealsTargetBehindWallOnce() {
        var g = Game(Self.scenario(wall: true, targets: [GridPoint(i: 5, j: 1), Self.far]))
        #expect(g.state.revealed == [0], "only the target on this side is visible at start")

        #expect(g.apply(.moveObserver(to: Self.behindWall)) == ["moved 12,2 left 2", "revealed [1]"])
        #expect(g.state.revealed == [0, 1] && g.state.observer == Self.behindWall)

        #expect(g.apply(.moveObserver(to: GridPoint(i: 14, j: 3))) == ["moved 14,3 left 1"])
        #expect(g.state.revealed == [0, 1])
    }

    @Test func moveWithoutNewTargets() {
        var g = Game(Self.scenario(wall: true, targets: [Self.far]))
        #expect(g.apply(.moveObserver(to: GridPoint(i: 4, j: 0))) == ["moved 4,0 left 2"])
        #expect(g.state.revealed.isEmpty && g.state.turn == 1)
    }

    @Test func fireRejectedWhenGameOver() {
        var g = Self.lostGame()
        #expect(g.apply(.fire(at: 0, arc: .high)) == ["rejected gameOver"])
    }

    @Test func fireRejectedWithNoAmmo() {
        var g = Game(Self.scenario(targets: [Self.far]) { $0.ammo = 0 })
        #expect(g.apply(.fire(at: 0, arc: .low)) == ["rejected noAmmo"])
    }

    @Test(arguments: [-1, 1, 7])
    func fireRejectedUnknownTarget(id: Int) {
        var g = Game(Self.scenario(targets: [Self.far]))
        #expect(g.apply(.fire(at: id, arc: .low)) == ["rejected unknownTarget"])
    }

    @Test func fireRejectedAlreadyDestroyed() {
        var g = Game(Self.scenario(targets: [Self.far, GridPoint(i: 17, j: 0)]))
        #expect(g.apply(.fire(at: 0, arc: .low)) == ["fired 0 low", "destroyed 0"])
        #expect(g.apply(.fire(at: 0, arc: .high)) == ["rejected alreadyDestroyed"])
    }

    @Test func fireRejectedNotRevealed() {
        var g = Game(Self.scenario(wall: true, targets: [Self.far]))
        #expect(g.apply(.fire(at: 0, arc: .high)) == ["rejected notRevealed"])
    }

    @Test(arguments: [Arc.low, .high])
    func fireRejectedNoSolutionKeepsAmmo(arc: Arc) {
        var g = Game(Self.scenario(targets: [Self.far]) { $0.speed = 20 })
        let ammo = g.state.ammo
        #expect(g.apply(.fire(at: 0, arc: arc)) == ["rejected noSolution"])
        #expect(g.state.ammo == ammo)
    }

    @Test func fireRejectReasonPriority() {
        var a = Game(Self.scenario(targets: [Self.far]) { $0.ammo = 0 })
        #expect(a.apply(.fire(at: 9, arc: .low)) == ["rejected noAmmo"])
        var b = Game(Self.scenario(wall: true, targets: [Self.far]))
        #expect(b.apply(.fire(at: 9, arc: .low)) == ["rejected unknownTarget"])
        var c = Game(Self.scenario(wall: true, targets: [Self.far]) { $0.speed = 20 })
        #expect(c.apply(.fire(at: 0, arc: .low)) == ["rejected notRevealed"])
    }

    @Test func fireHitsOnFlatGround() throws {
        let s = Self.scenario(targets: [Self.far, GridPoint(i: 17, j: 0)])
        var g = Game(s)
        #expect(g.apply(.fire(at: 0, arc: .low)) == ["fired 0 low", "destroyed 0"])
        #expect(g.state.ammo == s.config.ammo - 1 && g.state.destroyed == [0] && g.state.outcome == .playing)

        let low = try #require(Rules.plan(target: 0, in: s).low)
        #expect(g.log.first == .shotFired(target: 0, arc: .low, solution: low.solution, impact: low.impact))
    }

    @Test func wallBlocksLowArcHighArcHits() throws {
        let s = Self.scenario(wall: true, targets: [Self.far, GridPoint(i: 17, j: 0)])
        var g = Game(s)
        g.apply(.moveObserver(to: Self.behindWall))
        #expect(g.state.revealed == [0, 1])

        #expect(g.apply(.fire(at: 0, arc: .low)) == ["fired 0 low", "blocked"])
        #expect(g.state.destroyed.isEmpty && g.state.ammo == s.config.ammo - 1)
        let blockedAt = try #require(g.log.last.flatMap { if case .shotBlocked(let p) = $0 { p } else { nil } })
        #expect(blockedAt.x < 0 && blockedAt.x > -10 && blockedAt.y > 0, "blocked on the wall's near slope: \(blockedAt)")

        #expect(g.apply(.fire(at: 0, arc: .high)) == ["fired 0 high", "destroyed 0"])
        #expect(g.state.destroyed == [0] && g.state.ammo == s.config.ammo - 2)
    }

    @Test func collateralDestroysNeighbourInIdOrder() {
        var g = Game(Self.scenario(targets: [GridPoint(i: 18, j: 2), Self.far, GridPoint(i: 17, j: 0)]) {
            $0.hitRadius = 12
        })
        #expect(g.apply(.fire(at: 1, arc: .low)) == ["fired 1 low", "destroyed 0", "destroyed 1"])
        #expect(g.state.destroyed == [0, 1] && g.state.outcome == .playing)
    }

    @Test func collateralOnUnrevealedTargetRevealsIt() {
        let s = Self.scenario(targets: [Self.far, GridPoint(i: 18, j: 2), GridPoint(i: 17, j: 0)]) {
            $0.hitRadius = 12
        }
        let start = GameState(observer: s.observerStart, observerMovesLeft: 3, ammo: 5,
                              revealed: [0], destroyed: [], turn: 0, outcome: .playing)
        var g = Game(s, state: start)
        #expect(g.apply(.fire(at: 0, arc: .low)) == ["fired 0 low", "destroyed 0", "destroyed 1"])
        #expect(g.state.revealed == [0, 1] && g.state.destroyed == [0, 1])
    }

    @Test func alreadyDestroyedNeighbourIsNotDestroyedAgain() {
        let s = Self.scenario(targets: [Self.far, GridPoint(i: 18, j: 2), GridPoint(i: 17, j: 0)]) {
            $0.hitRadius = 12
        }
        var g = Game(s, state: GameState(observer: s.observerStart, observerMovesLeft: 3, ammo: 5,
                                         revealed: [0, 1, 2], destroyed: [1], turn: 0, outcome: .playing))
        #expect(g.apply(.fire(at: 0, arc: .low)) == ["fired 0 low", "destroyed 0"])
        #expect(g.state.destroyed == [0, 1])
    }

    @Test func destroyingLastTargetWins() {
        var g = Game(Self.scenario(targets: [Self.far]))
        #expect(g.apply(.fire(at: 0, arc: .low)) == ["fired 0 low", "destroyed 0", "won"])
        #expect(g.state.outcome == .won)
        #expect(g.apply(.fire(at: 0, arc: .low)) == ["rejected gameOver"])
        #expect(g.apply(.moveObserver(to: GridPoint(i: 5, j: 1))) == ["rejected gameOver"])
    }

    @Test func lastShotOnLastTargetIsWinNotLoss() {
        var g = Game(Self.scenario(targets: [Self.far]) { $0.ammo = 1 })
        #expect(g.apply(.fire(at: 0, arc: .low)) == ["fired 0 low", "destroyed 0", "won"])
        #expect(g.state.outcome == .won && g.state.ammo == 0)
    }

    @Test func runningOutOfAmmoLoses() {
        var g = Self.lostGame()
        #expect(Array(g.log.map(Self.describe).suffix(3)) == ["fired 0 low", "blocked", "lost"])
        #expect(g.state.outcome == .lost && g.state.ammo == 0)
        #expect(g.apply(.fire(at: 0, arc: .high)) == ["rejected gameOver"])
        #expect(g.apply(.moveObserver(to: GridPoint(i: 14, j: 2))) == ["rejected gameOver"])
    }

    @Test func sameActionsSameResult() {
        let s = Self.scenario(wall: true, targets: [Self.far, GridPoint(i: 15, j: 0), GridPoint(i: 19, j: 4)])
        let actions: [Action] = [
            .fire(at: 0, arc: .low), .moveObserver(to: Self.behindWall), .fire(at: 0, arc: .low),
            .fire(at: 0, arc: .high), .moveObserver(to: GridPoint(i: 16, j: 3)), .fire(at: 2, arc: .high),
        ]
        func run() -> Game {
            var g = Game(s)
            for a in actions { g.apply(a) }
            return g
        }
        let a = run(), b = run()
        #expect(a.state == b.state)
        #expect(a.log == b.log)
        #expect(a.state.digest() == b.state.digest())
    }

    @Test(arguments: [UInt64(1), 2024])
    func randomActionsKeepInvariants(seed: UInt64) {
        let s = Self.scenario(wall: true, targets: [Self.far, GridPoint(i: 15, j: 0), GridPoint(i: 19, j: 4)])
        var rng = SplitMix64(seed: seed)
        var g = Game(s)
        var successes = 0
        for _ in 0..<50 {
            let action: Action
            if rng.next() % 2 == 0 {
                action = .moveObserver(to: GridPoint(i: rng.nextInt(from: -2, to: 23), j: rng.nextInt(from: -2, to: 23)))
            } else {
                action = .fire(at: rng.nextInt(from: -1, to: 4), arc: rng.next() % 2 == 0 ? .low : .high)
            }
            let before = g.state
            let events = g.apply(action)
            if !(events.first?.hasPrefix("rejected") ?? false) { successes += 1 }
            if before.outcome != .playing { #expect(events == ["rejected gameOver"]) }
        }
        #expect(successes > 0, "no action succeeded")
    }
}
