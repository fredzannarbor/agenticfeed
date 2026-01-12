import Foundation

/// Orchestrates model selection and generation across multiple providers
@MainActor
final class ModelOrchestrator: ObservableObject {
    // MARK: - Published State

    @Published private(set) var providerStatus: [ModelProvider: Bool] = [:]
    @Published private(set) var isCheckingStatus = false
    @Published private(set) var lastError: Error?

    // MARK: - Services

    let ollamaService = OllamaService()
    let appleFoundationService = AppleFoundationService()

    // MARK: - Initialization

    init() {
        // Initialize status for all providers
        for provider in ModelProvider.allCases {
            providerStatus[provider] = false
        }
    }

    // MARK: - Status Checking

    /// Check availability of all providers
    func checkAllProviders() async {
        isCheckingStatus = true

        async let claudeStatus = checkClaudeMax()
        async let ollamaStatus = ollamaService.isAvailable()
        async let appleStatus = appleFoundationService.isAvailable()

        let (claude, ollama, apple) = await (claudeStatus, ollamaStatus, appleStatus)

        providerStatus[.claudeMax] = claude
        providerStatus[.ollama] = ollama
        providerStatus[.appleFoundation] = apple

        // Also refresh Ollama models if available
        if ollama {
            await ollamaService.refreshModels()
        }

        isCheckingStatus = false
    }

    /// Check if Claude Max (via Claude Code) is available
    private func checkClaudeMax() async -> Bool {
        #if os(macOS)
        // Check if Claude Code CLI is available
        let paths = [
            "/Users/fred/.local/bin/claude",  // User's actual install location
            "/usr/local/bin/claude",
            "/opt/homebrew/bin/claude",
            NSHomeDirectory() + "/.local/bin/claude"
        ]

        for path in paths {
            if FileManager.default.fileExists(atPath: path) {
                return true
            }
        }
        return false
        #else
        // iOS cannot run Claude directly, but can trigger Mac
        return false
        #endif
    }

    // MARK: - Provider Selection

    /// Select the best available provider based on preferences and overrides
    func selectProvider(
        preferences: ModelPreferences,
        personaId: String? = nil,
        postType: String? = nil
    ) -> ModelProvider? {
        // 1. Check persona override
        if let personaId = personaId,
           let override = preferences.personaModelOverrides[personaId],
           isProviderAvailable(override, preferences: preferences) {
            return override
        }

        // 2. Check post type override
        if let postType = postType,
           let override = preferences.postTypeModelOverrides[postType],
           isProviderAvailable(override, preferences: preferences) {
            return override
        }

        // 3. Use default provider if available
        if isProviderAvailable(preferences.defaultProvider, preferences: preferences) {
            return preferences.defaultProvider
        }

        // 4. Fall back to any enabled provider
        for provider in preferences.enabledProviders {
            if isProviderAvailable(provider, preferences: preferences) {
                return provider
            }
        }

        return nil
    }

    /// Check if a specific provider is available and enabled
    private func isProviderAvailable(_ provider: ModelProvider, preferences: ModelPreferences) -> Bool {
        guard preferences.enabledProviders.contains(provider) else {
            return false
        }

        guard let status = providerStatus[provider], status else {
            return false
        }

        return true
    }

    // MARK: - Generation

    /// Generate content using the appropriate provider
    func generate(
        prompt: String,
        preferences: ModelPreferences,
        personaId: String? = nil,
        postType: String? = nil
    ) async throws -> GenerationResult {
        let startTime = Date()

        guard let provider = selectProvider(
            preferences: preferences,
            personaId: personaId,
            postType: postType
        ) else {
            throw ModelError.providerUnavailable(.claudeMax)
        }

        let config = preferences.providerConfigs[provider] ?? .defaultConfig(for: provider)

        let text: String
        switch provider {
        case .claudeMax:
            // Claude Max uses the existing GenerationService flow
            throw ModelError.generationFailed(
                "Claude Max generation should use GenerationService directly"
            )

        case .ollama:
            text = try await ollamaService.generate(prompt: prompt, config: config)

        case .appleFoundation:
            text = try await appleFoundationService.generate(prompt: prompt, config: config)
        }

        let duration = Date().timeIntervalSince(startTime)

        return GenerationResult(
            text: text,
            provider: provider,
            modelName: config.modelName,
            tokensUsed: nil,
            generationTime: duration
        )
    }

    /// Generate a post for a specific persona
    func generatePost(
        for persona: Persona,
        postType: String? = nil,
        topic: String? = nil,
        preferences: ModelPreferences
    ) async throws -> GenerationResult {
        let request = PostGenerationRequest(
            persona: persona,
            postType: postType,
            topic: topic,
            config: preferences.providerConfigs[preferences.defaultProvider] ?? .defaultConfig(for: .claudeMax)
        )

        return try await generate(
            prompt: request.buildPrompt(),
            preferences: preferences,
            personaId: persona.personaId,
            postType: postType
        )
    }
}

// MARK: - Preview Support

extension ModelOrchestrator {
    static var preview: ModelOrchestrator {
        let orchestrator = ModelOrchestrator()
        orchestrator.providerStatus = [
            .claudeMax: true,
            .ollama: true,
            .appleFoundation: false
        ]
        return orchestrator
    }
}
