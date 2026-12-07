public func asciiCells(_ map: HeightMap) -> Grid2D<Character> {
    let chars = Array(" .:-=+*#%@")

    let maxHeight = map.max()!
    let minHeight = map.min()!

    guard maxHeight != minHeight else {
        return Grid2D<Character>(width: map.width, depth: map.depth, initialValue: " ")
    }

    return Grid2D<Character>(width: map.width, depth: map.depth) { i, j in
            let height = map[i, j]
            var charIndex = Int((height - minHeight) / (maxHeight - minHeight) * Double(chars.count))
            charIndex = max(0, min(chars.count - 1, charIndex))
            return chars[charIndex]
    }
}

public func render(_ cells: Grid2D<Character>) -> [String] {
    var rows: [String] = []
    for j in 0 ..< cells.depth {
        var row = ""
        row.reserveCapacity(cells.width * 2)
        for i in 0 ..< cells.width {
            row.append(cells[i, j])
            row.append(" ")
        }
        rows.append(row)
    }
    return rows
}

public func overlayHidden(_ cells: inout Grid2D<Character>, visibility: Grid2D<Bool>, mark: Character = "~") {
    precondition(cells.width == visibility.width && cells.depth == visibility.depth, "Overlay must fit the size of map")
    for j in 0 ..< cells.depth {
        for i in 0 ..< cells.width where !visibility[i, j] {
            cells[i, j] = mark
        }
    }
}

public func overlayPath(_ cells: inout Grid2D<Character>, map: HeightMap, trajectory: Trajectory,
                        until impact: Impact?, mark: Character = "o") {

    let end = impact.map { $0.segment + 1 } ?? trajectory.states.count

    for state in trajectory.states.prefix(end) {
        let (gi, gj) = map.gridCoordinate(x: state.position.x, z: state.position.z)
        guard gi.isFinite, gj.isFinite else { continue }

        let i = Int(gi.rounded())
        let j = Int(gj.rounded())
        guard (0..<map.width).contains(i), (0..<map.depth).contains(j) else { continue }

        cells[i, j] = mark
    }
}

public func mark(_ cells: inout Grid2D<Character>, at p: GridPoint, _ c: Character) {
    cells[p.i, p.j] = c
}

public func asciiMap (_ map: HeightMap) -> [String] {
    return render(asciiCells(map))
}
