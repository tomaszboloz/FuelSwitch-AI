import Foundation

/// Swaps whole Antigravity sign-ins in Keychain between accounts.
public enum AntigravitySync {
    public enum SyncError: Error { case quitRefused, quitTimedOut, applicationNotFound, signInRequired, accountMismatch }

    public static let bundleIdentifiers = ["com.google.antigravity"]

    public struct LoginStore {
        var read: () throws -> Data?
        var write: (Data) throws -> Void
        var delete: () throws -> Void

        /// The standalone app falls back to this plain-JSON copy when the
        /// Keychain entry is missing, so a sign-out that leaves it behind
        /// signs the previous account straight back in.
        public static var fileFallbackURL: URL {
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".gemini/jetski-standalone-oauth-token")
        }

        /// Used by Antigravity releases with the unified Google sign-in.
        static var unifiedFileFallbackURL: URL {
            fileFallbackURL.deletingLastPathComponent()
                .appendingPathComponent("jetski-standalone-oauth-token-unified")
        }

        /// The entry the installed Antigravity signs in from.
        public static var keychain: LoginStore {
            usesUnifiedSignIn
                ? keychain(account: "antigravity-unified", fallback: unifiedFileFallbackURL)
                : legacyKeychain
        }

        /// The entry used before the unified sign-in. The quota service only
        /// accepts tokens from these sessions.
        static var legacyKeychain: LoginStore { keychain(account: "antigravity", fallback: fileFallbackURL) }

        static func keychain(account: String, fallback: URL) -> LoginStore { LoginStore(
            read: { try SecurityTool.readGenericPassword(service: "gemini", account: account) },
            write: {
                try SecurityTool.writeGenericPassword(service: "gemini", account: account, data: AntigravitySync.keyringValue(from: $0))
                if FileManager.default.fileExists(atPath: fallback.path) {
                    try AtomicFileWriter.write(data: AntigravitySync.rawValue(from: $0), to: fallback, permissions: 0o600)
                }
            },
            delete: {
                try SecurityTool.deleteGenericPassword(service: "gemini", account: account)
                try? FileManager.default.removeItem(at: fallback)
            }
        ) }
    }

    /// Antigravity leaves this marker once it has moved to the unified Google
    /// sign-in, which has its own Keychain entry and OAuth client. The marker
    /// outlives a sign-out, unlike the entry itself.
    static var unifiedMarkerURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/antigravity-unified-session")
    }

    public static var usesUnifiedSignIn: Bool {
        FileManager.default.fileExists(atPath: unifiedMarkerURL.path)
    }

    public static var snapshotDirectory: URL {
        AccountStore.defaultDirectory.appendingPathComponent("Antigravity", isDirectory: true)
    }

    /// Sign-ins that can be put back into the installed Antigravity. Unified
    /// ones are kept apart so they never replace the sessions quota needs.
    public static var signInDirectory: URL { signInDirectory(unified: usesUnifiedSignIn) }

    static func signInDirectory(unified: Bool) -> URL {
        unified ? snapshotDirectory.appendingPathComponent("Unified", isDirectory: true) : snapshotDirectory
    }

    public static func runningSignedInEmail() async -> String? {
        for server in AntigravityLanguageServer.running() where server.isStandaloneApp {
            if let email = await server.signedInEmail() { return email }
            // Newer releases no longer expose the server's token, so take the
            // account from the sign-in the running app uses.
            if server.csrfToken.isEmpty, let stored = try? LoginStore.keychain.read(),
               let email = email(fromStoredLogin: stored) { return email }
        }
        return nil
    }

    static func email(fromStoredLogin data: Data) -> String? {
        var payload = data
        let text = String(decoding: data, as: UTF8.self)
        let prefix = "go-keyring-base64:"
        if text.hasPrefix(prefix), let decoded = Data(base64Encoded: String(text.dropFirst(prefix.count))) {
            payload = decoded
        }
        guard let json = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else { return nil }
        if let email = json["id_token_email"] as? String, !email.isEmpty { return email }
        let idToken = json["id_token"] as? String ?? (json["token"] as? [String: Any])?["id_token"] as? String
        return idToken.flatMap { JWT.claims($0)["email"] as? String }
    }

    public static func hasSavedSignIn(for email: String, snapshotDirectory: URL = snapshotDirectory) -> Bool {
        guard let data = try? Data(contentsOf: snapshotURL(for: email, in: snapshotDirectory)),
              let identity = Self.email(fromStoredLogin: data) else { return false }
        return identity.caseInsensitiveCompare(email) == .orderedSame
    }

    static func rawValue(from data: Data) -> Data {
        let prefix = "go-keyring-base64:"
        let text = String(decoding: data, as: UTF8.self)
        guard text.hasPrefix(prefix), let decoded = Data(base64Encoded: String(text.dropFirst(prefix.count))) else { return data }
        return decoded
    }

    static func keyringValue(from data: Data) -> Data {
        let prefix = "go-keyring-base64:"
        if String(decoding: data, as: UTF8.self).hasPrefix(prefix) { return data }
        return Data((prefix + data.base64EncodedString()).utf8)
    }

    @discardableResult
    public static func swapSignIn(
        to email: String,
        currentEmail: String?,
        store: LoginStore = .keychain,
        snapshotDirectory: URL = signInDirectory
    ) throws -> Bool {
        let stored = try store.read()
        let current = stored.flatMap(email(fromStoredLogin:)) ?? currentEmail
        if let current, current.caseInsensitiveCompare(email) == .orderedSame, let stored,
           Self.email(fromStoredLogin: stored) != nil {
            try AtomicFileWriter.write(data: stored, to: snapshotURL(for: current, in: snapshotDirectory), permissions: 0o600)
            return true
        }

        // Only a sign-in that names its account is worth keeping. A signed-out
        // stub has no identity and must never overwrite the saved sign-in of
        // the account that was active before it.
        if let stored, let identity = Self.email(fromStoredLogin: stored) {
            try AtomicFileWriter.write(data: stored, to: snapshotURL(for: identity, in: snapshotDirectory), permissions: 0o600)
        }

        let saved = snapshotURL(for: email, in: snapshotDirectory)
        if FileManager.default.fileExists(atPath: saved.path) {
            let data = try Data(contentsOf: saved)
            if let identity = Self.email(fromStoredLogin: data) {
                guard identity.caseInsensitiveCompare(email) == .orderedSame else { throw SyncError.accountMismatch }
                try store.write(data)
                return true
            }
        }
        if stored != nil { try store.delete() }
        return false
    }

    static func snapshotURL(for email: String, in directory: URL) -> URL {
        let name = email.lowercased().map { $0.isLetter || $0.isNumber || "@._-".contains($0) ? $0 : "_" }
        return directory.appendingPathComponent(String(name) + ".json")
    }
}
