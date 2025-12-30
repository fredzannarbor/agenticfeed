import XCTest
@testable import ASFClient_macOS

final class PreferencesTests: XCTestCase {

    // MARK: - Default Values

    func testDefaultPreferences() {
        let prefs = Preferences.default

        XCTAssertEqual(prefs.learningWeight, 0.25, accuracy: 0.01)
        XCTAssertEqual(prefs.engagementWeight, 0.30, accuracy: 0.01)
        XCTAssertEqual(prefs.breakthroughWeight, 0.25, accuracy: 0.01)
        XCTAssertEqual(prefs.moodWeight, 0.20, accuracy: 0.01)
        XCTAssertNil(prefs.lastReadAt)
        XCTAssertEqual(prefs.defaultSort, .newest)
    }

    func testDefaultWeightsSumToOne() {
        let prefs = Preferences.default
        let total = prefs.learningWeight + prefs.engagementWeight +
                    prefs.breakthroughWeight + prefs.moodWeight

        XCTAssertEqual(total, 1.0, accuracy: 0.001)
    }

    // MARK: - Algo Score Calculation

    func testAlgoScoreCalculation() {
        let prefs = Preferences(
            engagementWeight: 0.25,
            learningWeight: 0.25,
            breakthroughWeight: 0.25,
            moodWeight: 0.25
        )

        let post = Post(
            postId: "test",
            personaId: "p1",
            personaName: "Test",
            postType: "insight",
            content: "Content",
            timestamp: Date(),
            engagementHooks: [],
            breakthroughTriggers: [],
            predictionViolations: [],
            patternBridges: [],
            moodElevators: [],
            bookReferences: [],
            hashtags: [],
            learningScore: 0.8,
            engagementScore: 0.6,
            breakthroughPotential: 0.9,
            moodElevationScore: 0.7
        )

        let expectedScore = (0.8 * 0.25) + (0.6 * 0.25) + (0.9 * 0.25) + (0.7 * 0.25)
        let actualScore = prefs.algoScore(for: post)

        XCTAssertEqual(actualScore, expectedScore, accuracy: 0.001)
    }

    func testAlgoScoreWithCustomWeights() {
        var prefs = Preferences.default
        prefs.learningWeight = 0.5
        prefs.engagementWeight = 0.2
        prefs.breakthroughWeight = 0.2
        prefs.moodWeight = 0.1

        let post = Post(
            postId: "test",
            personaId: "p1",
            personaName: "Test",
            postType: "insight",
            content: "Content",
            timestamp: Date(),
            engagementHooks: [],
            breakthroughTriggers: [],
            predictionViolations: [],
            patternBridges: [],
            moodElevators: [],
            bookReferences: [],
            hashtags: [],
            learningScore: 1.0,  // High learning
            engagementScore: 0.5,
            breakthroughPotential: 0.5,
            moodElevationScore: 0.5
        )

        let score = prefs.algoScore(for: post)

        // Learning-heavy post should score higher with learning-heavy weights
        XCTAssertGreaterThan(score, 0.6)
    }

    // MARK: - JSON Encoding/Decoding

    func testPreferencesJSONRoundTrip() throws {
        var original = Preferences.default
        original.learningWeight = 0.35
        original.lastReadAt = Date()
        original.defaultSort = .learning

        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted

        let decoder = JSONDecoder()

        let data = try encoder.encode(original)
        let decoded = try decoder.decode(Preferences.self, from: data)

        XCTAssertEqual(decoded.learningWeight, 0.35, accuracy: 0.01)
        XCTAssertNotNil(decoded.lastReadAt)
        XCTAssertEqual(decoded.defaultSort, .learning)
    }

    func testPreferencesDecodesWithMissingFields() throws {
        // Minimal JSON - should use defaults for missing fields
        let json = """
        {
            "learning_weight": 0.4
        }
        """

        let decoder = JSONDecoder()
        let prefs = try decoder.decode(Preferences.self, from: json.data(using: .utf8)!)

        XCTAssertEqual(prefs.learningWeight, 0.4, accuracy: 0.01)
        XCTAssertEqual(prefs.engagementWeight, 0.30, accuracy: 0.01)  // Default
        XCTAssertEqual(prefs.defaultSort, .newest)  // Default
    }
}
