public enum Action: Sendable, Equatable {
    case moveObserver(to: GridPoint)
    case fire(at: Int, arc: Arc)
}
public enum Arc: Sendable, Equatable { 
    case low, high
}

public enum Event: Sendable, Equatable {
    case observerMoved(to: GridPoint, movesLeft: Int)
    case targetsRevealed([Int])
    case shotFired(target: Int, arc: Arc, solution: FiringSolution, impact: Impact?)
    case targetDestroyed(Int)
    case shotBlocked(at: SIMD3<Double>)
    case shotMissed
    case rejected(Action, RejectReason)
    case won
    case lost
}

public enum RejectReason: Sendable, Equatable {
    case gameOver, noMovesLeft, outOfBounds, sameCell
    case noAmmo, unknownTarget, notRevealed, alreadyDestroyed, noSolution
}