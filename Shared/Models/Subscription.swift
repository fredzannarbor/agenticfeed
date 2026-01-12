import Foundation

/// Subscription tier determining feature limits
enum SubscriptionTier: String, Codable, CaseIterable {
    case free
    case premium

    /// Maximum number of personas a user can follow
    var maxFollows: Int {
        switch self {
        case .free: return 5
        case .premium: return Int.max
        }
    }

    /// Maximum number of personas a user can create
    var maxCreatedPersonas: Int {
        switch self {
        case .free: return 1
        case .premium: return 5
        }
    }

    /// Display name for UI
    var displayName: String {
        switch self {
        case .free: return "Free"
        case .premium: return "Premium"
        }
    }

    /// Description for paywall
    var description: String {
        switch self {
        case .free:
            return "Basic access with limited follows"
        case .premium:
            return "Unlimited follows and more persona creation"
        }
    }
}

/// Product identifiers for StoreKit
enum SubscriptionProduct: String, CaseIterable {
    case monthly = "com.nimblebooks.agenticfeed.premium.monthly"
    case yearly = "com.nimblebooks.agenticfeed.premium.yearly"

    var displayName: String {
        switch self {
        case .monthly: return "Monthly"
        case .yearly: return "Yearly"
        }
    }

    var tier: SubscriptionTier {
        .premium
    }
}

/// Represents the user's current subscription status
struct SubscriptionStatus: Codable, Equatable {
    var tier: SubscriptionTier
    var productId: String?
    var expiresAt: Date?
    var isActive: Bool {
        guard tier == .premium else { return true } // Free is always active
        guard let expires = expiresAt else { return false }
        return expires > Date()
    }

    static let free = SubscriptionStatus(tier: .free, productId: nil, expiresAt: nil)

    enum CodingKeys: String, CodingKey {
        case tier
        case productId = "product_id"
        case expiresAt = "expires_at"
    }
}
