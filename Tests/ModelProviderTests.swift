import XCTest
@testable import ASFClient_macOS

final class ModelProviderTests: XCTestCase {

    // MARK: - ModelProvider Tests

    func testModelProviderCases() {
        XCTAssertEqual(ModelProvider.allCases.count, 3)
        XCTAssertTrue(ModelProvider.allCases.contains(.claudeMax))
        XCTAssertTrue(ModelProvider.allCases.contains(.ollama))
        XCTAssertTrue(ModelProvider.allCases.contains(.appleFoundation))
    }

    func testModelProviderDisplayNames() {
        XCTAssertEqual(ModelProvider.claudeMax.displayName, "Claude Max")
        XCTAssertEqual(ModelProvider.ollama.displayName, "Ollama (Local)")
        XCTAssertEqual(ModelProvider.appleFoundation.displayName, "Apple Intelligence")
    }

    func testModelProviderIcons() {
        XCTAssertEqual(ModelProvider.claudeMax.icon, "sparkles")
        XCTAssertEqual(ModelProvider.ollama.icon, "desktopcomputer")
        XCTAssertEqual(ModelProvider.appleFoundation.icon, "apple.logo")
    }

    func testModelProviderRequiresMac() {
        XCTAssertTrue(ModelProvider.claudeMax.requiresMac)
        XCTAssertTrue(ModelProvider.ollama.requiresMac)
        XCTAssertFalse(ModelProvider.appleFoundation.requiresMac)
    }

    // MARK: - ModelConfiguration Tests

    func testDefaultConfigurations() {
        let claudeConfig = ModelConfiguration.defaultConfig(for: .claudeMax)
        XCTAssertEqual(claudeConfig.provider, .claudeMax)
        XCTAssertEqual(claudeConfig.temperature, 0.7, accuracy: 0.01)
        XCTAssertTrue(claudeConfig.isEnabled)

        let ollamaConfig = ModelConfiguration.defaultConfig(for: .ollama)
        XCTAssertEqual(ollamaConfig.provider, .ollama)
        XCTAssertEqual(ollamaConfig.modelName, "llama3.2")
        XCTAssertEqual(ollamaConfig.maxTokens, 2048)
        XCTAssertFalse(ollamaConfig.isEnabled)  // Not enabled by default

        let appleConfig = ModelConfiguration.defaultConfig(for: .appleFoundation)
        XCTAssertEqual(appleConfig.provider, .appleFoundation)
        XCTAssertFalse(appleConfig.isEnabled)
    }

    func testModelConfigurationJSONRoundTrip() throws {
        var config = ModelConfiguration.defaultConfig(for: .ollama)
        config.modelName = "mistral:latest"
        config.temperature = 0.8

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(config)
        let decoded = try decoder.decode(ModelConfiguration.self, from: data)

        XCTAssertEqual(decoded.modelName, "mistral:latest")
        XCTAssertEqual(decoded.temperature, 0.8, accuracy: 0.01)
    }

    // MARK: - ModelPreferences Tests

    func testDefaultModelPreferences() {
        let prefs = ModelPreferences.default

        XCTAssertEqual(prefs.defaultProvider, .claudeMax)
        XCTAssertEqual(prefs.enabledProviders, [.claudeMax])
        XCTAssertTrue(prefs.personaModelOverrides.isEmpty)
        XCTAssertTrue(prefs.postTypeModelOverrides.isEmpty)
    }

    func testModelPreferencesContainsAllProviderConfigs() {
        let prefs = ModelPreferences.default

        XCTAssertNotNil(prefs.providerConfigs[.claudeMax])
        XCTAssertNotNil(prefs.providerConfigs[.ollama])
        XCTAssertNotNil(prefs.providerConfigs[.appleFoundation])
    }

    // MARK: - ModelError Tests

    func testModelErrorDescriptions() {
        let ollamaError = ModelError.ollamaNotRunning
        XCTAssertNotNil(ollamaError.errorDescription)
        XCTAssertTrue(ollamaError.errorDescription!.contains("Ollama"))

        let appleError = ModelError.appleFoundationUnavailable
        XCTAssertNotNil(appleError.errorDescription)
        XCTAssertTrue(appleError.errorDescription!.contains("Apple Intelligence"))

        let networkError = ModelError.networkError(NSError(domain: "test", code: -1))
        XCTAssertTrue(networkError.errorDescription!.contains("Network"))
    }
}
