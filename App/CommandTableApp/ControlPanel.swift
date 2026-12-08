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
            Text("Selected: \(model.selectedTarget.map { "Target \($0)" } ?? "none")")
            HStack {
                Button("Fire Low") { fire(.low) }
                Button("Fire High") { fire(.high) }
            }
            .disabled(model.selectedTarget == nil)
            if let reason = rejection {
                Text("Rejected: \(String(describing: reason))").foregroundStyle(.red)
            }
            HStack {
                Button("Open SandBox") { openWindow(id: "table") }
                Button("Restart") { model.restart() }
            }
        }
        .padding()
    }

    private var rejection: RejectReason? {
        for case .rejected(_, let reason) in model.lastEvents { return reason }
        return nil
    }

    private func fire(_ arc: Arc) {
        guard let id = model.selectedTarget else { return }
        model.apply(.fire(at: id, arc: arc))
    }
}
