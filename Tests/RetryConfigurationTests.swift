import XCTest
@testable import ASFClient_macOS

final class RetryConfigurationTests: XCTestCase {

    // MARK: - Default Configuration

    func testDefaultConfiguration() {
        let config = RetryConfiguration.default

        XCTAssertEqual(config.maxAttempts, 3)
        XCTAssertEqual(config.initialDelaySeconds, 2.0, accuracy: 0.01)
        XCTAssertEqual(config.maxDelaySeconds, 30.0, accuracy: 0.01)
        XCTAssertEqual(config.backoffMultiplier, 2.0, accuracy: 0.01)
    }

    func testAggressiveConfiguration() {
        let config = RetryConfiguration.aggressive

        XCTAssertEqual(config.maxAttempts, 5)
        XCTAssertEqual(config.initialDelaySeconds, 1.0, accuracy: 0.01)
    }

    func testConservativeConfiguration() {
        let config = RetryConfiguration.conservative

        XCTAssertEqual(config.maxAttempts, 2)
        XCTAssertEqual(config.initialDelaySeconds, 5.0, accuracy: 0.01)
    }

    // MARK: - Exponential Backoff Calculation

    func testExponentialBackoffProgression() {
        let config = RetryConfiguration.default

        var delay = config.initialDelaySeconds

        // First retry: 2 seconds
        XCTAssertEqual(delay, 2.0, accuracy: 0.01)

        // Second retry: 4 seconds
        delay = min(delay * config.backoffMultiplier, config.maxDelaySeconds)
        XCTAssertEqual(delay, 4.0, accuracy: 0.01)

        // Third retry: 8 seconds
        delay = min(delay * config.backoffMultiplier, config.maxDelaySeconds)
        XCTAssertEqual(delay, 8.0, accuracy: 0.01)

        // Fourth retry: 16 seconds
        delay = min(delay * config.backoffMultiplier, config.maxDelaySeconds)
        XCTAssertEqual(delay, 16.0, accuracy: 0.01)

        // Fifth retry: capped at 30 seconds
        delay = min(delay * config.backoffMultiplier, config.maxDelaySeconds)
        XCTAssertEqual(delay, 30.0, accuracy: 0.01)
    }

    // MARK: - GenerationError Tests

    func testGenerationErrorDescriptions() {
        let notFoundError = GenerationError.claudeNotFound
        XCTAssertTrue(notFoundError.errorDescription!.contains("Claude Code not found"))

        let failedError = GenerationError.claudeFailed("Test failure")
        XCTAssertTrue(failedError.errorDescription!.contains("Test failure"))

        let timeoutError = GenerationError.timeout
        XCTAssertTrue(timeoutError.errorDescription!.contains("timed out"))

        let providerError = GenerationError.providerFailed("Provider issue")
        XCTAssertTrue(providerError.errorDescription!.contains("Provider issue"))
    }
}
