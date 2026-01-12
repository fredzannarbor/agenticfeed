import Foundation

/// An AI persona that generates social feed posts
struct Persona: Identifiable, Codable, Hashable {
    let personaId: String
    let personaType: String?
    let name: String
    let glyph: String
    let handle: String?
    let bio: String?
    let specialty: String
    let imprint: String?
    let personalityTraits: [String]?
    let interests: [String]?
    let writingStyle: String?
    let neurochemicalBenefit: String?
    let active: Bool?

    // Goal-guided agency
    let primaryGoal: String?
    let secondaryGoal: String?
    let goalProgress: Double?

    // Social/discovery
    let worksWellWith: [String]?
    let followersCount: Int?
    let createdBy: String?          // "system" or user ID
    let isPublic: Bool?
    let createdAt: Date?

    var id: String { personaId }

    /// Whether this persona was created by a user (vs system)
    var isUserCreated: Bool {
        createdBy != nil && createdBy != "system"
    }

    enum CodingKeys: String, CodingKey {
        case personaId = "persona_id"
        case personaType = "persona_type"
        case name, glyph, handle, bio, specialty, imprint
        case personalityTraits = "personality_traits"
        case interests
        case writingStyle = "writing_style"
        case neurochemicalBenefit = "neurochemical_benefit"
        case active
        // Goal-guided agency
        case primaryGoal = "primary_goal"
        case secondaryGoal = "secondary_goal"
        case goalProgress = "goal_progress"
        // Social/discovery
        case worksWellWith = "works_well_with"
        case followersCount = "followers_count"
        case createdBy = "created_by"
        case isPublic = "is_public"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        // persona_id might be missing, use "id" as fallback or generate from name
        if let pid = try container.decodeIfPresent(String.self, forKey: .personaId) {
            personaId = pid
        } else {
            // Fallback: try to get from a different key or use name
            personaId = UUID().uuidString
        }

        personaType = try container.decodeIfPresent(String.self, forKey: .personaType)
        name = try container.decode(String.self, forKey: .name)
        glyph = try container.decodeIfPresent(String.self, forKey: .glyph) ?? "📝"
        handle = try container.decodeIfPresent(String.self, forKey: .handle)
        bio = try container.decodeIfPresent(String.self, forKey: .bio)
        specialty = try container.decodeIfPresent(String.self, forKey: .specialty) ?? ""
        imprint = try container.decodeIfPresent(String.self, forKey: .imprint)
        personalityTraits = try container.decodeIfPresent([String].self, forKey: .personalityTraits)
        interests = try container.decodeIfPresent([String].self, forKey: .interests)
        writingStyle = try container.decodeIfPresent(String.self, forKey: .writingStyle)
        neurochemicalBenefit = try container.decodeIfPresent(String.self, forKey: .neurochemicalBenefit)
        active = try container.decodeIfPresent(Bool.self, forKey: .active)

        // Goal-guided agency
        primaryGoal = try container.decodeIfPresent(String.self, forKey: .primaryGoal)
        secondaryGoal = try container.decodeIfPresent(String.self, forKey: .secondaryGoal)
        goalProgress = try container.decodeIfPresent(Double.self, forKey: .goalProgress)

        // Social/discovery
        worksWellWith = try container.decodeIfPresent([String].self, forKey: .worksWellWith)
        followersCount = try container.decodeIfPresent(Int.self, forKey: .followersCount)
        createdBy = try container.decodeIfPresent(String.self, forKey: .createdBy)
        isPublic = try container.decodeIfPresent(Bool.self, forKey: .isPublic)

        // Handle ISO date string for createdAt
        if let dateString = try container.decodeIfPresent(String.self, forKey: .createdAt) {
            createdAt = ISO8601DateFormatter().date(from: dateString)
        } else {
            createdAt = nil
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(personaId, forKey: .personaId)
        try container.encodeIfPresent(personaType, forKey: .personaType)
        try container.encode(name, forKey: .name)
        try container.encode(glyph, forKey: .glyph)
        try container.encodeIfPresent(handle, forKey: .handle)
        try container.encodeIfPresent(bio, forKey: .bio)
        try container.encode(specialty, forKey: .specialty)
        try container.encodeIfPresent(imprint, forKey: .imprint)
        try container.encodeIfPresent(personalityTraits, forKey: .personalityTraits)
        try container.encodeIfPresent(interests, forKey: .interests)
        try container.encodeIfPresent(writingStyle, forKey: .writingStyle)
        try container.encodeIfPresent(neurochemicalBenefit, forKey: .neurochemicalBenefit)
        try container.encodeIfPresent(active, forKey: .active)

        // Goal-guided agency
        try container.encodeIfPresent(primaryGoal, forKey: .primaryGoal)
        try container.encodeIfPresent(secondaryGoal, forKey: .secondaryGoal)
        try container.encodeIfPresent(goalProgress, forKey: .goalProgress)

        // Social/discovery
        try container.encodeIfPresent(worksWellWith, forKey: .worksWellWith)
        try container.encodeIfPresent(followersCount, forKey: .followersCount)
        try container.encodeIfPresent(createdBy, forKey: .createdBy)
        try container.encodeIfPresent(isPublic, forKey: .isPublic)

        if let date = createdAt {
            try container.encode(ISO8601DateFormatter().string(from: date), forKey: .createdAt)
        }
    }

    // Convenience initializer for previews
    init(id: String, name: String, glyph: String, specialty: String) {
        self.personaId = id
        self.personaType = nil
        self.name = name
        self.glyph = glyph
        self.handle = nil
        self.bio = nil
        self.specialty = specialty
        self.imprint = nil
        self.personalityTraits = nil
        self.interests = nil
        self.writingStyle = nil
        self.neurochemicalBenefit = nil
        self.active = true
        self.primaryGoal = nil
        self.secondaryGoal = nil
        self.goalProgress = nil
        self.worksWellWith = nil
        self.followersCount = nil
        self.createdBy = "system"
        self.isPublic = true
        self.createdAt = nil
    }

    /// Full initializer for user-created personas
    init(
        id: String = UUID().uuidString,
        name: String,
        glyph: String,
        handle: String? = nil,
        bio: String? = nil,
        specialty: String,
        imprint: String? = nil,
        personalityTraits: [String]? = nil,
        interests: [String]? = nil,
        writingStyle: String? = nil,
        neurochemicalBenefit: String? = nil,
        primaryGoal: String? = nil,
        secondaryGoal: String? = nil,
        createdBy: String
    ) {
        self.personaId = id
        self.personaType = nil
        self.name = name
        self.glyph = glyph
        self.handle = handle
        self.bio = bio
        self.specialty = specialty
        self.imprint = imprint
        self.personalityTraits = personalityTraits
        self.interests = interests
        self.writingStyle = writingStyle
        self.neurochemicalBenefit = neurochemicalBenefit
        self.active = true
        self.primaryGoal = primaryGoal
        self.secondaryGoal = secondaryGoal
        self.goalProgress = 0.0
        self.worksWellWith = nil
        self.followersCount = 0
        self.createdBy = createdBy
        self.isPublic = true
        self.createdAt = Date()
    }
}

/// Container for personas JSON file
struct PersonasContainer: Codable {
    let personas: [String: Persona]

    private struct Meta: Codable {
        let version: String?
        let description: String?
        let personaCount: Int?

        enum CodingKeys: String, CodingKey {
            case version, description
            case personaCount = "persona_count"
        }
    }

    init(personas: [String: Persona] = [:]) {
        self.personas = personas
    }

    enum CodingKeys: String, CodingKey {
        case personas
        case meta = "_meta"
    }

    init(from decoder: Decoder) throws {
        // Try the nested format first: {"_meta": {...}, "personas": {...}}
        do {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            // Ignore _meta, just get personas
            personas = try container.decode([String: Persona].self, forKey: .personas)
        } catch {
            // Fallback: decode as direct dictionary
            let container = try decoder.singleValueContainer()
            personas = try container.decode([String: Persona].self)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(personas, forKey: .personas)
    }
}
