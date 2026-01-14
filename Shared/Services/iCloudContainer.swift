import Foundation

/// Manages access to the iCloud container for feed data
final class iCloudContainer {
    static let shared = iCloudContainer()

    /// The iCloud container identifier
    static let containerIdentifier = "iCloud.com.nimblebooks.agenticfeed"

    /// The ubiquity container URL (iCloud Drive)
    var containerURL: URL? {
        FileManager.default.url(forUbiquityContainerIdentifier: Self.containerIdentifier)
    }

    /// The Documents folder within the iCloud container
    var documentsURL: URL? {
        containerURL?.appendingPathComponent("Documents")
    }

    /// Check if iCloud is available
    var isAvailable: Bool {
        containerURL != nil
    }

    #if os(macOS)
    /// The local Claude social feed directory (Mac only)
    var localClaudeFeedURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude-social-feed")
    }

    /// Check if local Claude feed exists
    var hasLocalClaudeFeed: Bool {
        FileManager.default.fileExists(atPath: localClaudeFeedURL.appendingPathComponent("posts.json").path)
    }
    #endif

    /// Local fallback directory when iCloud is unavailable
    var localFallbackURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("asf-client")
    }

    /// The active storage directory for reading
    /// Priority: iCloud > local Claude feed (Mac) > app support fallback
    var activeDirectory: URL {
        // If iCloud is available, use it
        if let iCloudDocs = documentsURL {
            return iCloudDocs
        }

        #if os(macOS)
        // On Mac, fall back to local Claude feed if it exists
        if hasLocalClaudeFeed {
            return localClaudeFeedURL
        }
        #endif

        return localFallbackURL
    }

    // MARK: - File URLs

    var postsURL: URL {
        activeDirectory.appendingPathComponent("posts.json")
    }

    var personasURL: URL {
        activeDirectory.appendingPathComponent("personas.json")
    }

    /// User-created personas (separate from system personas)
    var userPersonasURL: URL {
        activeDirectory.appendingPathComponent("user_personas.json")
    }

    /// Full persona pool (~1000 personas for discovery)
    var personaPoolURL: URL {
        activeDirectory.appendingPathComponent("persona_pool.json")
    }

    var preferencesURL: URL {
        activeDirectory.appendingPathComponent("preferences.json")
    }

    var triggerURL: URL {
        activeDirectory.appendingPathComponent("trigger.json")
    }

    var responseURL: URL {
        activeDirectory.appendingPathComponent("response.json")
    }

    /// Subscription receipt data
    var subscriptionReceiptURL: URL {
        activeDirectory.appendingPathComponent("subscription_receipt.json")
    }

    /// Pre-cached posts for instant loading
    var postCacheURL: URL {
        activeDirectory.appendingPathComponent("post_cache.json")
    }

    // MARK: - Initialization

    private init() {
        ensureDirectoryExists()
        logActiveDirectory()
    }

    private func logActiveDirectory() {
        print("[iCloudContainer] Active directory: \(activeDirectory.path)")
        print("[iCloudContainer] iCloud available: \(isAvailable)")
        #if os(macOS)
        print("[iCloudContainer] Local Claude feed exists: \(hasLocalClaudeFeed)")
        #endif
    }

    /// Ensure the storage directory exists
    func ensureDirectoryExists() {
        let url = activeDirectory
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }

    /// Start downloading a file from iCloud if needed
    func startDownloadingIfNeeded(_ url: URL) {
        guard FileManager.default.isUbiquitousItem(at: url) else { return }

        do {
            try FileManager.default.startDownloadingUbiquitousItem(at: url)
        } catch {
            print("Failed to start downloading \(url.lastPathComponent): \(error)")
        }
    }

    /// Check if a file is fully downloaded from iCloud
    func isDownloaded(_ url: URL) -> Bool {
        guard FileManager.default.isUbiquitousItem(at: url) else {
            return FileManager.default.fileExists(atPath: url.path)
        }

        var isDownloaded: AnyObject?
        do {
            try (url as NSURL).getResourceValue(&isDownloaded, forKey: .ubiquitousItemDownloadingStatusKey)
            if let status = isDownloaded as? String {
                return status == URLUbiquitousItemDownloadingStatus.current.rawValue
            }
        } catch {
            print("Failed to check download status: \(error)")
        }
        return false
    }
}

// MARK: - Mac-specific: Sync operations

#if os(macOS)
extension iCloudContainer {
    /// Sync local Claude feed to iCloud container (if iCloud is available)
    func syncFromLocalClaudeFeed() async throws {
        guard isAvailable, let iCloudDocs = documentsURL else {
            print("[iCloudContainer] iCloud not available, skipping sync")
            return
        }

        let localPosts = localClaudeFeedURL.appendingPathComponent("posts.json")
        let localPersonas = localClaudeFeedURL.appendingPathComponent("personas.json")
        let localPrefs = localClaudeFeedURL.appendingPathComponent("preferences.json")

        let iCloudPosts = iCloudDocs.appendingPathComponent("posts.json")
        let iCloudPersonas = iCloudDocs.appendingPathComponent("personas.json")
        let iCloudPrefs = iCloudDocs.appendingPathComponent("preferences.json")

        // Remove existing iCloud files first
        try? FileManager.default.removeItem(at: iCloudPosts)
        try? FileManager.default.removeItem(at: iCloudPersonas)
        try? FileManager.default.removeItem(at: iCloudPrefs)

        if FileManager.default.fileExists(atPath: localPosts.path) {
            try FileManager.default.copyItem(at: localPosts, to: iCloudPosts)
        }
        if FileManager.default.fileExists(atPath: localPersonas.path) {
            try FileManager.default.copyItem(at: localPersonas, to: iCloudPersonas)
        }
        if FileManager.default.fileExists(atPath: localPrefs.path) {
            try FileManager.default.copyItem(at: localPrefs, to: iCloudPrefs)
        }

        print("[iCloudContainer] Synced local feed to iCloud")
    }
}
#endif
