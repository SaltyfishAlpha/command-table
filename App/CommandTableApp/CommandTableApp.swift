import SwiftUI
import CommandCore

@main
struct CommandTableApp: App {
    @State private var model = GameModel()

    var body: some Scene {
        WindowGroup(id: "control") {
            ControlPanel()
                .environment(model)
        }
        // Size the window to its content. The default window is about 1.3 x 0.7 m with the controls in a
        // small patch in the middle, and its empty lower half stood in front of the table's far edge.
        .windowResizability(.contentSize)

        // Mixed immersion: the room stays visible and the table stands in it.
        ImmersiveSpace(id: "table") {
            TableView()
                .environment(model)
        }
        .immersionStyle(selection: .constant(.mixed), in: .mixed)
    }
}
