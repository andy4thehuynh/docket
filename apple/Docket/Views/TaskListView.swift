import SwiftUI

struct TaskListView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let today = DateStrings.today()
        Group {
            if model.tasks.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(model.tasks) { task in
                        TaskRowView(task: task, today: today) {
                            model.toggleComplete(task)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { model.edit(task) }
                        .swipeActions(edge: .trailing) {
                            Button("Delete", systemImage: "trash") {
                                model.requestDelete(task)
                            }
                            .tint(Theme.urgent)
                        }
                        .contextMenu {
                            Button(
                                task.status == .logbook ? "Mark Incomplete" : "Complete",
                                systemImage: task.status == .logbook ? "circle" : "checkmark.circle"
                            ) {
                                model.toggleComplete(task)
                            }
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                model.requestDelete(task)
                            }
                        }
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
            }
        }
        .confirmationDialog(
            "Delete \u{201C}\(model.pendingDelete?.title ?? "")\u{201D}?",
            isPresented: Binding(
                get: { model.pendingDelete != nil },
                set: { if !$0 { model.pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { model.confirmDelete() }
            Button("Cancel", role: .cancel) { model.pendingDelete = nil }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Spacer()
            Text("Nothing here")
                .foregroundStyle(Theme.dimText)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
