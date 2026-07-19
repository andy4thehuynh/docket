import SwiftUI

/// One task row: completion circle, title with a dim project-slot line under
/// it (empty in the MVP, but rendered so the layout is stable when projects
/// ship), and a red badge when overdue — in every view, per the contract.
struct TaskRowView: View {
    let task: TaskItem
    let today: String
    let onToggleComplete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggleComplete) {
                Image(systemName: task.status == .logbook ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.status == .logbook ? Theme.accent : Theme.dimText)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.status == .logbook ? "Mark incomplete" : "Complete")

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .foregroundStyle(task.status == .logbook ? Theme.dimText : .primary)
                // The project slot; a single space keeps the line height.
                Text(task.project ?? " ")
                    .font(.caption)
                    .foregroundStyle(Theme.dimText)
            }

            Spacer(minLength: 8)

            if task.isOverdue(today: today), let due = task.due {
                Text("due \(due)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.urgent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.urgent.opacity(0.12), in: Capsule())
            }
        }
        .padding(.vertical, 6)
    }
}
