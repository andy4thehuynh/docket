import Foundation
import CouchbaseLiteSwift

/// Owns the Couchbase Lite replicator: continuous, bidirectional (push+pull),
/// targeting Sync Gateway only — this app never talks to Couchbase Server.
/// Publishes a small state machine the UI renders as an unobtrusive indicator.
///
/// The app is fully usable offline; the replicator retries on its own and
/// resumes when Sync Gateway is reachable again (typically over Tailscale).
@MainActor
@Observable
final class SyncManager {
    enum State: Equatable {
        case notConfigured
        case connecting
        case online
        case offline
        case error(String)

        var label: String {
            switch self {
            case .notConfigured: "Sync off"
            case .connecting: "Connecting"
            case .online: "Synced"
            case .offline: "Offline"
            case .error: "Sync error"
            }
        }
    }

    private(set) var state: State = .notConfigured
    private var replicator: Replicator?
    private var listenerToken: ListenerToken?

    /// Start (or restart) continuous replication of the given collections.
    /// Safe to call again after settings change.
    func start(settings: SyncSettings, collections: [Collection]) {
        stop()

        if let problem = settings.validate() {
            state = settings.isConfigured ? .error(problem) : .notConfigured
            return
        }
        guard let url = URL(string: settings.url) else {
            state = .error("The Sync Gateway URL is not a valid URL.")
            return
        }

        var config = ReplicatorConfiguration(target: URLEndpoint(url: url))
        config.replicatorType = .pushAndPull
        config.continuous = true
        config.authenticator = BasicAuthenticator(
            username: settings.username,
            password: settings.password
        )
        // One CollectionConfiguration for all three collections; per-collection
        // channel filters can slot in here when projects/areas ship.
        config.addCollections(collections, config: CollectionConfiguration())

        let replicator = Replicator(config: config)
        listenerToken = replicator.addChangeListener { [weak self] change in
            let status = change.status
            Task { @MainActor in
                self?.apply(status)
            }
        }
        self.replicator = replicator
        state = .connecting
        replicator.start()
    }

    func stop() {
        listenerToken?.remove()
        listenerToken = nil
        replicator?.stop()
        replicator = nil
        state = .notConfigured
    }

    private func apply(_ status: Replicator.Status) {
        if let error = status.error {
            state = .error(readableMessage(for: error))
            return
        }
        switch status.activity {
        case .connecting:
            state = .connecting
        case .busy, .idle:
            state = .online
        case .offline:
            state = .offline
        case .stopped:
            state = .offline
        @unknown default:
            state = .offline
        }
    }

    private func readableMessage(for error: Error) -> String {
        // Couchbase Lite surfaces HTTP-layer failures as NSError codes of
        // 10000 + HTTP status (e.g. 10401 for unauthorized). Spell out the
        // common cases; everything else falls through with its own message.
        switch (error as NSError).code {
        case 10401, 10403:
            return "Sync Gateway rejected the username or password."
        case 10404:
            return "The Sync Gateway database was not found — check the path in the URL."
        default:
            return error.localizedDescription
        }
    }
}
