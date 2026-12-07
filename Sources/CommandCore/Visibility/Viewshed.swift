public enum Viewshed {

    public static func hasLineOfSight(on map: HeightMap, from observer: GridPoint, eyeHeight: Double, to target: GridPoint, targetHeight: Double) -> Bool {
        map.firstHit(from: map.surfacePoint(at: observer, height: eyeHeight),
                     to: map.surfacePoint(at: target, height: targetHeight)) == nil
    }

    public static func compute(on map: HeightMap, observer: GridPoint, eyeHeight: Double, targetHeight: Double) -> Grid2D<Bool> {
        return Grid2D<Bool>(width: map.width, depth: map.depth) { i, j in
            hasLineOfSight(on: map, from: observer, eyeHeight: eyeHeight, to: GridPoint(i: i, j: j), targetHeight: targetHeight)
        }
    }
}