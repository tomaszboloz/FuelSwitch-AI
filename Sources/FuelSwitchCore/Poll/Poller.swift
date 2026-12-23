import Foundation

/// Refreshes limit usage for every account, honouring backoff and renewal.
public actor Poller {
    public static let baseInterval: TimeInterval = 300
    public static let minimumInterval: TimeInterval = 60
    /// Claude's usage endpoint answers 429 when polled every minute or two.
    public static let anthropicMinimumInterval: TimeInterval = 300
    static let longestBlock: TimeInterval = 24 * 3600
    public static let tokenRefreshThreshold: TimeInterval = 600

    let store: AccountStore
    let providers: [Provider: any UsageProvider]
    let oauth: [Provider: any OAuthProvider]
    let codexAuthURL: URL?
    let claudeConfigURL: URL
    let rateLimitURL: URL?
    let clock: @Sendable () async -> Date
    public internal(set) var cache: [String: AccountUsage] = [:]
    var nextDueAt: [String: Date] = [:]
    var failureCount: [String: Int] = [:]
    var lastAttempt: [String: Date] = [:]
    /// When the provider allows the next request, taken from `Retry-After`.
    /// Kept on disk so that restarting the app does not cut the wait short.
    var blockedUntil: [String: Date] = [:]
    var credentialRefreshes: [String: Task<Account, Error>] = [:]

    public init(
        store: AccountStore,
        providers: [Provider: any UsageProvider],
        oauth: [Provider: any OAuthProvider] = [:],
        codexAuthURL: URL? = nil,
        claudeConfigURL: URL = CLISwitcher.claudeConfigURL,
        rateLimitURL: URL? = nil,
        clock: @escaping @Sendable () async -> Date = { Date() }
    ) {
        self.store = store
        self.providers = providers
        self.oauth = oauth
        self.codexAuthURL = codexAuthURL
        self.claudeConfigURL = claudeConfigURL
        self.rateLimitURL = rateLimitURL
        self.clock = clock
        if let rateLimitURL, let data = try? Data(contentsOf: rateLimitURL),
           let saved = try? JSONDecoder().decode([String: Date].self, from: data) {
            blockedUntil = saved
        }
    }

    static func minimumInterval(for provider: Provider) -> TimeInterval {
        provider == .anthropic ? anthropicMinimumInterval : minimumInterval
    }

    func setBlock(_ until: Date?, for id: String) {
        guard blockedUntil[id] != until else { return }
        blockedUntil[id] = until
        guard let rateLimitURL, let data = try? JSONEncoder().encode(blockedUntil) else { return }
        try? AtomicFileWriter.write(data: data, to: rateLimitURL, permissions: 0o600)
    }

    public func loadCache(_ new: [String: AccountUsage]) {
        cache = new
    }

    public func forgetState(id: String) {
        lastAttempt[id] = nil
        nextDueAt[id] = nil
        failureCount[id] = nil
    }

    public static func needsTokenRefresh(account: Account, now: Date = Date()) -> Bool {
        account.expiresAt.timeIntervalSince(now) < tokenRefreshThreshold
    }

    public func nextDue(for account: Account) -> Date {
        nextDueAt[account.id] ?? .distantPast
    }

    func increaseBackoff(_ id: String) async {
        let count = (failureCount[id] ?? 0) + 1
        failureCount[id] = count
        let multiplier = pow(2.0, Double(min(count, 4)))
        nextDueAt[id] = await clock().addingTimeInterval(Self.minimumInterval * multiplier)
    }

    func lastValueOr(account: Account, description: String) async -> AccountUsage {
        if let previous = cache[account.id] {
            return previous.rolledOver(at: await clock(), staleness: .cached(since: previous.fetchedAt))
        }
        return AccountUsage(
            session: .empty, weekly: .empty, scoped: [],
            fetchedAt: await clock(), staleness: .error(description)
        )
    }

    /// Last known numbers after a 429. For the account Claude Code is using,
    /// the CLI's own `cachedUsageUtilization` wins when it is newer.
    func rateLimitedValue(account: Account) async -> AccountUsage {
        let previous = cache[account.id]
        var base = previous
        if account.provider == .anthropic,
           CLISwitcher.activeClaudeEmail(url: claudeConfigURL)?
               .caseInsensitiveCompare(account.email) == .orderedSame,
           let fromCLI = CLISwitcher.cachedClaudeUsage(url: claudeConfigURL),
           fromCLI.fetchedAt > (previous?.fetchedAt ?? .distantPast) {
            base = fromCLI
        }
        guard let base else {
            return await lastValueOr(account: account, description: "Rate limited. Trying again later.")
        }
        let result = base.rolledOver(at: await clock(), staleness: .rateLimited(since: base.fetchedAt))
        cache[account.id] = result
        return result
    }

    /// Claude accounts the CLI isn't using are polled at a third of the pace,
    /// which keeps the shared usage endpoint under its rate limit.
    func shouldDeferInactiveClaude(_ account: Account, now: Date, interval: TimeInterval) -> Bool {
        guard account.provider == .anthropic,
              cache[account.id] != nil,
              let last = lastAttempt[account.id],
              !windowResetSinceLastAttempt(account, now: now),
              CLISwitcher.activeClaudeEmail(url: claudeConfigURL)?
                  .caseInsensitiveCompare(account.email) != .orderedSame
        else { return false }
        return now.timeIntervalSince(last) < max(interval, Self.minimumInterval) * 3
    }

    /// True when one of the cached windows reset after the last request, so
    /// the figures on hand are known to be out of date and worth asking about.
    func windowResetSinceLastAttempt(_ account: Account, now: Date) -> Bool {
        guard let cached = cache[account.id] else { return false }
        let last = lastAttempt[account.id] ?? .distantPast
        return ([cached.session, cached.weekly] + cached.scoped)
            .compactMap(\.resetsAt)
            .contains { $0 > last && $0 <= now }
    }

    /// An account whose 5-hour or weekly window is used up stays that way until
    /// the window resets, so there is nothing to ask the provider. Returns the
    /// last known numbers (the countdown comes from their `resetsAt`) while the
    /// block lasts, or nil once it is over or the account isn't blocked.
    func exhaustedValue(account: Account, now: Date) -> AccountUsage? {
        guard let known = cache[account.id] else { return nil }
        let blockedUntil = [known.session, known.weekly]
            .filter { $0.percent >= 100 }
            .compactMap(\.resetsAt)
            .max()
        guard let blockedUntil, blockedUntil > now else { return nil }
        return known.rolledOver(at: now, staleness: .fresh)
    }
}
