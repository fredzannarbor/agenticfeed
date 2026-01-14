import Foundation
import Combine

/// Observable store for feed data with iCloud sync
@MainActor
final class FeedStore: ObservableObject {
    // MARK: - Published State

    @Published private(set) var posts: [Post] = []
    @Published private(set) var personas: [String: Persona] = [:]
    @Published var preferences: Preferences = .default
    @Published private(set) var isLoading = false
    @Published private(set) var lastError: Error?
    @Published var sortMode: SortMode = .newest
    @Published private(set) var cachedPostCount: Int = 0

    /// Set of persona IDs the user follows. When non-empty, feed shows only these personas.
    @Published var followedPersonaIds: Set<String> = []

    /// Whether to filter by followed personas
    var isFilteringByFollows: Bool {
        !followedPersonaIds.isEmpty
    }

    // MARK: - Computed Properties

    /// Posts filtered by followed personas (if any) and sorted according to current sort mode
    var sortedPosts: [Post] {
        let filteredPosts = filteredByFollows

        switch sortMode {
        case .newest:
            return filteredPosts.sorted { $0.timestamp > $1.timestamp }
        case .oldest:
            return filteredPosts.sorted { $0.timestamp < $1.timestamp }
        case .myBalanced:
            return filteredPosts.sorted { preferences.algoScore(for: $0) > preferences.algoScore(for: $1) }
        case .learning:
            return filteredPosts.sorted { $0.learningScore > $1.learningScore }
        case .engagement:
            return filteredPosts.sorted { $0.engagementScore > $1.engagementScore }
        case .breakthrough:
            return filteredPosts.sorted { $0.breakthroughPotential > $1.breakthroughPotential }
        case .mood:
            return filteredPosts.sorted { $0.moodElevationScore > $1.moodElevationScore }
        }
    }

    /// Posts filtered by followed personas
    /// Returns all posts if no personas are followed (backward compatible)
    private var filteredByFollows: [Post] {
        guard isFilteringByFollows else {
            return posts
        }
        return posts.filter { followedPersonaIds.contains($0.personaId) }
    }

    /// Posts that haven't been read yet (filtered by followed personas)
    var unreadPosts: [Post] {
        guard let lastRead = preferences.lastReadAt else {
            return filteredByFollows
        }
        return filteredByFollows.filter { $0.timestamp > lastRead }
    }

    /// Count of unread posts
    var unreadCount: Int {
        unreadPosts.count
    }

    /// Check if a post is unread
    func isUnread(_ post: Post) -> Bool {
        guard let lastRead = preferences.lastReadAt else {
            return true
        }
        return post.timestamp > lastRead
    }

    /// Get persona for a post
    func persona(for post: Post) -> Persona? {
        personas[post.personaId]
    }

    // MARK: - Private

    private let container = iCloudContainer.shared
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder
    private var fileMonitor: DispatchSourceFileSystemObject?
    private var metadataQuery: NSMetadataQuery?

    // MARK: - Initialization

    init() {
        decoder = JSONDecoder()
        // Use flexible date decoding that handles multiple formats
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)

            // Try various ISO8601 formats
            let formatters: [ISO8601DateFormatter] = {
                var formatters: [ISO8601DateFormatter] = []

                // Full format with fractional seconds
                let full = ISO8601DateFormatter()
                full.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                formatters.append(full)

                // Standard format without fractional seconds
                let standard = ISO8601DateFormatter()
                standard.formatOptions = [.withInternetDateTime]
                formatters.append(standard)

                return formatters
            }()

            for formatter in formatters {
                if let date = formatter.date(from: dateString) {
                    return date
                }
            }

            // Last resort: try DateFormatter with common formats
            let fallbackFormatter = DateFormatter()
            fallbackFormatter.locale = Locale(identifier: "en_US_POSIX")
            let formats = [
                "yyyy-MM-dd'T'HH:mm:ss.SSSSSSZ",
                "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
                "yyyy-MM-dd'T'HH:mm:ssZ",
                "yyyy-MM-dd'T'HH:mm:ss",
                "yyyy-MM-dd HH:mm:ss"
            ]

            for format in formats {
                fallbackFormatter.dateFormat = format
                if let date = fallbackFormatter.date(from: dateString) {
                    return date
                }
            }

            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Cannot decode date from: \(dateString)"
            )
        }

        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        sortMode = preferences.defaultSort

        setupiCloudMonitoring()
    }

    deinit {
        metadataQuery?.stop()
        fileMonitor?.cancel()
    }

    // MARK: - Loading

    /// Load all feed data from storage
    func load() async {
        isLoading = true
        lastError = nil

        print("[FeedStore] Loading from: \(container.postsURL.path)")

        do {
            async let postsTask = loadPosts()
            async let personasTask = loadPersonas()
            async let prefsTask = loadPreferences()

            let (loadedPosts, loadedPersonas, loadedPrefs) = try await (postsTask, personasTask, prefsTask)

            posts = loadedPosts
            personas = loadedPersonas
            preferences = loadedPrefs
            sortMode = loadedPrefs.defaultSort
            followedPersonaIds = Set(loadedPrefs.followedPersonaIds)

            print("[FeedStore] Loaded \(posts.count) posts, \(personas.count) personas, following \(followedPersonaIds.count)")

            // Also load cache count for UI
            await loadCacheCount()
        } catch {
            lastError = error
            print("[FeedStore] Failed to load feed: \(error)")
        }

        isLoading = false
    }

    private func loadPosts() async throws -> [Post] {
        let url = container.postsURL
        container.startDownloadingIfNeeded(url)

        guard FileManager.default.fileExists(atPath: url.path) else {
            print("[FeedStore] Posts file not found at: \(url.path)")
            return []
        }

        let data = try Data(contentsOf: url)
        print("[FeedStore] Posts file size: \(data.count) bytes")

        do {
            return try decoder.decode([Post].self, from: data)
        } catch {
            print("[FeedStore] Failed to decode posts: \(error)")
            // Print first 500 chars of the JSON for debugging
            if let jsonString = String(data: data, encoding: .utf8) {
                print("[FeedStore] JSON preview: \(String(jsonString.prefix(500)))")
            }
            throw error
        }
    }

    private func loadPersonas() async throws -> [String: Persona] {
        let url = container.personasURL
        container.startDownloadingIfNeeded(url)

        guard FileManager.default.fileExists(atPath: url.path) else {
            print("[FeedStore] Personas file not found at: \(url.path)")
            return [:]
        }

        let data = try Data(contentsOf: url)
        let personasContainer = try decoder.decode(PersonasContainer.self, from: data)
        return personasContainer.personas
    }

    private func loadPreferences() async throws -> Preferences {
        let url = container.preferencesURL
        container.startDownloadingIfNeeded(url)

        guard FileManager.default.fileExists(atPath: url.path) else {
            print("[FeedStore] Preferences file not found, using defaults")
            return .default
        }

        let data = try Data(contentsOf: url)
        return try decoder.decode(Preferences.self, from: data)
    }

    // MARK: - Saving

    /// Save preferences to storage
    func savePreferences() async throws {
        let data = try encoder.encode(preferences)
        try data.write(to: container.preferencesURL, options: .atomic)
    }

    /// Mark all current posts as read
    func markAllAsRead() async throws {
        preferences.lastReadAt = Date()
        try await savePreferences()
    }

    // MARK: - Post Cache

    /// Load the count of cached posts (for UI display)
    func loadCacheCount() async {
        let url = container.postCacheURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            cachedPostCount = 0
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let cached = try decoder.decode([Post].self, from: data)
            cachedPostCount = cached.count
            print("[FeedStore] Cache has \(cachedPostCount) posts ready")
        } catch {
            cachedPostCount = 0
            print("[FeedStore] Failed to load cache count: \(error)")
        }
    }

    /// Load cached posts from storage
    private func loadCachedPosts() async throws -> [Post] {
        let url = container.postCacheURL
        container.startDownloadingIfNeeded(url)

        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }

        let data = try Data(contentsOf: url)
        return try decoder.decode([Post].self, from: data)
    }

    /// Reveal cached posts - moves them from cache to visible posts
    /// Returns the number of posts revealed
    @discardableResult
    func revealCachedPosts() async throws -> Int {
        let cachedPosts = try await loadCachedPosts()
        guard !cachedPosts.isEmpty else {
            print("[FeedStore] No cached posts to reveal")
            return 0
        }

        // Prepend cached posts to existing posts
        let existingPosts = posts
        let combinedPosts = cachedPosts + existingPosts

        // Save combined posts
        let postsData = try encoder.encode(combinedPosts)
        try postsData.write(to: container.postsURL, options: .atomic)

        // Clear the cache
        try FileManager.default.removeItem(at: container.postCacheURL)

        // Update state
        posts = combinedPosts
        cachedPostCount = 0

        print("[FeedStore] Revealed \(cachedPosts.count) cached posts")
        return cachedPosts.count
    }

    // MARK: - iCloud Monitoring

    private func setupiCloudMonitoring() {
        guard container.isAvailable else {
            print("[FeedStore] iCloud not available, skipping monitoring setup")
            return
        }

        metadataQuery = NSMetadataQuery()
        metadataQuery?.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        metadataQuery?.predicate = NSPredicate(format: "%K LIKE '*.json'", NSMetadataItemFSNameKey)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(metadataQueryDidUpdate),
            name: .NSMetadataQueryDidUpdate,
            object: metadataQuery
        )

        metadataQuery?.start()
    }

    @objc private func metadataQueryDidUpdate(_ notification: Notification) {
        Task { @MainActor in
            let previousCount = posts.count
            await load()

            // Notify about new posts if count increased
            let newCount = posts.count - previousCount
            if newCount > 0 {
                // Get persona names for new posts
                let newPosts = Array(posts.prefix(newCount))
                let personaNames = newPosts.compactMap { post -> String? in
                    personas[post.personaId]?.name
                }
                let uniqueNames = Array(Set(personaNames))

                await NotificationService.shared.notifyNewPosts(
                    count: newCount,
                    from: uniqueNames
                )
            }
        }
    }
}

// MARK: - Preview Support

extension FeedStore {
    static var preview: FeedStore {
        let store = FeedStore()
        store.posts = [
            Post(
                postId: "1",
                personaId: "lovelace",
                personaName: "Lovelace",
                postType: "insight",
                content: "Diffusion models don't create images. They un-destroy them.",
                timestamp: Date(),
                engagementHooks: [],
                breakthroughTriggers: ["reversal"],
                predictionViolations: [],
                patternBridges: [],
                moodElevators: [],
                bookReferences: [],
                hashtags: ["GenerativeAI", "DiffusionModels"],
                learningScore: 0.85,
                engagementScore: 0.82,
                breakthroughPotential: 0.95,
                moodElevationScore: 0.70
            )
        ]
        store.personas = [
            "lovelace": Persona(
                id: "lovelace",
                name: "Lovelace",
                glyph: "🎨",
                specialty: "Generative AI & Computational Creativity"
            )
        ]
        return store
    }
}
