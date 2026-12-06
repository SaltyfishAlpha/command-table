import CommandCore
import Foundation

struct Options {
    var seed: UInt64 = 42
    var size: Int = 32
}

let usage = """
    usage: commandcli [--seed N] [--size N]
      --seed N   seed, default by 42
      --size N   size, default by 32
      --help     help
    """

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n\n\(usage)\n".utf8))
    exit(1)
}

func parseOptions(_ arguments: ArraySlice<String>) -> Options {
    var options = Options()
    var iterator = arguments.makeIterator()

    while let arg = iterator.next() {
        let parts = arg.split(separator: "=", maxSplits: 1).map(String.init)
        let flag = parts[0]

        func value() -> String {
            if parts.count == 2 { return parts[1] }
            guard let next = iterator.next() else { fail("\(flag) needs a value") }
            return next
        }

        switch flag {
        case "--seed":
            let raw = value()
            guard let seed = UInt64(raw) else { fail("--seed must be positive, get '\(raw)'") }
            options.seed = seed
        case "--size":
            let raw = value()
            guard let size = Int(raw), size >= 2 else { fail("--size must be at least 2, get '\(raw)'") }
            options.size = size
        case "--help", "-h":
            print(usage)
            exit(0)
        default:
            fail("unknown '\(arg)'")
        }
    }
    return options
}

let args = CommandLine.arguments.dropFirst()
let options = parseOptions(args)


let generator = TerrainGenerator(
    seed: options.seed, octaves: 4, baseFrequency: 0.08,
    persistence: 0.5, lacunarity: 2.0, maxHeight: 100.0
)
let map = generator.generate(width: options.size, depth: options.size, cellSize: 1.0)

for row in asciiMap(map) {
    print(row)
}

let highest = map.highestPoint()
let lowest = map.lowestPoint()
let worldcoordHighest = map.worldCoordinate(i: highest.i, j: highest.j)
let worldcoordLowest = map.worldCoordinate(i: lowest.i, j: lowest.j)

print("")
print("seed: \(options.seed)  size: \(options.size)×\(options.size)")
print("highest: \(highest), \(worldcoordHighest), h = \(map[highest.i, highest.j])")
print("lowest:  \(lowest), \(worldcoordLowest), h = \(map[lowest.i, lowest.j])")

