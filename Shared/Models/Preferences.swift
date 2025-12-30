import Foundation

/// User preferences for feed display and neurochemical optimization
struct Preferences: Codable {
    var engagementWeight: Double
    var learningWeight: Double
    var breakthroughWeight: Double
    var moodWeight: Double
    var lastReadAt: Date?
    var defaultSort: SortMode

    // Model preferences
    var modelPreferences: ModelPreferences

    static let `default` = Preferences(
        engagementWeight: 0.30,
        learningWeight: 0.25,
        breakthroughWeight: 0.25,
        moodWeight: 0.20,
        lastReadAt: nil,
        defaultSort: .newest,
        modelPreferences: .default
    )

    /// Calculate algo score for a post using these preferences
    func algoScore(for post: Post) -> Double {
        post.learningScore * learningWeight +
        post.engagementScore * engagementWeight +
        post.breakthroughPotential * breakthroughWeight +
        post.moodElevationScore * moodWeight
    }

    enum CodingKeys: String, CodingKey {
        case engagementWeight = "engagement_weight"
        case learningWeight = "learning_weight"
        case breakthroughWeight = "breakthrough_weight"
        case moodWeight = "mood_weight"
        case lastReadAt = "last_read_at"
        case defaultSort = "default_sort"
        case modelPreferences = "model_preferences"
    }

    init(engagementWeight: Double = 0.30,
         learningWeight: Double = 0.25,
         breakthroughWeight: Double = 0.25,
         moodWeight: Double = 0.20,
         lastReadAt: Date? = nil,
         defaultSort: SortMode = .newest,
         modelPreferences: ModelPreferences = .default) {
        self.engagementWeight = engagementWeight
        self.learningWeight = learningWeight
        self.breakthroughWeight = breakthroughWeight
        self.moodWeight = moodWeight
        self.lastReadAt = lastReadAt
        self.defaultSort = defaultSort
        self.modelPreferences = modelPreferences
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        engagementWeight = try container.decodeIfPresent(Double.self, forKey: .engagementWeight) ?? 0.30
        learningWeight = try container.decodeIfPresent(Double.self, forKey: .learningWeight) ?? 0.25
        breakthroughWeight = try container.decodeIfPresent(Double.self, forKey: .breakthroughWeight) ?? 0.25
        moodWeight = try container.decodeIfPresent(Double.self, forKey: .moodWeight) ?? 0.20

        // Handle ISO date string
        if let dateString = try container.decodeIfPresent(String.self, forKey: .lastReadAt) {
            lastReadAt = ISO8601DateFormatter().date(from: dateString)
        } else {
            lastReadAt = nil
        }

        // Handle sort mode string with legacy support
        if let sortString = try container.decodeIfPresent(String.self, forKey: .defaultSort) {
            defaultSort = SortMode(rawValue: sortString) ?? SortMode(fromLegacy: sortString)
        } else {
            defaultSort = .newest
        }

        // Handle model preferences with default fallback
        modelPreferences = try container.decodeIfPresent(ModelPreferences.self, forKey: .modelPreferences) ?? .default
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(engagementWeight, forKey: .engagementWeight)
        try container.encode(learningWeight, forKey: .learningWeight)
        try container.encode(breakthroughWeight, forKey: .breakthroughWeight)
        try container.encode(moodWeight, forKey: .moodWeight)

        if let date = lastReadAt {
            try container.encode(ISO8601DateFormatter().string(from: date), forKey: .lastReadAt)
        } else {
            try container.encodeNil(forKey: .lastReadAt)
        }

        try container.encode(defaultSort.rawValue, forKey: .defaultSort)
        try container.encode(modelPreferences, forKey: .modelPreferences)
    }
}
