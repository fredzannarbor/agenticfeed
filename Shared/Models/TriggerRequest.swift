import Foundation

/// A request from iOS to Mac to generate new posts
struct TriggerRequest: Codable {
    let requestId: String
    let requestedAt: Date
    let postCount: Int
    let personaFilter: String?  // Optimization target filter (deprecated, use personaIds)
    let personaIds: [String]?   // Specific persona IDs to generate from
    let status: TriggerStatus

    init(postCount: Int = 10, personaFilter: String? = nil, personaIds: [String]? = nil) {
        self.requestId = UUID().uuidString
        self.requestedAt = Date()
        self.postCount = postCount
        self.personaFilter = personaFilter
        self.personaIds = personaIds
        self.status = .pending
    }

    enum CodingKeys: String, CodingKey {
        case requestId = "request_id"
        case requestedAt = "requested_at"
        case postCount = "post_count"
        case personaFilter = "persona_filter"
        case personaIds = "persona_ids"
        case status
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        requestId = try container.decode(String.self, forKey: .requestId)
        postCount = try container.decodeIfPresent(Int.self, forKey: .postCount) ?? 10
        personaFilter = try container.decodeIfPresent(String.self, forKey: .personaFilter)
        personaIds = try container.decodeIfPresent([String].self, forKey: .personaIds)

        if let dateString = try container.decodeIfPresent(String.self, forKey: .requestedAt) {
            requestedAt = ISO8601DateFormatter().date(from: dateString) ?? Date()
        } else {
            requestedAt = Date()
        }

        if let statusString = try container.decodeIfPresent(String.self, forKey: .status) {
            status = TriggerStatus(rawValue: statusString) ?? .pending
        } else {
            status = .pending
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(requestId, forKey: .requestId)
        try container.encode(ISO8601DateFormatter().string(from: requestedAt), forKey: .requestedAt)
        try container.encode(postCount, forKey: .postCount)
        try container.encodeIfPresent(personaFilter, forKey: .personaFilter)
        try container.encodeIfPresent(personaIds, forKey: .personaIds)
        try container.encode(status.rawValue, forKey: .status)
    }
}

enum TriggerStatus: String, Codable {
    case pending = "pending"
    case processing = "processing"
    case completed = "completed"
    case failed = "failed"
}

/// Response written by Mac after processing trigger
struct TriggerResponse: Codable {
    let requestId: String
    let completedAt: Date
    let postsGenerated: Int
    let success: Bool
    let errorMessage: String?

    enum CodingKeys: String, CodingKey {
        case requestId = "request_id"
        case completedAt = "completed_at"
        case postsGenerated = "posts_generated"
        case success
        case errorMessage = "error_message"
    }
}
