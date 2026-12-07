public enum Viewshed {

    public static func hasLineOfSight(on map: HeightMap, from observer: GridPoint, eyeHeight: Double, to target: GridPoint, targetHeight: Double) -> Bool {
        let worldxzFrom = map.worldCoordinate(i: observer.i, j: observer.j)
        let worldxzTarget = map.worldCoordinate(i: target.i, j: target.j)

        let heightFrom = eyeHeight + map[observer.i, observer.j]
        let heightTarget = targetHeight + map[target.i, target.j]

        return map.firstHit(from: SIMD3<Double>(worldxzFrom.x, heightFrom, worldxzFrom.z), 
                        to: SIMD3<Double>(worldxzTarget.x, heightTarget, worldxzTarget.z)) == nil
    }

    public static func compute(on map: HeightMap, observer: GridPoint, eyeHeight: Double, targetHeight: Double) -> Grid2D<Bool> {
        return Grid2D<Bool>(width: map.width, depth: map.depth) { i, j in
            hasLineOfSight(on: map, from: observer, eyeHeight: eyeHeight, to: GridPoint(i: i, j: j), targetHeight: targetHeight)
        }
    }
}