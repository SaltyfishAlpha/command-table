/// A shell's flight thinned to every `stride`-th trajectory state, plus its end point.
/// 
/// - `points.count == times.count >= 1`: every sample has a time.
/// - `times[0] == 0`: time 0 is at the muzzle.
/// - `times` is strictly increasing (when the end falls on a sample time it replaces that sample).
/// - `points.last` is the end: `impact.point` when there is an impact, otherwise the trajectory's last state.
public struct ArcPolyline: Sendable, Equatable {
    public let points: [SIMD3<Float>]
    public let times: [Float]

    public init(trajectory: Trajectory, impact: Impact?, stride: Int = 5) {
        precondition(stride >= 1, "stride must be at least 1")
        let states = trajectory.states
        let end = impact?.segment ?? (states.count - 1)

        var points: [SIMD3<Float>] = []
        var times: [Float] = []
        for k in Swift.stride(from: 0, through: end, by: stride) {
            points.append(SIMD3<Float>(states[k].position))
            times.append(Float(Double(k) * trajectory.dt))
        }

        let (lastPoint, lastTime): (SIMD3<Float>, Float) = if let impact {
            (SIMD3<Float>(impact.point), Float(impact.time))
        } else {
            (SIMD3<Float>(states[states.count - 1].position), Float(Double(states.count - 1) * trajectory.dt))
        }
        if lastTime == times.last {
            points[points.count - 1] = lastPoint
            times[times.count - 1] = lastTime
        } else {
            points.append(lastPoint)
            times.append(lastTime)
        }

        self.points = points
        self.times = times
    }

    /// For tests: a polyline built by hand. Same shape rules as the trajectory init.
    init(points: [SIMD3<Float>], times: [Float]) {
        precondition(!points.isEmpty && points.count == times.count, "need as many times as points, at least one")
        precondition(times[0] == 0, "time 0 must be the first sample")
        precondition(zip(times, times.dropFirst()).allSatisfy { $0 < $1 }, "times must be strictly increasing")
        self.points = points
        self.times = times
    }
}

extension ArcPolyline {
    /// Total flight time in seconds: times.last.
    public var duration: Float { times[times.count - 1] }

    /// The largest k with times[k] <= t. Returns 0 when t is before times[0], count − 1 when t >= duration.
    /// Binary search: called every frame, and the invariant reads clearer than a scan.
    public func lastIndex(atOrBefore t: Float) -> Int {
        precondition(t.isFinite, "t must be finite")
        let n = times.count
        if t >= times[n - 1] { return n - 1 }
        if t < times[0] { return 0 }
        var lo = 0, hi = n - 1          // invariant: times[lo] <= t < times[hi]
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if times[mid] <= t { lo = mid } else { hi = mid }
        }
        return lo
    }

    /// Position at time t, linearly interpolated between neighbouring samples; clamped to the
    /// first and last points outside [times[0], duration]
    public func position(at t: Float) -> SIMD3<Float> {
        let k = lastIndex(atOrBefore: t)
        if k == points.count - 1 { return points[k] }      // includes t >= duration
        if t <= times[0] { return points[0] }              // includes t < 0
        let f = (t - times[k]) / (times[k + 1] - times[k]) // > 0 denominator: times strictly increasing
        return points[k] + (points[k + 1] - points[k]) * f
    }
}
