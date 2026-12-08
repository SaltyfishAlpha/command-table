import Testing
@testable import CommandCore

@Suite("ShotReport")
struct ShotReportTests {
    /// Every fire step of seed 42's autoplay game, in order.
    static func fireSteps() throws -> [Autoplay.Step] {
        let (_, steps) = try #require(AutoplayTests.seed42)
        return steps.filter { if case .fire = $0.action { true } else { false } }
    }

    static func shotFired(_ events: [Event]) throws -> (event: Event, impact: Impact?) {
        guard case .shotFired(_, _, _, let impact)? = events.first, let first = events.first else {
            throw ShotReportTestError.notAShot(events)
        }
        return (first, impact)
    }

    enum ShotReportTestError: Error { case notAShot([Event]) }

    @Test func nilForNonShotEvents() throws {
        let s = RulesTests.scenario(wall: true, targets: [RulesTests.far])
        let moved = Rules.apply(.moveObserver(to: RulesTests.behindWall), to: .initial(for: s), in: s).events
        #expect(moved.first.map { if case .observerMoved = $0 { true } else { false } } == true)
        #expect(ShotReport(events: moved) == nil)

        let rejected = Rules.apply(.fire(at: 0, arc: .low), to: .initial(for: s), in: s).events
        #expect(rejected == [.rejected(.fire(at: 0, arc: .low), .notRevealed)])
        #expect(ShotReport(events: rejected) == nil)

        #expect(ShotReport(events: []) == nil)
    }

    @Test func destroyedFromRealFire() throws {
        let step = try #require(try Self.fireSteps().first)
        guard case .fire(let id, let arc) = step.action else { Issue.record("not a fire"); return }
        let impact = try #require(try Self.shotFired(step.events).impact)

        let report = try #require(ShotReport(events: step.events))
        #expect(report.target == id)
        #expect(report.arc == arc)
        #expect(report.landing == .destroyed([id]))
        #expect(report.landingPoint == impact.point)
        #expect(report.polyline.points.last == SIMD3<Float>(impact.point))
        #expect(report.polyline.duration == Float(impact.time))
    }

    @Test func wonIsIgnoredByLanding() throws {
        let step = try #require(try Self.fireSteps().last)
        #expect(step.events.last == .won)
        guard case .fire(let id, _) = step.action else { Issue.record("not a fire"); return }
        #expect(ShotReport(events: step.events)?.landing == .destroyed([id]))
    }

    @Test func blockedAndMissed() throws {
        let step = try #require(try Self.fireSteps().first)
        let (fired, impact) = try Self.shotFired(step.events)
        let point = try #require(impact).point

        let blocked = try #require(ShotReport(events: [fired, .shotBlocked(at: point)]))
        #expect(blocked.landing == .blocked)
        #expect(blocked.landingPoint == point)

        let missed = try #require(ShotReport(events: [fired, .shotMissed, .lost]))
        #expect(missed.landing == .missed)
    }

    @Test func missedWithoutImpactLandsOnLastPoint() throws {
        // A real solution with the impact dropped: the marker goes on the polyline's last point.
        let step = try #require(try Self.fireSteps().first)
        guard case .shotFired(let target, let arc, let solution, _)? = step.events.first else {
            Issue.record("not a shot"); return
        }
        let report = try #require(ShotReport(events: [.shotFired(target: target, arc: arc, solution: solution, impact: nil),
                                                      .shotMissed]))
        #expect(report.landing == .missed)
        #expect(report.polyline.points.last == SIMD3<Float>(solution.trajectory.states.last!.position))
        #expect(report.landingPoint == SIMD3<Double>(report.polyline.points.last!))
    }

    @Test func multipleDestroyedKeepOrder() throws {
        let step = try #require(try Self.fireSteps().first)
        let (fired, _) = try Self.shotFired(step.events)
        let report = ShotReport(events: [fired, .targetDestroyed(2), .targetDestroyed(0)])
        #expect(report?.landing == .destroyed([2, 0]))
    }

    @Test func strideIsPassedToPolyline() throws {
        let step = try #require(try Self.fireSteps().first)
        guard case .shotFired(_, _, let solution, let impact)? = step.events.first else {
            Issue.record("not a shot"); return
        }
        for stride in [1, 5, 9] {
            #expect(ShotReport(events: step.events, stride: stride)?.polyline
                    == ArcPolyline(trajectory: solution.trajectory, impact: impact, stride: stride), "stride \(stride)")
        }
    }
}
