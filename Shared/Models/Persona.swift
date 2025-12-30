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

    var id: String { personaId }

    enum CodingKeys: String, CodingKey {
        case personaId = "persona_id"
        case personaType = "persona_type"
        case name, glyph, handle, bio, specialty, imprint
        case personalityTraits = "personality_traits"
        case interests
        case writingStyle = "writing_style"
        case neurochemicalBenefit = "neurochemical_benefit"
        case active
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
