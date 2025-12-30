import Foundation

/// Service for interacting with Apple Foundation Models (on-device AI)
/// Available on macOS 26+ and iOS 18.4+
@MainActor
final class AppleFoundationService: ObservableObject, ModelProviderService {
    // MARK: - Published State

    @Published private(set) var isSupported = false
    @Published private(set) var lastError: Error?

    // MARK: - Configuration

    let provider = ModelProvider.appleFoundation

    // MARK: - Initialization

    init() {
        checkSupport()
    }

    // MARK: - Support Check

    private func checkSupport() {
        // Check OS version requirements
        #if os(macOS)
        if #available(macOS 26.0, *) {
            isSupported = true
        } else {
            isSupported = false
        }
        #elseif os(iOS)
        if #available(iOS 18.4, *) {
            isSupported = true
        } else {
            isSupported = false
        }
        #else
        isSupported = false
        #endif
    }

    // MARK: - ModelProviderService

    func isAvailable() async -> Bool {
        guard isSupported else {
            return false
        }

        // Check if Foundation Models are available on this device
        // This may require device capability checks
        #if os(macOS)
        if #available(macOS 26.0, *) {
            return await checkFoundationModelsAvailability()
        }
        #elseif os(iOS)
        if #available(iOS 18.4, *) {
            return await checkFoundationModelsAvailability()
        }
        #endif

        return false
    }

    func generate(prompt: String, config: ModelConfiguration) async throws -> String {
        guard await isAvailable() else {
            throw ModelError.appleFoundationUnavailable
        }

        #if os(macOS)
        if #available(macOS 26.0, *) {
            return try await generateWithFoundationModels(prompt: prompt, config: config)
        }
        #elseif os(iOS)
        if #available(iOS 18.4, *) {
            return try await generateWithFoundationModels(prompt: prompt, config: config)
        }
        #endif

        throw ModelError.appleFoundationUnavailable
    }

    // MARK: - Private Implementation

    private func checkFoundationModelsAvailability() async -> Bool {
        // TODO: When FoundationModels framework is available, check:
        // - Device has Apple Silicon
        // - Models are downloaded
        // - User has enabled Apple Intelligence

        // For now, return true if OS version is supported
        // Real implementation will use FoundationModels.isAvailable()
        return isSupported
    }

    private func generateWithFoundationModels(prompt: String, config: ModelConfiguration) async throws -> String {
        // TODO: Implement actual Foundation Models generation when SDK is available
        //
        // Expected API (based on WWDC 2024/2025 previews):
        //
        // import FoundationModels
        //
        // let session = LanguageModelSession()
        // let response = try await session.respond(to: prompt)
        // return response.content
        //

        // For now, throw unavailable error with helpful message
        throw ModelError.generationFailed(
            "Apple Foundation Models integration is prepared but awaiting SDK availability. " +
            "This feature will activate automatically when running on macOS 26+ or iOS 18.4+ " +
            "with Apple Intelligence enabled."
        )
    }

    // MARK: - Status

    var statusMessage: String {
        if !isSupported {
            #if os(macOS)
            return "Requires macOS 26 or later"
            #elseif os(iOS)
            return "Requires iOS 18.4 or later"
            #else
            return "Not supported on this platform"
            #endif
        }

        return "Available (on-device)"
    }

    var detailedDescription: String {
        """
        Apple Foundation Models provide on-device AI generation using Apple Intelligence.

        Benefits:
        - Completely private (on-device processing)
        - No internet required
        - No API costs
        - Fast response times

        Requirements:
        - macOS 26+ or iOS 18.4+
        - Apple Silicon device
        - Apple Intelligence enabled in Settings

        Note: Capabilities are limited compared to cloud models, but improving rapidly.
        """
    }
}

// MARK: - Preview Support

extension AppleFoundationService {
    static var preview: AppleFoundationService {
        let service = AppleFoundationService()
        service.isSupported = true
        return service
    }

    static var unsupportedPreview: AppleFoundationService {
        let service = AppleFoundationService()
        service.isSupported = false
        return service
    }
}
