import SwiftUI
import CommandCore

struct ControlPanel: View {
    @Environment(GameModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let state = model.state
        let config = model.scenario.config
        VStack(spacing: 12) {
            Text("Command Table").font(.title)
            Text("Turn \(state.turn)  Ammo \(state.ammo)/\(config.ammo)  Move \(state.observerMovesLeft)/\(config.observerMoves)")
            Text("Result \(String(describing: state.outcome))")
            Button("Open SandBox") { openWindow(id: "table") }
        }
        .padding()
    }
}
