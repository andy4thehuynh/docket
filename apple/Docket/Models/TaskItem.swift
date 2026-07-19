import Foundation

enum TaskStatus: String, Sendable {
    case inbox
    case active
    case logbook
}

/// A task, mirroring the shared document contract exactly (see the TUI's
/// `docket.models.Task`). Named `TaskItem` to avoid clashing with Swift's
/// concurrency `Task`.
///
/// The dormant fields (`project`, `area`, `tags`, `attachments`) are carried
/// and written from day one so projects → tags → attachments → areas can ship
/// later without a schema migration.
struct TaskItem: Identifiable, Equatable, Sendable {
    let id: String
    var title: String
    var description: String?
    var project: String?          // dormant until projects ship
    var area: String?             // dormant until areas ship
    var tags: [String] = []       // dormant until tags ship
    var attachments: [String] = [] // dormant until file attachments ship
    var status: TaskStatus = .inbox
    var scheduled: String?        // YYYY-MM-DD
    var due: String?              // YYYY-MM-DD
    var completed: String?        // ISO-8601 UTC
    var createdAt: String
    var updatedAt: String

    static func new(title: String) -> TaskItem {
        let now = DateStrings.nowISO8601UTC()
        return TaskItem(
            id: "task::\(UUID().uuidString.lowercased())",
            title: title,
            createdAt: now,
            updatedAt: now
        )
    }

    /// Overdue regardless of view: has a due date strictly before today.
    func isOverdue(today: String) -> Bool {
        guard let due else { return false }
        return due < today
    }

    mutating func touch() {
        updatedAt = DateStrings.nowISO8601UTC()
    }

    /// Set the scheduled date. Setting a date moves an inbox task to active.
    mutating func setScheduled(_ newValue: String?) {
        scheduled = newValue
        if newValue != nil, status == .inbox {
            status = .active
        }
        touch()
    }

    /// Complete (-> logbook) or un-complete (logbook -> active).
    mutating func toggleCompleted() {
        if status == .logbook {
            completed = nil
            status = .active
        } else {
            completed = DateStrings.nowISO8601UTC()
            status = .logbook
        }
        touch()
    }

    /// Apply the fields editable in the task sheet.
    mutating func applyEdit(_ edit: TaskEdit) {
        title = edit.title
        description = edit.description
        due = edit.due
        setScheduled(edit.scheduled)
    }
}

/// Fields collected by the task edit sheet. Kept separate from `TaskItem` so a
/// future inline editor (and an attachments section) can reuse the same shape.
struct TaskEdit: Sendable {
    var title: String
    var description: String?
    var scheduled: String?
    var due: String?
}

// MARK: - Document mapping (locked shape)

extension TaskItem {
    /// The exact document body stored in Couchbase Lite (and replicated to
    /// Sync Gateway). Keys and null-vs-empty semantics are locked; `NSNull`
    /// becomes JSON null. The document ID is the `id` field value.
    var documentData: [String: Any] {
        [
            "id": id,
            "title": title,
            "description": description ?? NSNull(),
            "project": project ?? NSNull(),
            "area": area ?? NSNull(),
            "tags": tags,
            "attachments": attachments,
            "status": status.rawValue,
            "scheduled": scheduled ?? NSNull(),
            "due": due ?? NSNull(),
            "completed": completed ?? NSNull(),
            "createdAt": createdAt,
            "updatedAt": updatedAt,
        ]
    }

    /// Parse a document body. Returns nil if required fields are absent or
    /// malformed (a foreign doc in the collection should be skipped, not crash).
    init?(documentData data: [String: Any]) {
        guard
            let id = data["id"] as? String,
            let title = data["title"] as? String,
            let statusRaw = data["status"] as? String,
            let status = TaskStatus(rawValue: statusRaw),
            let createdAt = data["createdAt"] as? String,
            let updatedAt = data["updatedAt"] as? String
        else { return nil }

        self.id = id
        self.title = title
        self.description = data["description"] as? String
        self.project = data["project"] as? String
        self.area = data["area"] as? String
        self.tags = data["tags"] as? [String] ?? []
        self.attachments = data["attachments"] as? [String] ?? []
        self.status = status
        self.scheduled = data["scheduled"] as? String
        self.due = data["due"] as? String
        self.completed = data["completed"] as? String
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
