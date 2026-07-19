import Foundation

/// In-memory `TaskStore` used by SwiftUI previews and tests. Applies the same
/// perspective filters as the Couchbase queries so previews look truthful.
actor InMemoryTaskStore: TaskStore {
    private var storage: [String: TaskItem]
    private var continuations: [(perspective: Perspective, today: String, continuation: AsyncStream<[TaskItem]>.Continuation)] = []

    init(tasks: [TaskItem] = []) {
        storage = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
    }

    func liveTasks(in perspective: Perspective, today: String) -> AsyncStream<[TaskItem]> {
        AsyncStream { continuation in
            continuations.append((perspective, today, continuation))
            continuation.yield(filtered(perspective, today: today))
        }
    }

    func task(withID id: String) -> TaskItem? {
        storage[id]
    }

    func save(_ task: TaskItem) {
        storage[task.id] = task
        broadcast()
    }

    func deleteTask(withID id: String) {
        storage[id] = nil
        broadcast()
    }

    private func broadcast() {
        for entry in continuations {
            entry.continuation.yield(filtered(entry.perspective, today: entry.today))
        }
    }

    private func filtered(_ perspective: Perspective, today: String) -> [TaskItem] {
        let all = storage.values
        switch perspective {
        case .inbox:
            return all.filter { $0.status == .inbox }
                .sorted { $0.createdAt < $1.createdAt }
        case .today:
            return all.filter { $0.status == .active && ($0.scheduled ?? "\u{FFFF}") <= today }
                .sorted { ($0.scheduled ?? "", $0.createdAt) < ($1.scheduled ?? "", $1.createdAt) }
        case .upcoming:
            return all.filter { $0.status == .active && ($0.scheduled ?? "") > today }
                .sorted { ($0.scheduled ?? "", $0.createdAt) < ($1.scheduled ?? "", $1.createdAt) }
        case .anytime:
            return all.filter { $0.status == .active && $0.scheduled == nil }
                .sorted { $0.createdAt < $1.createdAt }
        case .logbook:
            return all.filter { $0.status == .logbook }
                .sorted { ($0.completed ?? "") > ($1.completed ?? "") }
        }
    }
}
