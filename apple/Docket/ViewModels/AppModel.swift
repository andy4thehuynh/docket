import Foundation
import Observation

/// The app's single view model: startup phase, current perspective, the live
/// task list, sheet state, and task actions. All UI state lives on the main
/// actor; database work happens inside the store actor.
@MainActor
@Observable
final class AppModel {
    enum Phase {
        case loading
        case ready
        case failed(String)
    }

    private(set) var phase: Phase = .loading
    private(set) var tasks: [TaskItem] = []
    var lastError: String?

    var perspective: Perspective = .inbox {
        didSet {
            if oldValue != perspective { restartLiveQuery() }
        }
    }

    /// Sheet state. `task == nil` means a brand-new task.
    struct EditingTarget: Identifiable {
        let id: String
        let task: TaskItem?
    }

    var editing: EditingTarget?
    var pendingDelete: TaskItem?
    var showingSettings = false

    let sync = SyncManager()

    private var store: CouchbaseTaskStore?
    private var liveQueryTask: Task<Void, Never>?

    /// Open the local database (off the main actor) and begin the live query
    /// and replication. Called once from the root scene.
    func start() async {
        guard store == nil, case .loading = phase else { return }
        do {
            let store = try await Task.detached { try CouchbaseTaskStore() }.value
            self.store = store
            phase = .ready
            restartLiveQuery()
            await reconnectSync()
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    /// (Re)start replication from the saved settings. Called at startup and
    /// after the Settings sheet saves changes.
    func reconnectSync() async {
        guard let store else { return }
        let collections = await store.replicationCollections
        sync.start(settings: SyncSettings.load(), collections: collections)
    }

    /// Re-arm the live query for the current perspective. Also called when the
    /// scene becomes active so "today" rolls over at the right moment.
    func restartLiveQuery() {
        liveQueryTask?.cancel()
        guard let store else { return }
        let perspective = self.perspective
        liveQueryTask = Task { [weak self] in
            let stream = await store.liveTasks(in: perspective, today: DateStrings.today())
            for await items in stream {
                guard !Task.isCancelled else { break }
                self?.tasks = items
            }
        }
    }

    // MARK: - Task actions

    func startNewTask() {
        editing = EditingTarget(id: "task::new", task: nil)
    }

    func edit(_ task: TaskItem) {
        editing = EditingTarget(id: task.id, task: task)
    }

    /// Apply a sheet result. New tasks are created in the Inbox — unless the
    /// edit carries a scheduled date, in which case the shared inbox rule
    /// (`TaskItem.setScheduled`) promotes them straight to active.
    func saveEdit(_ edit: TaskEdit) {
        let target = editing
        editing = nil
        var task = target?.task ?? TaskItem.new(title: edit.title)
        task.applyEdit(edit)
        persist(task)
    }

    func toggleComplete(_ task: TaskItem) {
        var task = task
        task.toggleCompleted()
        persist(task)
    }

    func requestDelete(_ task: TaskItem) {
        pendingDelete = task
    }

    func confirmDelete() {
        guard let task = pendingDelete else { return }
        pendingDelete = nil
        guard let store else { return }
        Task {
            do {
                try await store.deleteTask(withID: task.id)
            } catch {
                self.lastError = error.localizedDescription
            }
        }
    }

    private func persist(_ task: TaskItem) {
        guard let store else { return }
        Task {
            do {
                try await store.save(task)
            } catch {
                self.lastError = error.localizedDescription
            }
        }
    }
}
