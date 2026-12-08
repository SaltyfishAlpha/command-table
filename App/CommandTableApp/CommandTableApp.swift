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

        // Window, not WindowGroup: there is only one table, and openWindow on an open one just brings it forward.
        Window("Table", id: "table") {
            TableView()
                .environment(model)
        }
        .windowStyle(.volumetric)
        .defaultSize(width: 0.7, height: 0.4, depth: 0.7, in: .meters)
    }
}
