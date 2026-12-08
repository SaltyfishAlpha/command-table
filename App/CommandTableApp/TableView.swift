import SwiftUI
import RealityKit
import CommandCore

struct TableView: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        RealityView { content in
            let map = model.scenario.map
            let config = model.scenario.config
            let mesh = TerrainMesh(map: map)
            let vis = Viewshed.compute(on: map, observer: model.state.observer,
                                       eyeHeight: config.eyeHeight, targetHeight: config.targetHeight)
            let pixels = terrainColors(map: map, visibility: vis)

            let root = Entity()
            root.scale = [0.002, 0.002, 0.002]
            root.position.y = -0.18
            // Turn the table so our side (west, −x) faces the viewer (+z).
            root.orientation = simd_quatf(angle: .pi / 2, axis: [0, 1, 0])
            do {
                let texture = try await makeTexture(pixels, width: mesh.width, height: mesh.depth)
                let terrain = ModelEntity(mesh: try makeMeshResource(mesh),
                                          materials: [makeTerrainMaterial(texture)])
                root.addChild(terrain)
            } catch {
                print("terrain setup failed: \(error)")
            }
            content.add(root)
        }
    }
}
