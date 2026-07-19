import Foundation
import CouchbaseLiteSwift

/// Couchbase Lite-backed task storage.
///
/// Opens (or creates) the local database `docket` with scope `data` and
/// collections `tasks`, `projects`, and `areas` — mirroring the server
/// keyspace `docket.data.tasks`. The `projects` and `areas` collections are
/// dormant in the MVP but exist from day one so replication and the future
/// features need no migration. The collection is the type discriminator;
/// documents carry no `type` field.
///
/// All Couchbase Lite calls run inside this actor, off the main thread.
actor CouchbaseTaskStore: TaskStore {
    private let database: Database
    private let tasks: Collection
    private let projects: Collection
    private let areas: Collection

    init() throws {
        do {
            database = try Database(name: "docket")
            // createCollection returns the existing collection if present.
            tasks = try database.createCollection(name: "tasks", scope: "data")
            projects = try database.createCollection(name: "projects", scope: "data")
            areas = try database.createCollection(name: "areas", scope: "data")
            try tasks.createIndex(
                ValueIndexConfiguration(["status", "scheduled"]),
                name: "idx_status_scheduled"
            )
            try tasks.createIndex(
                ValueIndexConfiguration(["status", "completed"]),
                name: "idx_status_completed"
            )
            try tasks.createIndex(
                ValueIndexConfiguration(["status", "createdAt"]),
                name: "idx_status_created"
            )
        } catch {
            throw TaskStoreError(
                message: "Could not open the local database: \(error.localizedDescription)"
            )
        }
    }

    /// The collections the replicator maps to Sync Gateway.
    var replicationCollections: [Collection] {
        [tasks, projects, areas]
    }

    // MARK: - Queries

    /// SQL++ per perspective. Day fields are ISO strings, so `<=` / `>`
    /// against $today are correct lexical comparisons. `IS VALUED` covers
    /// both null and missing (we always write null, but replicated data is
    /// treated defensively).
    private static func sql(for perspective: Perspective) -> String {
        let base = "SELECT * FROM data.tasks WHERE "
        switch perspective {
        case .inbox:
            return base + "status = 'inbox' ORDER BY createdAt"
        case .today:
            return base + "status = 'active' AND scheduled IS VALUED AND scheduled <= $today ORDER BY scheduled, createdAt"
        case .upcoming:
            return base + "status = 'active' AND scheduled IS VALUED AND scheduled > $today ORDER BY scheduled, createdAt"
        case .anytime:
            return base + "status = 'active' AND scheduled IS NOT VALUED ORDER BY createdAt"
        case .logbook:
            return base + "status = 'logbook' ORDER BY completed DESC"
        }
    }

    func liveTasks(in perspective: Perspective, today: String) -> AsyncStream<[TaskItem]> {
        let query: Query
        do {
            query = try database.createQuery(Self.sql(for: perspective))
            let parameters = Parameters()
            parameters.setString(today, forName: "today")
            query.parameters = parameters
        } catch {
            // A malformed query is a programming error; surface an empty,
            // immediately-finished stream rather than crashing.
            return AsyncStream { $0.finish() }
        }

        return AsyncStream { continuation in
            let token = query.addChangeListener { change in
                guard let results = change.results else { return }
                let items = results.compactMap { result -> TaskItem? in
                    guard let body = result.dictionary(at: 0)?.toDictionary() else { return nil }
                    return TaskItem(documentData: body)
                }
                continuation.yield(items)
            }
            continuation.onTermination = { _ in
                token.remove()
            }
        }
    }

    // MARK: - CRUD

    func task(withID id: String) throws -> TaskItem? {
        guard let document = try tasks.document(id: id) else { return nil }
        return TaskItem(documentData: document.toDictionary())
    }

    func save(_ task: TaskItem) throws {
        do {
            let document = MutableDocument(id: task.id, data: task.documentData)
            try tasks.save(document: document)
        } catch {
            throw TaskStoreError(message: "Could not save the task: \(error.localizedDescription)")
        }
    }

    func deleteTask(withID id: String) throws {
        do {
            guard let document = try tasks.document(id: id) else { return }
            try tasks.delete(document: document)
        } catch {
            throw TaskStoreError(message: "Could not delete the task: \(error.localizedDescription)")
        }
    }
}
