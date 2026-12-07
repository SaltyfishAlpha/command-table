import CommandCore
import Foundation

struct Assessment {
    let impact: Impact?
    let clear: Bool
}

func assess(_ solution: FiringSolution, map: HeightMap, target aim: SIMD3<Double>, hitRadius: Double) -> Assessment {
    let impact = map.firstImpact(of: solution.trajectory)
    let clear = impact.map { horizontalDistance($0.point, aim) <= hitRadius } ?? false
    return Assessment(impact: impact, clear: clear)
}

func horizontalDistance(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
    let dx = a.x - b.x, dz = a.z - b.z
    return (dx * dx + dz * dz).squareRoot()
}

func nearestCell(_ p: SIMD3<Double>, on map: HeightMap) -> GridPoint? {
    let (gi, gj) = map.gridCoordinate(x: p.x, z: p.z)
    let i = Int(gi.rounded()), j = Int(gj.rounded())
    guard (0..<map.width).contains(i), (0..<map.depth).contains(j) else { return nil }
    return GridPoint(i: i, j: j)
}

func format(_ x: Double, _ digits: Int = 1) -> String {
    String(format: "%.\(digits)f", x)
}

func format(_ p: SIMD3<Double>) -> String {
    "(\(format(p.x)), \(format(p.y)), \(format(p.z)))"
}

func describe(_ solution: FiringSolution, label: String, map: HeightMap, target aim: SIMD3<Double>,
              hitRadius: Double) -> [String] {
    let result = assess(solution, map: map, target: aim, hitRadius: hitRadius)
    let degrees = atan(solution.slope) * 180 / Double.pi
    let apex = solution.trajectory.states.map(\.position.y).max() ?? solution.trajectory.states[0].position.y

    var lines = ["\(label) arc: elevation \(format(degrees, 2))°  (slope \(format(solution.slope, 4)))"]
    if let impact = result.impact {
        let cell = nearestCell(impact.point, on: map).map { "cell \($0.i),\($0.j)" } ?? "off map"
        lines.append("  flight time  \(format(impact.time, 2)) s")
        lines.append("  apex         y = \(format(apex)) m")
        lines.append("  impact       \(format(impact.point))  \(cell),  \(format(horizontalDistance(impact.point, aim))) m from target")
    } else {
        lines.append("  flight time  —")
        lines.append("  apex         y = \(format(apex)) m")
        lines.append("  impact       none (leaves the map)")
    }
    lines.append("  result       \(result.clear ? "clear" : "blocked")")
    return lines
}

func arcToDraw(low: FiringSolution?, high: FiringSolution?, map: HeightMap, target aim: SIMD3<Double>,
               hitRadius: Double) -> (solution: FiringSolution, assessment: Assessment)?
{
    let candidates = [low, high].compactMap { $0 }.map { ($0, assess($0, map: map, target: aim, hitRadius: hitRadius)) }
    return candidates.first { $0.1.clear } ?? candidates.first
}

let legend = """
    legend: terrain ' .:-=+*#%@' low → high
            ~ hidden from observer   O observer
            A gun   T target   o shell path   X impact (blocked)
    """
