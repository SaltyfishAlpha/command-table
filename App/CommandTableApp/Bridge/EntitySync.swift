import SwiftUI
import RealityKit
import CommandCore

/// Holds the entities RealityView's make closure creates, so the update closure and the tap
/// handler can reach them. Not @Observable: it only keeps references and never drives the UI.
@MainActor final class TableScene {
    let root = Entity()
    var terrain: ModelEntity?
    var gun = ModelEntity(), observer = ModelEntity()
    var targets: [ModelEntity] = []          // index is the target id
    private var shownLooks: [TargetLook] = [] // what each target currently looks like
    var shownObserver: GridPoint?            // observer cell the current fog texture was made for

    static let gunHeight: Float = 12, observerRadius: Float = 5, targetSize: Float = 10
    nonisolated static let destroyedScaleY: Float = 0.3
    nonisolated static let selectedScale: Float = 1.2

    // Shell animation. Playback speed is not here: every sim/real conversion goes through ShotPlayback.
    static let maxFrameStep = 0.1          // real seconds; a hitch never jumps the shell to the end
    static let markerLifetime = 2.0        // real seconds a landing marker stays
    static let shellRadius: Float = 3, dotRadius: Float = 1.2, markerRadius: Float = 8   // metres

    let shell = ModelEntity(mesh: .generateSphere(radius: TableScene.shellRadius),
                            materials: [UnlitMaterial(color: .black)])
    let trail = Entity()                   // parent of the trail dots, under root
    let dotMesh = MeshResource.generateSphere(radius: TableScene.dotRadius)
    let dotMaterial = SimpleMaterial(color: .white, isMetallic: false)
    /// The shot being animated: which one, real seconds since it left the muzzle, dots placed so far.
    private var playing: (id: Int, realElapsed: Double, dotsShown: Int)?
    private var markers: [(entity: Entity, age: Double)] = []
    var updateSubscription: EventSubscription?

    /// How a target is drawn. Destroyed wins over selected.
    enum TargetLook {
        case normal, selected, destroyed

        init(id: Int, state: GameState, selected: Int?) {
            self = state.destroyed.contains(id) ? .destroyed : (id == selected ? .selected : .normal)
        }

        var material: any RealityKit.Material {
            switch self {
            case .normal: SimpleMaterial(color: .red, isMetallic: false)
            // Unlit so it stays bright whatever side the light is on.
            case .selected: UnlitMaterial(color: .yellow)
            case .destroyed: SimpleMaterial(color: .gray, isMetallic: false)
            }
        }

        var scale: SIMD3<Float> {
            switch self {
            case .normal: .one
            case .selected: SIMD3(repeating: TableScene.selectedScale)
            case .destroyed: SIMD3(1, TableScene.destroyedScaleY, 1)
            }
        }
    }

    /// Terrain mesh, fog texture for `observer`, and a static-mesh collision shape so taps can hit it.
    func buildTerrain(scenario: Scenario, observer: GridPoint) async throws {
        let mesh = TerrainMesh(map: scenario.map)
        let meshResource = try makeMeshResource(mesh)
        let texture = try await fogTexture(scenario: scenario, observer: observer)
        let terrain = ModelEntity(mesh: meshResource, materials: [makeTerrainMaterial(texture)])
        terrain.name = "terrain"
        terrain.components.set(CollisionComponent(shapes: [try await ShapeResource.generateStaticMesh(from: meshResource)]))
        terrain.components.set(InputTargetComponent())
        root.addChild(terrain)
        self.terrain = terrain
        shownObserver = observer
    }

    /// Creates the gun, observer and targets under `root`. Sizes are in metres; root's scale applies.
    func build(scenario: Scenario) {
        let map = scenario.map

        gun = ModelEntity(mesh: .generateCylinder(height: Self.gunHeight, radius: 5),
                          materials: [SimpleMaterial(color: UIColor(red: 0.1, green: 0.2, blue: 0.55, alpha: 1), isMetallic: false)])
        gun.name = "gun"
        gun.position = SIMD3<Float>(map.surfacePoint(at: scenario.gun, height: Double(Self.gunHeight / 2)))
        root.addChild(gun)

        observer = ModelEntity(mesh: .generateSphere(radius: Self.observerRadius),
                               materials: [SimpleMaterial(color: .cyan, isMetallic: false)])
        observer.name = "observer"
        root.addChild(observer)

        targets = scenario.targets.indices.map { id in
            let e = ModelEntity(mesh: .generateBox(size: Self.targetSize),
                                materials: [SimpleMaterial(color: .red, isMetallic: false)])
            e.name = "target-\(id)"
            e.components.set(CollisionComponent(shapes: [.generateBox(size: SIMD3(repeating: Self.targetSize))]))
            e.components.set(InputTargetComponent())
            e.position = SIMD3<Float>(map.surfacePoint(at: scenario.targets[id], height: Double(Self.targetSize / 2)))
            e.isEnabled = false
            root.addChild(e)
            return e
        }
        shownLooks = Array(repeating: .normal, count: targets.count)

        shell.name = "shell"
        shell.isEnabled = false
        root.addChild(shell)
        trail.name = "trail"
        root.addChild(trail)
    }

    // MARK: - Shell animation

    /// Called every frame with the frame's real duration. The clock lives here, not in GameModel:
    /// the model only knows a shot is playing, not how far along it is.
    func tick(dt rawDt: Double, model: GameModel) {
        let dt = Swift.min(rawDt, Self.maxFrameStep)

        // 1. Landing markers age out.
        for k in markers.indices { markers[k].age += dt }
        for marker in markers where marker.age >= Self.markerLifetime { marker.entity.removeFromParent() }
        markers.removeAll { $0.age >= Self.markerLifetime }

        // 2. The shell.
        guard let shot = model.shot else {
            if playing != nil { clearShell() }          // e.g. Restart pressed mid-flight
            return
        }
        if playing?.id != shot.id { begin(shot) }      // a new shot
        guard var p = playing else { return }

        p.realElapsed += dt
        let polyline = shot.report.polyline
        let t = Swift.min(ShotPlayback.simulatedTime(afterReal: p.realElapsed), polyline.duration)
        shell.position = polyline.position(at: t)

        // Add only the dots passed since last frame; never rebuild the trail.
        let k = polyline.lastIndex(atOrBefore: t)
        while p.dotsShown <= k {
            let dot = ModelEntity(mesh: dotMesh, materials: [dotMaterial])
            dot.position = polyline.points[p.dotsShown]
            trail.addChild(dot)
            p.dotsShown += 1
        }
        playing = p

        if p.realElapsed >= shot.realDuration {
            placeMarker(shot.report)
            clearShell()
            // The update closure then syncs the new shownState: targets turn grey only now.
            model.finishShot(id: shot.id)
        }
    }

    private func begin(_ shot: ShotPlayback) {
        clearShell()
        playing = (shot.id, 0, 0)
        shell.position = shot.report.polyline.points[0]
        shell.isEnabled = true
    }

    private func clearShell() {
        shell.isEnabled = false
        for dot in Array(trail.children) { dot.removeFromParent() }
        playing = nil
    }

    private func placeMarker(_ report: ShotReport) {
        let marker: ModelEntity
        switch report.landing {
        case .destroyed:
            marker = ModelEntity(mesh: .generateCylinder(height: 1, radius: Self.markerRadius),
                                 materials: [SimpleMaterial(color: .orange, isMetallic: false)])
        case .blocked:
            marker = ModelEntity(mesh: .generateCylinder(height: 1, radius: Self.markerRadius),
                                 materials: [SimpleMaterial(color: .gray, isMetallic: false)])
        case .missed:
            // No impact: the shell left the map.
            marker = ModelEntity(mesh: .generateSphere(radius: Self.markerRadius / 2),
                                 materials: [SimpleMaterial(color: .white, isMetallic: false)])
        }
        marker.name = "marker"
        marker.position = SIMD3<Float>(report.landingPoint)
        root.addChild(marker)
        markers.append((marker, 0))
    }

    /// Reads `state` only: moves the observer, shows/hides targets, and redraws fog when the observer moved.
    func sync(state: GameState, scenario: Scenario, selected: Int?) {
        let map = scenario.map
        observer.position = SIMD3<Float>(map.surfacePoint(at: state.observer, height: Double(Self.observerRadius)))

        for (id, e) in targets.enumerated() {
            e.isEnabled = state.revealed.contains(id)
            // Any change, either way: a restart brings destroyed targets back and clears the selection.
            let look = TargetLook(id: id, state: state, selected: selected)
            if look != shownLooks[id] {
                shownLooks[id] = look
                e.model?.materials = [look.material]
                e.scale = look.scale
                // Keep the box sitting on the ground: its centre is half its (scaled) height up.
                let height = Double(Self.targetSize * e.scale.y / 2)
                e.position = SIMD3<Float>(map.surfacePoint(at: scenario.targets[id], height: height))
            }
        }

        if terrain != nil, state.observer != shownObserver {
            let cell = state.observer
            shownObserver = cell
            Task { @MainActor in
                do {
                    let texture = try await fogTexture(scenario: scenario, observer: cell)
                    // A newer move may have started its own texture while this one was being made.
                    guard shownObserver == cell else { return }
                    terrain?.model?.materials = [makeTerrainMaterial(texture)]
                } catch {
                    print("fog texture failed: \(error)")
                }
            }
        }
    }

    private func fogTexture(scenario: Scenario, observer: GridPoint) async throws -> TextureResource {
        let map = scenario.map, config = scenario.config
        let vis = Viewshed.compute(on: map, observer: observer,
                                   eyeHeight: config.eyeHeight, targetHeight: config.targetHeight)
        return try await makeTexture(terrainColors(map: map, visibility: vis), width: map.width, height: map.depth)
    }
}
