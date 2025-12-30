import Foundation

/// Available AI model providers for post generation
enum ModelProvider: String, Codable, CaseIterable, Identifiable {
    case claudeMax = "claude_max"
    case ollama = "ollama"
    case appleFoundation = "apple_foundation"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claudeMax: return "Claude Max"
        case .ollama: return "Ollama (Local)"
        case .appleFoundation: return "Apple Intelligence"
        }
    }

    var icon: String {
        switch self {
        case .claudeMax: return "sparkles"
        case .ollama: return "desktopcomputer"
        case .appleFoundation: return "apple.logo"
        }
    }

    var description: String {
        switch self {
        case .claudeMax:
            return "Uses Claude Code CLI with your Claude Max subscription"
        case .ollama:
            return "Local AI models running on your Mac via Ollama"
        case .appleFoundation:
            return "On-device Apple Intelligence (macOS 26+)"
        }
    }

    /// Whether this provider requires macOS (cannot run on iOS directly)
    var requiresMac: Bool {
        switch self {
        case .claudeMax: return true
        case .ollama: return true
        case .appleFoundation: return false // Can run on iOS 18.4+
        }
    }
}

/// Configuration for a specific model provider
struct ModelConfiguration: Codable, Equatable {
    var provider: ModelProvider
    var modelName: String?          // e.g., "llama3.2", "mistral" for Ollama
    var temperature: Double         // 0.0-1.0
    var maxTokens: Int?
    var systemPrompt: String?
    var isEnabled: Bool

    static func defaultConfig(for provider: ModelProvider) -> ModelConfiguration {
        switch provider {
        case .claudeMax:
            return ModelConfiguration(
                provider: .claudeMax,
                modelName: nil,
                temperature: 0.7,
                maxTokens: nil,
                systemPrompt: nil,
                isEnabled: true
            )
        case .ollama:
            return ModelConfiguration(
                provider: .ollama,
                modelName: "llama3.2",
                temperature: 0.7,
                maxTokens: 2048,
                systemPrompt: nil,
                isEnabled: false
            )
        case .appleFoundation:
            return ModelConfiguration(
                provider: .appleFoundation,
                modelName: nil,
                temperature: 0.7,
                maxTokens: 1024,
                systemPrompt: nil,
                isEnabled: false
            )
        }
    }

    enum CodingKeys: String, CodingKey {
        case provider
        case modelName = "model_name"
        case temperature
        case maxTokens = "max_tokens"
        case systemPrompt = "system_prompt"
        case isEnabled = "is_enabled"
    }
}

/// Represents an available Ollama model
struct OllamaModel: Identifiable, Codable {
    let name: String
    let size: Int64?
    let digest: String?
    let modifiedAt: Date?

    var id: String { name }

    /// Display name without tag suffix
    var displayName: String {
        if let colonIndex = name.firstIndex(of: ":") {
            return String(name[..<colonIndex])
        }
        return name
    }

    /// Human-readable size
    var sizeString: String {
        guard let size = size else { return "" }
        let gb = Double(size) / 1_000_000_000
        if gb >= 1 {
            return String(format: "%.1f GB", gb)
        }
        let mb = Double(size) / 1_000_000
        return String(format: "%.0f MB", mb)
    }

    enum CodingKeys: String, CodingKey {
        case name
        case size
        case digest
        case modifiedAt = "modified_at"
    }
}

/// Response from Ollama API listing models
struct OllamaModelsResponse: Codable {
    let models: [OllamaModel]
}

/// Errors that can occur during model operations
enum ModelError: LocalizedError {
    case providerUnavailable(ModelProvider)
    case ollamaNotRunning
    case ollamaNoModels
    case appleFoundationUnavailable
    case generationFailed(String)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .providerUnavailable(let provider):
            return "\(provider.displayName) is not available"
        case .ollamaNotRunning:
            return "Ollama is not running. Start Ollama and try again."
        case .ollamaNoModels:
            return "No models installed in Ollama. Run 'ollama pull llama3.2' to install a model."
        case .appleFoundationUnavailable:
            return "Apple Intelligence requires macOS 26+ or iOS 18.4+"
        case .generationFailed(let message):
            return "Generation failed: \(message)"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        }
    }
}

// MARK: - Model Preferences

/// User preferences for model selection
struct ModelPreferences: Codable, Equatable {
    var enabledProviders: [ModelProvider]
    var providerConfigs: [ModelProvider: ModelConfiguration]
    var defaultProvider: ModelProvider
    var personaModelOverrides: [String: ModelProvider]
    var postTypeModelOverrides: [String: ModelProvider]

    static let `default` = ModelPreferences(
        enabledProviders: [.claudeMax],
        providerConfigs: [
            .claudeMax: .defaultConfig(for: .claudeMax),
            .ollama: .defaultConfig(for: .ollama),
            .appleFoundation: .defaultConfig(for: .appleFoundation)
        ],
        defaultProvider: .claudeMax,
        personaModelOverrides: [:],
        postTypeModelOverrides: [:]
    )

    enum CodingKeys: String, CodingKey {
        case enabledProviders = "enabled_providers"
        case providerConfigs = "provider_configs"
        case defaultProvider = "default_provider"
        case personaModelOverrides = "persona_model_overrides"
        case postTypeModelOverrides = "post_type_model_overrides"
    }

    init(
        enabledProviders: [ModelProvider] = [.claudeMax],
        providerConfigs: [ModelProvider: ModelConfiguration] = [:],
        defaultProvider: ModelProvider = .claudeMax,
        personaModelOverrides: [String: ModelProvider] = [:],
        postTypeModelOverrides: [String: ModelProvider] = [:]
    ) {
        self.enabledProviders = enabledProviders
        self.defaultProvider = defaultProvider
        self.personaModelOverrides = personaModelOverrides
        self.postTypeModelOverrides = postTypeModelOverrides

        // Ensure all providers have configs
        var configs = providerConfigs
        for provider in ModelProvider.allCases {
            if configs[provider] == nil {
                configs[provider] = .defaultConfig(for: provider)
            }
        }
        self.providerConfigs = configs
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        enabledProviders = try container.decodeIfPresent([ModelProvider].self, forKey: .enabledProviders) ?? [.claudeMax]
        defaultProvider = try container.decodeIfPresent(ModelProvider.self, forKey: .defaultProvider) ?? .claudeMax
        personaModelOverrides = try container.decodeIfPresent([String: ModelProvider].self, forKey: .personaModelOverrides) ?? [:]
        postTypeModelOverrides = try container.decodeIfPresent([String: ModelProvider].self, forKey: .postTypeModelOverrides) ?? [:]

        // Decode provider configs with string keys
        if let configsDict = try container.decodeIfPresent([String: ModelConfiguration].self, forKey: .providerConfigs) {
            var configs: [ModelProvider: ModelConfiguration] = [:]
            for (key, value) in configsDict {
                if let provider = ModelProvider(rawValue: key) {
                    configs[provider] = value
                }
            }
            providerConfigs = configs
        } else {
            providerConfigs = [:]
        }

        // Ensure all providers have configs
        for provider in ModelProvider.allCases {
            if providerConfigs[provider] == nil {
                providerConfigs[provider] = .defaultConfig(for: provider)
            }
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(enabledProviders, forKey: .enabledProviders)
        try container.encode(defaultProvider, forKey: .defaultProvider)
        try container.encode(personaModelOverrides, forKey: .personaModelOverrides)
        try container.encode(postTypeModelOverrides, forKey: .postTypeModelOverrides)

        // Encode provider configs with string keys
        var configsDict: [String: ModelConfiguration] = [:]
        for (key, value) in providerConfigs {
            configsDict[key.rawValue] = value
        }
        try container.encode(configsDict, forKey: .providerConfigs)
    }
}
