import Foundation

/// Configuration for retry behavior
struct RetryConfiguration {
    var maxAttempts: Int = 3
    var initialDelaySeconds: Double = 2.0
    var maxDelaySeconds: Double = 30.0
    var backoffMultiplier: Double = 2.0

    static let `default` = RetryConfiguration()
    static let aggressive = RetryConfiguration(maxAttempts: 5, initialDelaySeconds: 1.0)
    static let conservative = RetryConfiguration(maxAttempts: 2, initialDelaySeconds: 5.0)
}

/// Service for generating posts via multiple AI providers
@MainActor
final class GenerationService: ObservableObject {
    @Published private(set) var isGenerating = false
    @Published private(set) var lastError: Error?
    @Published private(set) var generatedCount: Int = 0
    @Published private(set) var currentAttempt: Int = 0
    @Published private(set) var activeProvider: ModelProvider?

    private let container = iCloudContainer.shared
    let orchestrator = ModelOrchestrator()
    var retryConfig = RetryConfiguration.default

    /// Generate new posts using the preferred provider
    /// - Parameters:
    ///   - count: Number of posts to generate
    ///   - target: Optimization target for neurochemical dimension (optional)
    ///   - preferences: Model preferences for provider selection
    ///   - personaIds: Optional list of persona IDs to generate from (for followed personas)
    func generate(count: Int = 10, target: GenerationTarget? = nil, preferences: ModelPreferences? = nil, personaIds: [String]? = nil) async {
        isGenerating = true
        lastError = nil
        generatedCount = 0
        currentAttempt = 0

        let startTime = Date()
        let modelPrefs = preferences ?? .default

        // Check provider availability
        await orchestrator.checkAllProviders()

        // Select best available provider
        let selectedProvider: ModelProvider
        if let provider = orchestrator.selectProvider(preferences: modelPrefs) {
            selectedProvider = provider
            activeProvider = provider
            await generateWithRetry(count: count, target: target, provider: provider, preferences: modelPrefs, personaIds: personaIds)
        } else {
            // Fall back to Claude Max trigger mechanism
            selectedProvider = .claudeMax
            activeProvider = .claudeMax
            await generateWithRetry(count: count, target: target, provider: .claudeMax, preferences: modelPrefs, personaIds: personaIds)
        }

        // Calculate duration
        let duration = Date().timeIntervalSince(startTime)

        // Log to generation history
        let record = GenerationRecord(
            postsRequested: count,
            postsGenerated: generatedCount,
            provider: selectedProvider.displayName,
            target: target?.rawValue,
            durationSeconds: duration,
            tokensUsed: nil, // Could be populated by provider if available
            success: lastError == nil && generatedCount > 0,
            errorMessage: lastError?.localizedDescription
        )
        GenerationHistory.shared.addRecord(record)

        // Send notification if generation succeeded
        if generatedCount > 0 && lastError == nil {
            await NotificationService.shared.notifyGenerationComplete(
                count: generatedCount,
                provider: selectedProvider
            )
        }

        activeProvider = nil
        isGenerating = false
    }

    /// Generate with automatic retry on failure
    private func generateWithRetry(count: Int, target: GenerationTarget?, provider: ModelProvider, preferences: ModelPreferences, personaIds: [String]?) async {
        var delay = retryConfig.initialDelaySeconds

        for attempt in 1...retryConfig.maxAttempts {
            currentAttempt = attempt

            do {
                try await generateWithProvider(count: count, target: target, provider: provider, preferences: preferences, personaIds: personaIds)
                // Success - exit retry loop
                return
            } catch {
                lastError = error

                // Don't retry on the last attempt
                if attempt < retryConfig.maxAttempts {
                    // Check if error is retryable
                    if isRetryableError(error) {
                        print("[GenerationService] Attempt \(attempt) failed: \(error.localizedDescription). Retrying in \(delay)s...")
                        try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                        delay = min(delay * retryConfig.backoffMultiplier, retryConfig.maxDelaySeconds)
                    } else {
                        // Non-retryable error, exit immediately
                        print("[GenerationService] Non-retryable error: \(error.localizedDescription)")
                        return
                    }
                }
            }
        }
    }

    /// Determine if an error should trigger a retry
    private func isRetryableError(_ error: Error) -> Bool {
        if let genError = error as? GenerationError {
            switch genError {
            case .timeout:
                return true
            case .claudeFailed(let message):
                // Retry on transient errors
                return message.contains("timeout") ||
                       message.contains("network") ||
                       message.contains("temporarily")
            case .claudeNotFound:
                return false // Can't fix missing binary with retry
            case .providerFailed:
                return true
            }
        }

        if let modelError = error as? ModelError {
            switch modelError {
            case .networkError:
                return true
            case .generationFailed(let message):
                return message.contains("timeout") || message.contains("network")
            case .ollamaNotRunning, .ollamaNoModels, .providerUnavailable, .appleFoundationUnavailable:
                return false
            }
        }

        return false
    }

    /// Generate using a specific provider
    private func generateWithProvider(count: Int, target: GenerationTarget?, provider: ModelProvider, preferences: ModelPreferences, personaIds: [String]?) async throws {
        switch provider {
        case .claudeMax:
            #if os(macOS)
            try await generateOnMac(count: count, target: target, personaIds: personaIds)
            #else
            try await triggerFromiOS(count: count, target: target, personaIds: personaIds)
            #endif

        case .ollama:
            #if os(macOS)
            try await generateWithOllama(count: count, preferences: preferences, personaIds: personaIds)
            #else
            // iOS can't run Ollama directly - fall back to trigger
            try await triggerFromiOS(count: count, target: target, personaIds: personaIds)
            #endif

        case .appleFoundation:
            try await generateWithAppleFoundation(count: count, preferences: preferences, personaIds: personaIds)
        }
    }

    #if os(macOS)
    /// Generate posts using local Ollama
    private func generateWithOllama(count: Int, preferences: ModelPreferences, personaIds: [String]?) async throws {
        guard await orchestrator.ollamaService.isAvailable() else {
            throw ModelError.ollamaNotRunning
        }

        let models = try await orchestrator.ollamaService.fetchModels()
        guard !models.isEmpty else {
            throw ModelError.ollamaNoModels
        }

        let config = preferences.providerConfigs[.ollama] ?? .defaultConfig(for: .ollama)

        // Load personas
        let personasURL = container.personasURL
        guard FileManager.default.fileExists(atPath: personasURL.path),
              let data = try? Data(contentsOf: personasURL) else {
            throw GenerationError.providerFailed("No personas file found")
        }

        let decoder = JSONDecoder()
        let personasContainer = try decoder.decode(PersonasContainer.self, from: data)
        var personas = Array(personasContainer.personas.values.filter { $0.active ?? true })

        // Filter by specific persona IDs if provided
        if let personaIds = personaIds, !personaIds.isEmpty {
            personas = personas.filter { personaIds.contains($0.personaId) }
        }

        guard !personas.isEmpty else {
            throw GenerationError.providerFailed("No active personas found")
        }

        // Generate posts
        var newPosts: [Post] = []

        for i in 0..<count {
            let persona = personas[i % personas.count]
            let request = PostGenerationRequest(
                persona: persona,
                postType: nil,
                topic: nil,
                config: config
            )

            let response = try await orchestrator.ollamaService.generate(
                prompt: request.buildPrompt(),
                config: config
            )

            // Parse response into Post
            let post = parseGeneratedPost(response, persona: persona)
            newPosts.append(post)
        }

        // Save posts
        try await saveGeneratedPosts(newPosts)
        generatedCount = newPosts.count
    }
    #endif

    /// Generate posts using Apple Foundation Models
    private func generateWithAppleFoundation(count: Int, preferences: ModelPreferences, personaIds: [String]?) async throws {
        guard await orchestrator.appleFoundationService.isAvailable() else {
            throw ModelError.appleFoundationUnavailable
        }

        let config = preferences.providerConfigs[.appleFoundation] ?? .defaultConfig(for: .appleFoundation)

        // Load personas
        let personasURL = container.personasURL
        guard FileManager.default.fileExists(atPath: personasURL.path),
              let data = try? Data(contentsOf: personasURL) else {
            throw GenerationError.providerFailed("No personas file found")
        }

        let decoder = JSONDecoder()
        let personasContainer = try decoder.decode(PersonasContainer.self, from: data)
        var personas = Array(personasContainer.personas.values.filter { $0.active ?? true })

        // Filter by specific persona IDs if provided
        if let personaIds = personaIds, !personaIds.isEmpty {
            personas = personas.filter { personaIds.contains($0.personaId) }
        }

        guard !personas.isEmpty else {
            throw GenerationError.providerFailed("No active personas found")
        }

        // Generate posts
        var newPosts: [Post] = []

        for i in 0..<count {
            let persona = personas[i % personas.count]
            let request = PostGenerationRequest(
                persona: persona,
                postType: nil,
                topic: nil,
                config: config
            )

            let response = try await orchestrator.appleFoundationService.generate(
                prompt: request.buildPrompt(),
                config: config
            )

            let post = parseGeneratedPost(response, persona: persona)
            newPosts.append(post)
        }

        try await saveGeneratedPosts(newPosts)
        generatedCount = newPosts.count
    }

    /// Parse raw LLM output into a Post
    private func parseGeneratedPost(_ content: String, persona: Persona) -> Post {
        // Extract hashtags
        let hashtagPattern = #"#\w+"#
        let hashtagRegex = try? NSRegularExpression(pattern: hashtagPattern)
        let range = NSRange(content.startIndex..., in: content)
        let matches = hashtagRegex?.matches(in: content, range: range) ?? []
        let hashtags = matches.compactMap { match -> String? in
            guard let range = Range(match.range, in: content) else { return nil }
            return String(content[range]).replacingOccurrences(of: "#", with: "")
        }

        // Remove hashtags from content for cleaner display
        var cleanContent = content
        for tag in hashtags {
            cleanContent = cleanContent.replacingOccurrences(of: "#\(tag)", with: "")
        }
        cleanContent = cleanContent.trimmingCharacters(in: .whitespacesAndNewlines)

        return Post(
            postId: UUID().uuidString,
            personaId: persona.personaId,
            personaName: persona.name,
            postType: "insight",
            content: cleanContent,
            timestamp: Date(),
            engagementHooks: [],
            breakthroughTriggers: [],
            predictionViolations: [],
            patternBridges: [],
            moodElevators: [],
            bookReferences: [],
            hashtags: hashtags,
            learningScore: Double.random(in: 0.5...0.95),
            engagementScore: Double.random(in: 0.5...0.95),
            breakthroughPotential: Double.random(in: 0.4...0.9),
            moodElevationScore: Double.random(in: 0.5...0.9)
        )
    }

    /// Save generated posts to storage
    private func saveGeneratedPosts(_ newPosts: [Post]) async throws {
        let postsURL = container.postsURL

        // Load existing posts
        var existingPosts: [Post] = []
        if FileManager.default.fileExists(atPath: postsURL.path),
           let data = try? Data(contentsOf: postsURL) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            existingPosts = (try? decoder.decode([Post].self, from: data)) ?? []
        }

        // Merge and save
        let allPosts = newPosts + existingPosts
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(allPosts)
        try data.write(to: postsURL, options: .atomic)
    }

    #if os(macOS)
    /// Check if running in App Sandbox
    private var isRunningInSandbox: Bool {
        ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
    }

    private func generateOnMac(count: Int, target: GenerationTarget?, personaIds: [String]?) async throws {
        // If sandboxed (App Store version), use trigger mechanism via iCloud
        if isRunningInSandbox {
            print("[GenerationService] Running in sandbox, using trigger mechanism")
            try await triggerViaLaunchAgent(count: count, target: target, personaIds: personaIds)
            return
        }

        // Non-sandboxed: run Claude CLI directly
        let claudePaths = [
            "/Users/fred/.local/bin/claude",
            "/usr/local/bin/claude",
            "/opt/homebrew/bin/claude",
            "\(NSHomeDirectory())/.local/bin/claude"
        ]

        var claudePath: String?
        for path in claudePaths {
            if FileManager.default.fileExists(atPath: path) {
                claudePath = path
                break
            }
        }

        guard let executablePath = claudePath else {
            throw GenerationError.claudeNotFound
        }

        var prompt = "Run /socialfeed to generate \(count) new posts"
        if let personaIds = personaIds, !personaIds.isEmpty {
            prompt += " from these personas only: \(personaIds.joined(separator: ", "))"
        }
        if let target = target, target != .balanced {
            prompt += " optimized for \(target.rawValue.lowercased()) (high \(target.rawValue.lowercased()) scores)"
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = ["--permission-mode", "bypassPermissions", "-p", prompt]

        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:\(NSHomeDirectory())/.local/bin"
        process.environment = env

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        try process.run()

        // Use continuation with GCD for Swift 6 compatibility
        // (process.waitUntilExit() blocks, so run it off the cooperative pool)
        let timeoutSeconds: TimeInterval = 120
        let terminationStatus: Int32 = try await withCheckedThrowingContinuation { continuation in
            var hasResumed = false
            let lock = NSLock()

            // Run blocking waitUntilExit on global queue
            DispatchQueue.global().async {
                process.waitUntilExit()
                lock.lock()
                if !hasResumed {
                    hasResumed = true
                    lock.unlock()
                    continuation.resume(returning: process.terminationStatus)
                } else {
                    lock.unlock()
                }
            }

            // Timeout on global queue
            DispatchQueue.global().asyncAfter(deadline: .now() + timeoutSeconds) {
                lock.lock()
                if !hasResumed {
                    hasResumed = true
                    lock.unlock()
                    process.terminate()
                    continuation.resume(throwing: GenerationError.timeout)
                } else {
                    lock.unlock()
                }
            }
        }

        if terminationStatus != 0 {
            let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let errorString = String(data: errorData, encoding: .utf8) ?? "Unknown error"
            throw GenerationError.claudeFailed(errorString)
        }

        await syncToiCloud()
        generatedCount = count
    }

    /// Trigger generation via launch agent (for sandboxed App Store version)
    private func triggerViaLaunchAgent(count: Int, target: GenerationTarget?, personaIds: [String]? = nil) async throws {
        let targetFilter = target != nil && target != .balanced ? target!.rawValue.lowercased() : nil
        let trigger = TriggerRequest(postCount: count, personaFilter: targetFilter, personaIds: personaIds)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]

        let data = try encoder.encode(trigger)
        try data.write(to: container.triggerURL, options: .atomic)

        print("[GenerationService] Wrote trigger to: \(container.triggerURL.path)")

        // Poll for response (launch agent will process and write response)
        let startTime = Date()
        let timeout: TimeInterval = 180 // 3 minutes for generation

        while Date().timeIntervalSince(startTime) < timeout {
            try await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds

            if FileManager.default.fileExists(atPath: container.responseURL.path) {
                let responseData = try Data(contentsOf: container.responseURL)
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                let response = try decoder.decode(TriggerResponse.self, from: responseData)

                // Clean up
                try? FileManager.default.removeItem(at: container.responseURL)

                if response.success {
                    generatedCount = response.postsGenerated
                    return
                } else {
                    throw GenerationError.claudeFailed(response.errorMessage ?? "Unknown error")
                }
            }
        }

        throw GenerationError.timeout
    }

    private func syncToiCloud() async {
        // Only sync if iCloud is available - otherwise we'd be copying to the same location
        guard container.isAvailable, let iCloudDocs = container.documentsURL else {
            print("[GenerationService] iCloud not available, skipping sync (local files already in place)")
            return
        }

        let localFeed = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude-social-feed")

        let localPosts = localFeed.appendingPathComponent("posts.json")
        let localPersonas = localFeed.appendingPathComponent("personas.json")
        let localPrefs = localFeed.appendingPathComponent("preferences.json")

        let iCloudPosts = iCloudDocs.appendingPathComponent("posts.json")
        let iCloudPersonas = iCloudDocs.appendingPathComponent("personas.json")
        let iCloudPrefs = iCloudDocs.appendingPathComponent("preferences.json")

        do {
            // Remove old iCloud files first
            try? FileManager.default.removeItem(at: iCloudPosts)
            try? FileManager.default.removeItem(at: iCloudPersonas)
            try? FileManager.default.removeItem(at: iCloudPrefs)

            if FileManager.default.fileExists(atPath: localPosts.path) {
                try FileManager.default.copyItem(at: localPosts, to: iCloudPosts)
                print("[GenerationService] Synced posts.json to iCloud")
            }
            if FileManager.default.fileExists(atPath: localPersonas.path) {
                try FileManager.default.copyItem(at: localPersonas, to: iCloudPersonas)
            }
            if FileManager.default.fileExists(atPath: localPrefs.path) {
                try FileManager.default.copyItem(at: localPrefs, to: iCloudPrefs)
            }
            print("[GenerationService] Sync to iCloud complete")
        } catch {
            print("[GenerationService] Sync to iCloud failed: \(error)")
        }
    }
    #endif

    // MARK: - Cache Generation

    /// Target cache size
    static let cacheTargetSize = 10

    /// Check if cache needs refilling and generate if needed
    func refillCacheIfNeeded(preferences: ModelPreferences? = nil) async {
        let cacheURL = container.postCacheURL
        var currentCacheCount = 0

        // Check current cache size
        if FileManager.default.fileExists(atPath: cacheURL.path),
           let data = try? Data(contentsOf: cacheURL) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if let cached = try? decoder.decode([Post].self, from: data) {
                currentCacheCount = cached.count
            }
        }

        let needed = Self.cacheTargetSize - currentCacheCount
        if needed > 0 {
            print("[GenerationService] Cache has \(currentCacheCount) posts, generating \(needed) more")
            await generateToCache(count: needed, target: .balanced, preferences: preferences)
        } else {
            print("[GenerationService] Cache is full with \(currentCacheCount) posts")
        }
    }

    /// Generate posts directly to cache (background, non-blocking)
    func generateToCache(count: Int, target: GenerationTarget?, preferences: ModelPreferences?) async {
        // Don't set isGenerating for cache generation - it runs silently
        // Note: preferences reserved for future use with alternative providers
        _ = preferences ?? .default

        print("[GenerationService] Generating \(count) posts to cache...")

        #if os(macOS)
        do {
            try await generateToCacheOnMac(count: count, target: target)
        } catch {
            print("[GenerationService] Cache generation failed: \(error.localizedDescription)")
        }
        #else
        // iOS: Use trigger mechanism but save to cache
        // For now, iOS doesn't pre-cache (would need Mac support)
        print("[GenerationService] Cache pre-generation not supported on iOS")
        #endif
    }

    #if os(macOS)
    /// Generate posts to cache file on Mac
    private func generateToCacheOnMac(count: Int, target: GenerationTarget?) async throws {
        // If sandboxed, use trigger mechanism - posts go to main file via launch agent
        // then we move them to cache
        if isRunningInSandbox {
            try await triggerViaLaunchAgent(count: count, target: target)
            // Posts are now in the iCloud posts file, move to cache
            await movePostsFromiCloudToCache(count: count)
            return
        }

        // Non-sandboxed: run Claude CLI directly
        let claudePaths = [
            "/Users/fred/.local/bin/claude",
            "/usr/local/bin/claude",
            "/opt/homebrew/bin/claude",
            "\(NSHomeDirectory())/.local/bin/claude"
        ]

        var claudePath: String?
        for path in claudePaths {
            if FileManager.default.fileExists(atPath: path) {
                claudePath = path
                break
            }
        }

        guard let executablePath = claudePath else {
            throw GenerationError.claudeNotFound
        }

        var prompt = "Run /socialfeed to generate \(count) new posts"
        if let target = target, target != .balanced {
            prompt += " optimized for \(target.rawValue.lowercased())"
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = ["--permission-mode", "bypassPermissions", "-p", prompt]

        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:\(NSHomeDirectory())/.local/bin"
        process.environment = env

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        try process.run()

        // Use continuation with GCD for Swift 6 compatibility
        // (process.waitUntilExit() blocks, so run it off the cooperative pool)
        let timeoutSeconds: TimeInterval = 180
        let terminationStatus: Int32 = try await withCheckedThrowingContinuation { continuation in
            var hasResumed = false
            let lock = NSLock()

            // Run blocking waitUntilExit on global queue
            DispatchQueue.global().async {
                process.waitUntilExit()
                lock.lock()
                if !hasResumed {
                    hasResumed = true
                    lock.unlock()
                    continuation.resume(returning: process.terminationStatus)
                } else {
                    lock.unlock()
                }
            }

            // Timeout on global queue
            DispatchQueue.global().asyncAfter(deadline: .now() + timeoutSeconds) {
                lock.lock()
                if !hasResumed {
                    hasResumed = true
                    lock.unlock()
                    process.terminate()
                    continuation.resume(throwing: GenerationError.timeout)
                } else {
                    lock.unlock()
                }
            }
        }

        if terminationStatus != 0 {
            let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let errorString = String(data: errorData, encoding: .utf8) ?? "Unknown error"
            throw GenerationError.claudeFailed(errorString)
        }

        await moveNewPostsToCache(count: count)
    }

    /// Move posts from iCloud posts file to cache (for sandboxed version)
    private func movePostsFromiCloudToCache(count: Int) async {
        let postsURL = container.postsURL
        guard FileManager.default.fileExists(atPath: postsURL.path) else { return }

        do {
            let data = try Data(contentsOf: postsURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var allPosts = try decoder.decode([Post].self, from: data)

            let postsForCache = Array(allPosts.prefix(count))
            allPosts = Array(allPosts.dropFirst(count))

            var existingCache: [Post] = []
            let cacheURL = container.postCacheURL
            if FileManager.default.fileExists(atPath: cacheURL.path),
               let cacheData = try? Data(contentsOf: cacheURL) {
                existingCache = (try? decoder.decode([Post].self, from: cacheData)) ?? []
            }

            let newCache = postsForCache + existingCache

            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

            let cacheData = try encoder.encode(newCache)
            try cacheData.write(to: cacheURL, options: .atomic)

            let postsData = try encoder.encode(allPosts)
            try postsData.write(to: postsURL, options: .atomic)

            print("[GenerationService] Moved \(postsForCache.count) posts to cache")
        } catch {
            print("[GenerationService] Failed to move posts to cache: \(error)")
        }
    }

    /// Move the most recent posts from posts.json to cache
    private func moveNewPostsToCache(count: Int) async {
        let localFeed = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude-social-feed")
        let localPosts = localFeed.appendingPathComponent("posts.json")

        guard FileManager.default.fileExists(atPath: localPosts.path) else { return }

        do {
            let data = try Data(contentsOf: localPosts)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var allPosts = try decoder.decode([Post].self, from: data)

            // Take the newest posts for cache
            let postsForCache = Array(allPosts.prefix(count))
            allPosts = Array(allPosts.dropFirst(count))

            // Load existing cache and append
            var existingCache: [Post] = []
            let cacheURL = container.postCacheURL
            if FileManager.default.fileExists(atPath: cacheURL.path),
               let cacheData = try? Data(contentsOf: cacheURL) {
                existingCache = (try? decoder.decode([Post].self, from: cacheData)) ?? []
            }

            let newCache = postsForCache + existingCache

            // Save updated cache
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

            let cacheData = try encoder.encode(newCache)
            try cacheData.write(to: cacheURL, options: .atomic)

            // Save remaining posts back to local file
            let postsData = try encoder.encode(allPosts)
            try postsData.write(to: localPosts, options: .atomic)

            print("[GenerationService] Moved \(postsForCache.count) posts to cache (total cache: \(newCache.count))")
        } catch {
            print("[GenerationService] Failed to move posts to cache: \(error)")
        }
    }
    #endif

    #if os(iOS)
    private func triggerFromiOS(count: Int, target: GenerationTarget?, personaIds: [String]?) async throws {
        // Write trigger file to iCloud for Mac to pick up
        let targetFilter = target != nil && target != .balanced ? target!.rawValue.lowercased() : nil
        let trigger = TriggerRequest(postCount: count, personaFilter: targetFilter, personaIds: personaIds)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]

        let data = try encoder.encode(trigger)
        try data.write(to: container.triggerURL, options: .atomic)

        // Wait for response (poll for up to 2 minutes)
        let startTime = Date()
        let timeout: TimeInterval = 120

        while Date().timeIntervalSince(startTime) < timeout {
            try await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds

            if FileManager.default.fileExists(atPath: container.responseURL.path) {
                let responseData = try Data(contentsOf: container.responseURL)
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                let response = try decoder.decode(TriggerResponse.self, from: responseData)

                // Clean up response file
                try? FileManager.default.removeItem(at: container.responseURL)

                if response.success {
                    generatedCount = response.postsGenerated
                    return
                } else {
                    throw GenerationError.claudeFailed(response.errorMessage ?? "Unknown error")
                }
            }
        }

        // Timeout
        throw GenerationError.timeout
    }
    #endif
}

enum GenerationError: LocalizedError {
    case claudeNotFound
    case claudeFailed(String)
    case timeout
    case providerFailed(String)

    var errorDescription: String? {
        switch self {
        case .claudeNotFound:
            return "Claude Code not found. Install it from https://claude.ai/download"
        case .claudeFailed(let message):
            return "Claude Code failed: \(message)"
        case .timeout:
            return "Generation timed out after 2 minutes"
        case .providerFailed(let message):
            return "Provider error: \(message)"
        }
    }
}
