import Foundation

/// Sync Gateway connection settings. The URL and username are ordinary
/// preferences (UserDefaults); the password lives in the Keychain, never in
/// UserDefaults. Nothing is ever hardcoded — an unconfigured app simply runs
/// offline-only until settings are entered.
struct SyncSettings: Equatable, Sendable {
    /// e.g. wss://mac-mini.tailnet-name.ts.net:4984/docket
    var url: String = ""
    var username: String = ""
    var password: String = ""

    var isConfigured: Bool {
        !url.isEmpty && !username.isEmpty && !password.isEmpty
    }

    /// Basic shape check with a readable error, so a typo fails in the
    /// Settings screen instead of deep inside the replicator.
    func validate() -> String? {
        guard isConfigured else {
            return "Enter the Sync Gateway URL, username, and password."
        }
        guard let parsed = URL(string: url), let scheme = parsed.scheme else {
            return "The Sync Gateway URL is not a valid URL."
        }
        guard scheme == "ws" || scheme == "wss" else {
            return "The URL must start with wss:// (or ws:// for unencrypted local testing)."
        }
        return nil
    }

    private static let urlKey = "sync.url"
    private static let usernameKey = "sync.username"
    private static let passwordAccount = "sync-gateway"

    static func load(defaults: UserDefaults = .standard) -> SyncSettings {
        SyncSettings(
            url: defaults.string(forKey: urlKey) ?? "",
            username: defaults.string(forKey: usernameKey) ?? "",
            password: KeychainService.password(account: passwordAccount) ?? ""
        )
    }

    func save(defaults: UserDefaults = .standard) {
        defaults.set(url, forKey: Self.urlKey)
        defaults.set(username, forKey: Self.usernameKey)
        if password.isEmpty {
            KeychainService.deletePassword(account: Self.passwordAccount)
        } else {
            KeychainService.setPassword(password, account: Self.passwordAccount)
        }
    }
}
