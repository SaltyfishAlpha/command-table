/// How one shot ended, read off the events `Rules.apply(.fire)` returns.
public enum Landing: Sendable, Equatable {
    case destroyed([Int])
    case blocked
    case missed
}

/// The four things the App needs from a shot: the arc to draw, how it ended, where to put the marker,
/// and which target it was aimed at. Pure data shaping, so it lives in core where it can be tested.
///
/// A fire's events always look like
/// `[shotFired, (targetDestroyed × 1… | shotBlocked | shotMissed), (won | lost)?]`.
public struct ShotReport: Sendable, Equatable {
    public let target: Int
    public let arc: Arc
    public let polyline: ArcPolyline
    public let landing: Landing
    /// Where the marker goes (map world coordinates, metres): impact.point when there is an impact,
    /// otherwise polyline.points.last.
    public let landingPoint: SIMD3<Double>

    /// nil when the first event is not shotFired (a move, or a rejected action).
    public init?(events: [Event], stride: Int = 5) {
        guard case .shotFired(let target, let arc, let solution, let impact)? = events.first else { return nil }
        let polyline = ArcPolyline(trajectory: solution.trajectory, impact: impact, stride: stride)

        var destroyed: [Int] = []
        var blocked = false
        for event in events {
            switch event {
            case .targetDestroyed(let id): destroyed.append(id)
            case .shotBlocked: blocked = true
            default: break
            }
        }

        self.target = target
        self.arc = arc
        self.polyline = polyline
        self.landing = !destroyed.isEmpty ? .destroyed(destroyed) : (blocked ? .blocked : .missed)
        self.landingPoint = impact?.point ?? SIMD3<Double>(polyline.points[polyline.points.count - 1])
    }
}
