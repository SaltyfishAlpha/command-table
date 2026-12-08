import SwiftUI
import CommandCore

struct ControlPanel: View {
    @Environment(GameModel.self) private var model
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace

    var body: some View {
        let state = model.shownState
        let config = model.scenario.config
        VStack(spacing: 12) {
            Text("Command Table").font(.title)
            Text("Turn \(state.turn)  Ammo \(state.ammo)/\(config.ammo)  Move \(state.observerMovesLeft)/\(config.observerMoves)")
            // Reads shownState, so it appears only after the last shell has landed.
            switch state.outcome {
            case .won: Text("Victory").font(.largeTitle.bold()).foregroundStyle(.green)
            case .lost: Text("Out of ammo").font(.largeTitle.bold()).foregroundStyle(.red)
            case .playing: EmptyView()
            }
            Text("Selected: \(model.selectedTarget.map { "Target \($0)" } ?? "none")")
            HStack {
                Button("Fire Low") { fire(.low) }
                Button("Fire High") { fire(.high) }
            }
            .disabled(model.selectedTarget == nil || inputLocked)
            if model.isBusy {
                Text("Shell in flight…").foregroundStyle(.secondary)
            }
            if let reason = rejection {
                Text("Rejected: \(String(describing: reason))").foregroundStyle(.red)
            }
            HStack {
                Button(model.tableOpen ? "Close Table" : "Open Table") { Task { await toggleTable() } }
                Button("Restart") { model.restart() }
            }
        }
        .padding()
    }

    /// No game input while a shell is in the air or once the game is over. Restart is always allowed,
    /// and so is opening or closing the table, which is not a game action.
    private var inputLocked: Bool {
        model.isBusy || model.shownState.outcome != .playing
    }

    private var rejection: RejectReason? {
        for case .rejected(_, let reason) in model.lastEvents { return reason }
        return nil
    }

    /// Opening can fail or be cancelled; model.tableOpen only turns true on .opened.
    private func toggleTable() async {
        if model.tableOpen {
            await dismissImmersiveSpace()
            model.tableOpen = false
            return
        }
        switch await openImmersiveSpace(id: "table") {
        case .opened:
            model.tableOpen = true
        case .userCancelled, .error:
            model.tableOpen = false
        @unknown default:
            model.tableOpen = false
        }
    }

    private func fire(_ arc: Arc) {
        guard let id = model.selectedTarget else { return }
        model.apply(.fire(at: id, arc: arc))
    }
}
