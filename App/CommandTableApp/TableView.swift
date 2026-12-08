import SwiftUI
import RealityKit
import CommandCore

struct TableView: View {
    @Environment(GameModel.self) private var model
    @State private var scene = TableScene()

    var body: some View {
        RealityView { content in
            let root = scene.root
            root.scale = [0.002, 0.002, 0.002]
            root.position.y = -0.18
            // Turn the table so our side (west, −x) faces the viewer (+z).
            root.orientation = simd_quatf(angle: .pi / 2, axis: [0, 1, 0])
            do {
                try await scene.buildTerrain(scenario: model.scenario, observer: model.state.observer)
            } catch {
                print("terrain setup failed: \(error)")
            }
            scene.build(scenario: model.scenario)
            scene.sync(state: model.state, scenario: model.scenario, selected: model.selectedTarget)
            content.add(root)
        } update: { _ in
            scene.sync(state: model.state, scenario: model.scenario, selected: model.selectedTarget)
        }
        .gesture(SpatialTapGesture().targetedToAnyEntity().onEnded { value in
            let name = value.entity.name
            if name.hasPrefix("target-"), let id = Int(name.dropFirst("target-".count)) {
                model.selectedTarget = id
            } else if name == "terrain" {
                // Root-local coordinates are map world coordinates (metres): rotation and scale cancel out.
                let p = value.convert(value.location3D, from: .local, to: scene.root)
                let (i, j) = model.scenario.map.gridCoordinate(x: Double(p.x), z: Double(p.z))
                // No bounds or moves-left checks here: Rules rejects those.
                model.apply(.moveObserver(to: GridPoint(i: Int(i.rounded()), j: Int(j.rounded()))))
            }
        })
    }
}
