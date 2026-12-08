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

        WindowGroup(id: "table") {
            TableView()
                .environment(model)
        }
        .windowStyle(.volumetric)
        .defaultSize(width: 0.7, height: 0.4, depth: 0.7, in: .meters)
    }
}
