import XCTest
@testable import ASFClient_macOS

final class PostTests: XCTestCase {

    // MARK: - Initialization Tests

    func testPostInitialization() {
        let post = Post(
            postId: "test-123",
            personaId: "persona-1",
            personaName: "Test Persona",
            postType: "insight",
            content: "Test content",
            timestamp: Date(),
            engagementHooks: ["hook1"],
            breakthroughTriggers: ["trigger1"],
            predictionViolations: [],
            patternBridges: [],
            moodElevators: ["mood1"],
            bookReferences: [],
            hashtags: ["test", "swift"],
            learningScore: 0.8,
            engagementScore: 0.7,
            breakthroughPotential: 0.9,
            moodElevationScore: 0.6
        )

        XCTAssertEqual(post.postId, "test-123")
        XCTAssertEqual(post.personaId, "persona-1")
        XCTAssertEqual(post.personaName, "Test Persona")
        XCTAssertEqual(post.content, "Test content")
        XCTAssertEqual(post.hashtags.count, 2)
    }

    // MARK: - LEBM Score Tests

    func testLEBMScoresValid() {
        let post = makeTestPost(
            learning: 0.85,
            engagement: 0.72,
            breakthrough: 0.95,
            mood: 0.60
        )

        XCTAssertEqual(post.learningScore, 0.85, accuracy: 0.001)
        XCTAssertEqual(post.engagementScore, 0.72, accuracy: 0.001)
        XCTAssertEqual(post.breakthroughPotential, 0.95, accuracy: 0.001)
        XCTAssertEqual(post.moodElevationScore, 0.60, accuracy: 0.001)
    }

    func testBenefitStatement() {
        // Learning dominant
        let learningPost = makeTestPost(learning: 0.9, engagement: 0.5, breakthrough: 0.5, mood: 0.5)
        XCTAssertEqual(learningPost.benefitStatement, "Deep dive")

        // Engagement dominant
        let engagementPost = makeTestPost(learning: 0.5, engagement: 0.9, breakthrough: 0.5, mood: 0.5)
        XCTAssertEqual(engagementPost.benefitStatement, "High-engagement")

        // Breakthrough dominant
        let breakthroughPost = makeTestPost(learning: 0.5, engagement: 0.5, breakthrough: 0.9, mood: 0.5)
        XCTAssertEqual(breakthroughPost.benefitStatement, "Aha moment")

        // Mood dominant
        let moodPost = makeTestPost(learning: 0.5, engagement: 0.5, breakthrough: 0.5, mood: 0.9)
        XCTAssertEqual(moodPost.benefitStatement, "Mood lift")
    }

    func testDominantDimension() {
        let learningPost = makeTestPost(learning: 0.9, engagement: 0.5, breakthrough: 0.5, mood: 0.5)
        XCTAssertEqual(learningPost.dominantDimension, .learning)

        let moodPost = makeTestPost(learning: 0.5, engagement: 0.5, breakthrough: 0.5, mood: 0.9)
        XCTAssertEqual(moodPost.dominantDimension, .mood)
    }

    func testProfileBars() {
        // All high scores should produce all full bars
        let highPost = makeTestPost(learning: 0.95, engagement: 0.95, breakthrough: 0.95, mood: 0.95)
        XCTAssertEqual(highPost.profileBars, "████")

        // All low scores should produce all low bars
        let lowPost = makeTestPost(learning: 0.1, engagement: 0.1, breakthrough: 0.1, mood: 0.1)
        XCTAssertEqual(lowPost.profileBars, "▁▁▁▁")
    }

    // MARK: - JSON Encoding/Decoding Tests

    func testPostJSONRoundTrip() throws {
        let original = makeTestPost()

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let data = try encoder.encode(original)
        let decoded = try decoder.decode(Post.self, from: data)

        XCTAssertEqual(decoded.postId, original.postId)
        XCTAssertEqual(decoded.content, original.content)
        XCTAssertEqual(decoded.learningScore, original.learningScore, accuracy: 0.001)
    }

    func testPostJSONWithSnakeCaseKeys() throws {
        let json = """
        {
            "post_id": "json-test",
            "persona_id": "p1",
            "persona_name": "JSON Persona",
            "post_type": "insight",
            "content": "JSON content",
            "timestamp": "2024-01-01T12:00:00Z",
            "engagement_hooks": [],
            "breakthrough_triggers": [],
            "prediction_violations": [],
            "pattern_bridges": [],
            "mood_elevators": [],
            "book_references": [],
            "hashtags": ["json"],
            "learning_score": 0.75,
            "engagement_score": 0.65,
            "breakthrough_potential": 0.85,
            "mood_elevation_score": 0.55
        }
        """

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let post = try decoder.decode(Post.self, from: json.data(using: .utf8)!)

        XCTAssertEqual(post.postId, "json-test")
        XCTAssertEqual(post.learningScore, 0.75, accuracy: 0.001)
    }

    // MARK: - Helpers

    private func makeTestPost(
        learning: Double = 0.7,
        engagement: Double = 0.7,
        breakthrough: Double = 0.7,
        mood: Double = 0.7
    ) -> Post {
        Post(
            postId: UUID().uuidString,
            personaId: "persona-1",
            personaName: "Test",
            postType: "insight",
            content: "Test content",
            timestamp: Date(),
            engagementHooks: [],
            breakthroughTriggers: [],
            predictionViolations: [],
            patternBridges: [],
            moodElevators: [],
            bookReferences: [],
            hashtags: [],
            learningScore: learning,
            engagementScore: engagement,
            breakthroughPotential: breakthrough,
            moodElevationScore: mood
        )
    }
}
