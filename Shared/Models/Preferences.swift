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

    // Onboarding
    var hasCompletedOnboarding: Bool
    var onboardingVersion: Int

    // Following
    var followedPersonaIds: [String]
    var createdPersonaIds: [String]

    // Subscription
    var subscriptionStatus: SubscriptionStatus

    // Progressive tooltips
    var showProgressiveTooltips: Bool
    var seenTooltips: [String]

    /// Current onboarding version - increment when adding new onboarding content
    static let currentOnboardingVersion = 1

    static let `default` = Preferences(
        engagementWeight: 0.30,
        learningWeight: 0.25,
        breakthroughWeight: 0.25,
        moodWeight: 0.20,
        lastReadAt: nil,
        defaultSort: .newest,
        modelPreferences: .default,
        hasCompletedOnboarding: false,
        onboardingVersion: 0,
        followedPersonaIds: [],
        createdPersonaIds: [],
        subscriptionStatus: .free,
        showProgressiveTooltips: true,
        seenTooltips: []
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
        // Onboarding
        case hasCompletedOnboarding = "has_completed_onboarding"
        case onboardingVersion = "onboarding_version"
        // Following
        case followedPersonaIds = "followed_persona_ids"
        case createdPersonaIds = "created_persona_ids"
        // Subscription
        case subscriptionStatus = "subscription_status"
        // Progressive tooltips
        case showProgressiveTooltips = "show_progressive_tooltips"
        case seenTooltips = "seen_tooltips"
    }

    init(engagementWeight: Double = 0.30,
         learningWeight: Double = 0.25,
         breakthroughWeight: Double = 0.25,
         moodWeight: Double = 0.20,
         lastReadAt: Date? = nil,
         defaultSort: SortMode = .newest,
         modelPreferences: ModelPreferences = .default,
         hasCompletedOnboarding: Bool = false,
         onboardingVersion: Int = 0,
         followedPersonaIds: [String] = [],
         createdPersonaIds: [String] = [],
         subscriptionStatus: SubscriptionStatus = .free,
         showProgressiveTooltips: Bool = true,
         seenTooltips: [String] = []) {
        self.engagementWeight = engagementWeight
        self.learningWeight = learningWeight
        self.breakthroughWeight = breakthroughWeight
        self.moodWeight = moodWeight
        self.lastReadAt = lastReadAt
        self.defaultSort = defaultSort
        self.modelPreferences = modelPreferences
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.onboardingVersion = onboardingVersion
        self.followedPersonaIds = followedPersonaIds
        self.createdPersonaIds = createdPersonaIds
        self.subscriptionStatus = subscriptionStatus
        self.showProgressiveTooltips = showProgressiveTooltips
        self.seenTooltips = seenTooltips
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

        // Onboarding
        hasCompletedOnboarding = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
        onboardingVersion = try container.decodeIfPresent(Int.self, forKey: .onboardingVersion) ?? 0

        // Following
        followedPersonaIds = try container.decodeIfPresent([String].self, forKey: .followedPersonaIds) ?? []
        createdPersonaIds = try container.decodeIfPresent([String].self, forKey: .createdPersonaIds) ?? []

        // Subscription
        subscriptionStatus = try container.decodeIfPresent(SubscriptionStatus.self, forKey: .subscriptionStatus) ?? .free

        // Progressive tooltips
        showProgressiveTooltips = try container.decodeIfPresent(Bool.self, forKey: .showProgressiveTooltips) ?? true
        seenTooltips = try container.decodeIfPresent([String].self, forKey: .seenTooltips) ?? []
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

        // Onboarding
        try container.encode(hasCompletedOnboarding, forKey: .hasCompletedOnboarding)
        try container.encode(onboardingVersion, forKey: .onboardingVersion)

        // Following
        try container.encode(followedPersonaIds, forKey: .followedPersonaIds)
        try container.encode(createdPersonaIds, forKey: .createdPersonaIds)

        // Subscription
        try container.encode(subscriptionStatus, forKey: .subscriptionStatus)

        // Progressive tooltips
        try container.encode(showProgressiveTooltips, forKey: .showProgressiveTooltips)
        try container.encode(seenTooltips, forKey: .seenTooltips)
    }

    // MARK: - Helper Methods

    /// Check if user needs to see onboarding
    var needsOnboarding: Bool {
        !hasCompletedOnboarding || onboardingVersion < Self.currentOnboardingVersion
    }

    /// Current subscription tier
    var tier: SubscriptionTier {
        subscriptionStatus.isActive ? subscriptionStatus.tier : .free
    }

    /// Number of remaining follows available
    var remainingFollows: Int {
        max(0, tier.maxFollows - followedPersonaIds.count)
    }

    /// Whether user can follow more personas
    var canFollowMore: Bool {
        followedPersonaIds.count < tier.maxFollows
    }

    /// Number of remaining persona creation slots
    var remainingCreationSlots: Int {
        max(0, tier.maxCreatedPersonas - createdPersonaIds.count)
    }

    /// Whether user can create more personas
    var canCreateMore: Bool {
        createdPersonaIds.count < tier.maxCreatedPersonas
    }

    /// Mark a tooltip as seen
    mutating func markTooltipSeen(_ tooltipId: String) {
        if !seenTooltips.contains(tooltipId) {
            seenTooltips.append(tooltipId)
        }
    }

    /// Check if a tooltip should be shown
    func shouldShowTooltip(_ tooltipId: String) -> Bool {
        showProgressiveTooltips && !seenTooltips.contains(tooltipId)
    }
}
