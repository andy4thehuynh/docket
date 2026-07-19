import SwiftUI

/// Small unobtrusive replication indicator: a dot plus one quiet word.
/// Blue = online (structure color), gray = connecting/offline/off,
/// red = error (the urgent color, shared deliberately with overdue).
struct SyncStatusIndicator: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let state = model.sync.state
        HStack(spacing: 5) {
            Circle()
                .fill(color(for: state))
                .frame(width: 7, height: 7)
            Text(state.label)
                .font(.caption)
                .foregroundStyle(Theme.dimText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Sync status: \(state.label)")
    }

    private func color(for state: SyncManager.State) -> Color {
        switch state {
        case .online: Theme.structure
        case .error: Theme.urgent
        case .connecting, .offline, .notConfigured: Theme.dimText
        }
    }
}
