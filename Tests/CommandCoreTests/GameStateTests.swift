import Testing
@testable import CommandCore

@Suite("GameState")
struct GameStateTests {
    @Test func initialOfGeneratedScenario() throws {
        let s = try #require(ScenarioTests.generated.lazy.compactMap(\.scenario).first)
        let state = GameState.initial(for: s)
        #expect(state.observer == s.observerStart)
        #expect(state.observerMovesLeft == s.config.observerMoves)
        #expect(state.ammo == s.config.ammo)
        #expect(state.revealed.isEmpty)
        #expect(state.destroyed.isEmpty)
        #expect(state.turn == 0)
        #expect(state.outcome == .playing)
    }

    @Test func initialRevealsWhatTheObserverSees() {
        var map = HeightMap(width: 12, depth: 5, cellSize: 10, initialValue: 0)
        for j in 0..<5 { map[6, j] = 50 }
        var config = GameConfig()
        config.size = 12
        config.ammo = 4
        config.observerMoves = 2
        let s = Scenario(seed: 0, config: config, map: map, gun: GridPoint(i: 0, j: 2),
                         observerStart: GridPoint(i: 1, j: 2),
                         targets: [GridPoint(i: 4, j: 1), GridPoint(i: 10, j: 3)])

        let state = GameState.initial(for: s)
        #expect(state.revealed == [0])
        #expect(state.destroyed.isEmpty)
        #expect(state.ammo == 4 && state.observerMovesLeft == 2)
        #expect(state.observer == s.observerStart && state.turn == 0 && state.outcome == .playing)
    }

    static let base = GameState(observer: GridPoint(i: 3, j: 7), observerMovesLeft: 2, ammo: 4,
                                revealed: [0, 2], destroyed: [2], turn: 3, outcome: .playing)

    @Test func equalStatesHaveEqualDigests() {
        var copy = Self.base
        copy.revealed = [2, 0]
        #expect(copy == Self.base)
        #expect(copy.digest() == Self.base.digest())
    }

    @Test(arguments: 0..<9)
    func changingOneFieldChangesDigest(field: Int) {
        var s = Self.base
        switch field {
        case 0: s.observer = GridPoint(i: 4, j: 7)
        case 1: s.observer = GridPoint(i: 3, j: 8)
        case 2: s.observerMovesLeft = 1
        case 3: s.ammo = 3
        case 4: s.turn = 4
        case 5: s.outcome = .won
        case 6: s.outcome = .lost
        case 7: s.revealed.insert(1)
        default: s.destroyed.insert(0)
        }
        #expect(s != Self.base)
        #expect(s.digest() != Self.base.digest(), "field \(field)")
    }

    @Test func setBoundaryIsPartOfDigest() {
        var a = Self.base, b = Self.base
        a.revealed = [1, 2]; a.destroyed = []
        b.revealed = [1];    b.destroyed = [2]
        #expect(a.digest() != b.digest())
    }

    @Test func swappingObserverCoordinatesChangesDigest() {
        var s = Self.base
        s.observer = GridPoint(i: 7, j: 3)
        #expect(s.digest() != Self.base.digest())
    }

    @Test func initialIsDeterministic() throws {
        let s = try #require(ScenarioTests.generated.lazy.compactMap(\.scenario).first)
        #expect(GameState.initial(for: s) == GameState.initial(for: s))
    }
}
