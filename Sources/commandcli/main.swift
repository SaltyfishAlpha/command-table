import CommandCore

let options = validate(parseOptions(CommandLine.arguments.dropFirst()))
let config = options.config

if options.autoplay {
    runAutoplay(seed: options.seed, config: config)
} else {
    let map = TerrainGenerator(seed: options.seed, octaves: config.octaves, baseFrequency: config.baseFrequency,
                               persistence: config.persistence, lacunarity: config.lacunarity,
                               maxHeight: config.maxHeight)
        .generate(width: config.size, depth: config.size, cellSize: config.cellSize)
    var cells = asciiCells(map)
    print("seed: \(options.seed)  size: \(config.size)×\(config.size)  cell: \(format(config.cellSize)) m")

    if let observer = options.observer {
        let vis = Viewshed.compute(on: map, observer: observer,
                                   eyeHeight: config.eyeHeight, targetHeight: config.targetHeight)
        overlayHidden(&cells, visibility: vis)
        print("visible: \(vis.filter { $0 }.count) / \(vis.width * vis.depth) cells")
    }

    if let gun = options.gun, let target = options.target {
        let muzzle = map.surfacePoint(at: gun, height: config.muzzleHeight)
        let aim = map.surfacePoint(at: target, height: 0)
        let (low, high) = FiringSolver.solve(from: muzzle, to: aim, speed: config.speed,
                                             model: BallisticModel(drag: config.drag), dt: config.dt)
        if low == nil && high == nil { print("no firing solution (too close or out of range)") }
        for (label, sol) in [("low", low), ("high", high)] {
            guard let sol else { print("\(label) arc: no solution"); continue }
            describe(sol, label: label, map: map, target: aim, hitRadius: config.hitRadius).forEach { print($0) }
        }
        if let (sol, result) = arcToDraw(low: low, high: high, map: map, target: aim, hitRadius: config.hitRadius) {
            overlayPath(&cells, map: map, trajectory: sol.trajectory, until: result.impact)
            if !result.clear, let impact = result.impact, let cell = nearestCell(impact.point, on: map) {
                mark(&cells, at: cell, "X")
            }
        }
    }

    if let gun = options.gun { mark(&cells, at: gun, "A") }
    if let target = options.target { mark(&cells, at: target, "T") }
    if let observer = options.observer { mark(&cells, at: observer, "O") }

    print("")
    render(cells).forEach { print($0) }
    print("")
    print(legend)
}
