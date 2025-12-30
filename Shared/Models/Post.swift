import Foundation

/// A social feed post from an AI persona
struct Post: Identifiable, Codable, Hashable {
    let postId: String
    let personaId: String
    let personaName: String
    let postType: String
    let content: String
    let timestamp: Date
    let engagementHooks: [String]
    let breakthroughTriggers: [String]
    let predictionViolations: [String]
    let patternBridges: [String]
    let moodElevators: [String]
    let bookReferences: [BookReference]
    let hashtags: [String]
    let learningScore: Double
    let engagementScore: Double
    let breakthroughPotential: Double
    let moodElevationScore: Double

    var id: String { postId }

    /// Combined neurochemical optimization score using default weights
    var algoScore: Double {
        learningScore * 0.25 +
        engagementScore * 0.30 +
        breakthroughPotential * 0.25 +
        moodElevationScore * 0.20
    }

    /// 4-character bar glyph representing LEBM scores
    var profileBars: String {
        [learningScore, engagementScore, breakthroughPotential, moodElevationScore]
            .map { scoreToBar($0) }
            .joined()
    }

    /// The highest-scoring dimension(s)
    var dominantDimension: NeuroDimension {
        let scores: [(NeuroDimension, Double)] = [
            (.learning, learningScore),
            (.engagement, engagementScore),
            (.breakthrough, breakthroughPotential),
            (.mood, moodElevationScore)
        ]
        return scores.max(by: { $0.1 < $1.1 })?.0 ?? .learning
    }

    /// Human-readable benefit statement
    var benefitStatement: String {
        switch dominantDimension {
        case .learning: return "Deep dive"
        case .engagement: return "High-engagement"
        case .breakthrough: return "Aha moment"
        case .mood: return "Mood lift"
        }
    }

    private func scoreToBar(_ score: Double) -> String {
        switch score {
        case 0.93...: return "█"
        case 0.86..<0.93: return "▇"
        case 0.79..<0.86: return "▆"
        case 0.72..<0.79: return "▅"
        case 0.65..<0.72: return "▄"
        case 0.58..<0.65: return "▃"
        case 0.51..<0.58: return "▂"
        default: return "▁"
        }
    }

    enum CodingKeys: String, CodingKey {
        case postId = "post_id"
        case personaId = "persona_id"
        case personaName = "persona_name"
        case postType = "post_type"
        case content, timestamp
        case engagementHooks = "engagement_hooks"
        case breakthroughTriggers = "breakthrough_triggers"
        case predictionViolations = "prediction_violations"
        case patternBridges = "pattern_bridges"
        case moodElevators = "mood_elevators"
        case bookReferences = "book_references"
        case hashtags
        case learningScore = "learning_score"
        case engagementScore = "engagement_score"
        case breakthroughPotential = "breakthrough_potential"
        case moodElevationScore = "mood_elevation_score"
    }
}

struct BookReference: Codable, Hashable {
    let title: String
    let author: String
}

enum NeuroDimension: String, CaseIterable {
    case learning = "Learning"
    case engagement = "Engagement"
    case breakthrough = "Breakthrough"
    case mood = "Mood"

    var abbreviation: String {
        String(rawValue.prefix(1))
    }

    var color: String {
        switch self {
        case .learning: return "blue"
        case .engagement: return "orange"
        case .breakthrough: return "green"
        case .mood: return "purple"
        }
    }
}

enum SortMode: String, CaseIterable, Identifiable {
    case newest = "newest"
    case oldest = "oldest"
    case myBalanced = "balanced"
    case learning = "learning"
    case engagement = "engagement"
    case breakthrough = "breakthrough"
    case mood = "mood"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .newest: return "Newest"
        case .oldest: return "Oldest"
        case .myBalanced: return "MyBalanced"
        case .learning: return "↑ Learning"
        case .engagement: return "↑ Engagement"
        case .breakthrough: return "↑ Breakthrough"
        case .mood: return "↑ Mood Shift"
        }
    }

    var icon: String {
        switch self {
        case .newest: return "arrow.down.circle"
        case .oldest: return "arrow.up.circle"
        case .myBalanced: return "slider.horizontal.3"
        case .learning: return "book.fill"
        case .engagement: return "heart.fill"
        case .breakthrough: return "lightbulb.fill"
        case .mood: return "sun.max.fill"
        }
    }

    /// For backward compatibility with stored preferences
    init(fromLegacy: String) {
        switch fromLegacy {
        case "reverse-chron": self = .newest
        case "chron": self = .oldest
        case "algo": self = .myBalanced
        default: self = SortMode(rawValue: fromLegacy) ?? .newest
        }
    }
}
