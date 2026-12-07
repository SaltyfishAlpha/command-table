import CommandCore
import Foundation

struct Options {
    var seed: UInt64 = 42
    var size = GameConfig.standard.size
    var observer: GridPoint?
    var gun: GridPoint?
    var target: GridPoint?
    var speed = GameConfig.standard.speed
    var drag = GameConfig.standard.drag
    var autoplay = false

    var config: GameConfig {
        var c = GameConfig()
        c.size = size
        c.speed = speed
        c.drag = drag
        return c
    }
}

let usage = """
    usage: commandcli [--seed N] [--size N] [--observer i,j] [--gun i,j --target i,j] [--speed V] [--drag K]
           commandcli --autoplay [--seed N] [--size N] [--speed V] [--drag K]
      --seed N          terrain seed, default 42
      --size N          map is N×N cells (N ≥ 2, ≥ 8 with --autoplay), default \(GameConfig.standard.size)
      --observer i,j    overlay the viewshed from cell (i, j)
      --gun i,j         gun position; must be given together with --target
      --target i,j      target position; must be given together with --gun
      --speed V         muzzle speed in m/s (> 0), default \(format(GameConfig.standard.speed, 0))
      --drag K          linear drag coefficient in 1/s (≥ 0), default \(format(GameConfig.standard.drag, 0))
      --autoplay        generate a scenario from the seed and let the greedy autoplayer finish it
      --help            show this help
    """

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n\n\(usage)\n".utf8))
    exit(1)
}

func parseGridPoint(_ text: String) -> GridPoint? {
    let parts = text.split(separator: ",", omittingEmptySubsequences: false)
    guard parts.count == 2,
          let i = Int(parts[0].trimmingCharacters(in: .whitespaces)),
          let j = Int(parts[1].trimmingCharacters(in: .whitespaces))
    else { return nil }
    return GridPoint(i: i, j: j)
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

        func point() -> GridPoint {
            let raw = value()
            guard let p = parseGridPoint(raw) else { fail("\(flag) must be i,j (two integers), got '\(raw)'") }
            return p
        }

        func number() -> Double {
            let raw = value()
            guard let x = Double(raw), x.isFinite else { fail("\(flag) must be a finite number, got '\(raw)'") }
            return x
        }

        switch flag {
        case "--seed":
            let raw = value()
            guard let seed = UInt64(raw) else { fail("--seed must be a non-negative integer, got '\(raw)'") }
            options.seed = seed
        case "--size":
            let raw = value()
            guard let size = Int(raw), size >= 2 else { fail("--size must be at least 2, got '\(raw)'") }
            options.size = size
        case "--observer":
            options.observer = point()
        case "--gun":
            options.gun = point()
        case "--target":
            options.target = point()
        case "--speed":
            options.speed = number()
        case "--drag":
            options.drag = number()
        case "--autoplay":
            guard parts.count == 1 else { fail("--autoplay takes no value") }
            options.autoplay = true
        case "--help", "-h":
            print(usage)
            exit(0)
        default:
            fail("unknown argument '\(arg)'")
        }
    }
    return options
}

func validate(_ options: Options) -> Options {
    if options.autoplay {
        if options.observer != nil || options.gun != nil || options.target != nil {
            fail("--autoplay places its own gun, observer and targets; drop --observer/--gun/--target")
        }
        if options.size < 8 { fail("--size must be at least 8 with --autoplay, got \(options.size)") }
    }
    if (options.gun == nil) != (options.target == nil) {
        fail("--gun and --target must be given together")
    }
    if !(options.speed > 0) { fail("--speed must be greater than 0, got \(options.speed)") }
    if !(options.drag >= 0) { fail("--drag must be at least 0, got \(options.drag)") }

    let named: [(String, GridPoint?)] = [("--observer", options.observer), ("--gun", options.gun), ("--target", options.target)]
    for (flag, p) in named {
        guard let p else { continue }
        if !(0..<options.size).contains(p.i) || !(0..<options.size).contains(p.j) {
            fail("\(flag) \(p.i),\(p.j) is outside the map; i and j must be in 0..<\(options.size)")
        }
    }
    if let gun = options.gun, gun == options.target {
        fail("--gun and --target must be different cells")
    }
    return options
}
