import SwiftUI
import RealityKit
import CommandCore

struct TableView: View {
    @Environment(GameModel.self) private var model
    @State private var scene = TableScene()

    var body: some View {
        RealityView { content in
            let root = scene.root
            // The immersive space's origin is the floor under the user, −z straight ahead:
            // 0.85 m up, 1.3 m in front. At 0.003 the map is about 0.93 m wide.
            root.scale = [0.003, 0.003, 0.003]
            root.position = [0, 0.85, -1.3]
            // Turn the table so our side (west, −x) faces the viewer (+z).
            root.orientation = simd_quatf(angle: .pi / 2, axis: [0, 1, 0])
            do {
                try await scene.buildTerrain(scenario: model.scenario, observer: model.shownState.observer)
            } catch {
                print("terrain setup failed: \(error)")
            }
            scene.build(scenario: model.scenario)
            scene.sync(state: model.shownState, scenario: model.scenario, selected: model.selectedTarget)
            content.add(root)
            // Keep the subscription, or it is released and the callback stops. deltaTime is real seconds.
            scene.updateSubscription = content.subscribe(to: SceneEvents.Update.self) { event in
                scene.tick(dt: event.deltaTime, model: model)
            }
        } update: { _ in
            scene.sync(state: model.shownState, scenario: model.scenario, selected: model.selectedTarget)
        }
        .gesture(SpatialTapGesture().targetedToAnyEntity().onEnded { value in
            let name = value.entity.name
            if name.hasPrefix("target-"), let id = Int(name.dropFirst("target-".count)) {
                model.selectedTarget = id
            } else if name == "terrain" {
                guard !model.isBusy else { return }
                // Root-local coordinates are map world coordinates (metres): rotation and scale cancel out.
                let p = value.convert(value.location3D, from: .local, to: scene.root)
                let (i, j) = model.scenario.map.gridCoordinate(x: Double(p.x), z: Double(p.z))
                // No bounds or moves-left checks here: Rules rejects those.
                model.apply(.moveObserver(to: GridPoint(i: Int(i.rounded()), j: Int(j.rounded()))))
            }
        })
        // Keeps the panel's button right however the space opens or closes: the button, the Digital Crown,
        // or the system when the user leaves the app.
        .onAppear { model.tableOpen = true }
        .onDisappear {
            model.tableOpen = false
            // Closed mid-flight: nothing will animate the shot to its end now, so end it here,
            // or the game stays busy until Restart.
            if let shot = model.shot { model.finishShot(id: shot.id) }
        }
    }
}
