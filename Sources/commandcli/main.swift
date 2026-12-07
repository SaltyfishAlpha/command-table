import CommandCore

let options = validate(parseOptions(CommandLine.arguments.dropFirst()))
let map = TerrainGenerator(seed: options.seed, octaves: 4, baseFrequency: 0.08,
                           persistence: 0.5, lacunarity: 2.0, maxHeight: Defaults.maxHeight)
    .generate(width: options.size, depth: options.size, cellSize: Defaults.cellSize)
var cells = asciiCells(map)
print("seed: \(options.seed)  size: \(options.size)×\(options.size)  cell: \(format(Defaults.cellSize)) m")

if let observer = options.observer {
    let vis = Viewshed.compute(on: map, observer: observer,
                               eyeHeight: Defaults.eyeHeight, targetHeight: Defaults.targetHeight)
    overlayHidden(&cells, visibility: vis)
    print("visible: \(vis.filter { $0 }.count) / \(vis.width * vis.depth) cells")
}

if let gun = options.gun, let target = options.target {
    let muzzle = map.surfacePoint(at: gun, height: Defaults.muzzleHeight)
    let aim = map.surfacePoint(at: target, height: 0)
    let (low, high) = FiringSolver.solve(from: muzzle, to: aim, speed: options.speed,
                                         model: BallisticModel(drag: options.drag), dt: Defaults.dt)
    if low == nil && high == nil { print("out of range") }
    for (label, sol) in [("low", low), ("high", high)] {
        guard let sol else { print("\(label) arc: no solution"); continue }
        describe(sol, label: label, map: map, target: aim).forEach { print($0) }
    }
    if let (sol, result) = arcToDraw(low: low, high: high, map: map, target: aim) {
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
