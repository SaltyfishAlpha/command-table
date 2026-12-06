public func asciiMap (_ map: HeightMap) -> [String] {
    let chars = Array(" .:-=+*#%@")
    var result: [String] = []

    let maxHeight = map.max()!
    let minHeight = map.min()!
    
    guard maxHeight != minHeight else {
        let row = String(repeating: "\(chars[0]) ", count: map.width)
        return Array(repeating: row, count: map.depth)
    }

    for z in 0..<map.depth {
        var row: String = ""
        for x in 0..<map.width {
            let height = map[x, z]
            var charIndex = Int((height - minHeight) / (maxHeight - minHeight) * Double(chars.count))
            charIndex = max(0, min(chars.count - 1, charIndex))
            row.append(chars[charIndex])
            row.append(" ")
        }
        result.append(row)
    }

    return result
}
