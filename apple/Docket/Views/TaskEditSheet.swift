import SwiftUI

/// The modal detail panel. Sections are deliberate seams for post-MVP work:
/// the Project section becomes a real picker when projects ship, and an
/// Attachments section slots in beneath Dates (the `attachments` document
/// field already exists — see docs/couchbase-lite-notes.md for the Blob plan).
struct TaskEditSheet: View {
    let task: TaskItem?
    let onSave: (TaskEdit) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var details: String
    @State private var hasScheduled: Bool
    @State private var scheduledDate: Date
    @State private var hasDue: Bool
    @State private var dueDate: Date

    init(task: TaskItem?, onSave: @escaping (TaskEdit) -> Void) {
        self.task = task
        self.onSave = onSave
        _title = State(initialValue: task?.title ?? "")
        _details = State(initialValue: task?.description ?? "")
        let scheduled = task?.scheduled.flatMap(DateStrings.date(fromDay:))
        _hasScheduled = State(initialValue: scheduled != nil)
        _scheduledDate = State(initialValue: scheduled ?? Date())
        let due = task?.due.flatMap(DateStrings.date(fromDay:))
        _hasDue = State(initialValue: due != nil)
        _dueDate = State(initialValue: due ?? Date())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title)
                    TextField("Notes", text: $details, axis: .vertical)
                        .lineLimit(4...10)
                }
                Section("Project") {
                    Text("Projects coming soon")
                        .foregroundStyle(Theme.dimText)
                }
                Section("Dates") {
                    Toggle("Scheduled", isOn: $hasScheduled.animation())
                    if hasScheduled {
                        DatePicker(
                            "Scheduled date",
                            selection: $scheduledDate,
                            displayedComponents: .date
                        )
                    }
                    Toggle("Due", isOn: $hasDue.animation())
                    if hasDue {
                        DatePicker(
                            "Due date",
                            selection: $dueDate,
                            displayedComponents: .date
                        )
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(task == nil ? "New Task" : "Edit Task")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(trimmedTitle.isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 480)
        #endif
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(
            TaskEdit(
                title: trimmedTitle,
                description: trimmedDetails.isEmpty ? nil : trimmedDetails,
                scheduled: hasScheduled ? DateStrings.day(from: scheduledDate) : nil,
                due: hasDue ? DateStrings.day(from: dueDate) : nil
            )
        )
        dismiss()
    }
}
