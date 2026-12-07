public struct GameState: Sendable, Equatable {
    public internal(set) var observer: GridPoint
    public internal(set) var observerMovesLeft: Int
    public internal(set) var ammo: Int
    public internal(set) var revealed: Set<Int>
    public internal(set) var destroyed: Set<Int>
    public internal(set) var turn: Int
    public internal(set) var outcome: Outcome

    public static func initial(for scenario: Scenario) -> GameState {
        let config = scenario.config
        let start = scenario.observerStart
        let revealed = Set(scenario.targets.indices.filter { id in
            Viewshed.hasLineOfSight(on: scenario.map, from: start, eyeHeight: config.eyeHeight,
                                    to: scenario.targets[id], targetHeight: config.targetHeight)
        })
        return GameState(observer: start, observerMovesLeft: config.observerMoves, ammo: config.ammo,
                         revealed: revealed, destroyed: [], turn: 0, outcome: .playing)
    }

    public func digest() -> UInt64 {
        var h: UInt64 = 0
        func feed(_ x: Int) { h = SplitMix64.mix(h ^ UInt64(bitPattern: Int64(x))) }
        func feed(_ set: Set<Int>) {
            feed(set.count)
            set.sorted().forEach { feed($0) }
        }

        feed(observer.i)
        feed(observer.j)
        feed(observerMovesLeft)
        feed(ammo)
        feed(turn)
        feed(outcome.code)
        feed(revealed)
        feed(destroyed)
        return h
    }
}

public enum Outcome: Sendable, Equatable {
    case playing, won, lost

    var code: Int {
        switch self {
        case .playing: 0
        case .won: 1
        case .lost: 2
        }
    }
}
