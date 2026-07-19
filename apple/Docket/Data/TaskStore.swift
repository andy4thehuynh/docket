import Foundation

/// Storage abstraction the UI depends on, so the Couchbase Lite implementation
/// can be swapped for an in-memory one in previews and tests.
protocol TaskStore: Sendable {
    /// A live stream of the tasks in a perspective. Yields the current result
    /// set immediately and again whenever the underlying data changes (local
    /// edits or documents arriving via replication). `today` is captured at
    /// subscription time; re-subscribe to roll the day over.
    func liveTasks(in perspective: Perspective, today: String) async -> AsyncStream<[TaskItem]>

    func task(withID id: String) async throws -> TaskItem?
    func save(_ task: TaskItem) async throws
    func deleteTask(withID id: String) async throws
}

/// A readable storage failure, fit for direct display in the UI.
struct TaskStoreError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
