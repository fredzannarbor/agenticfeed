import Foundation
import Combine

/// Result of a follow/unfollow operation
enum FollowResult {
    case success
    case limitReached
    case alreadyFollowing
    case notFollowing
    case error(Error)
}

/// Service for managing persona follows with tier-based limits
@MainActor
final class FollowingService: ObservableObject {

    // MARK: - Singleton

    static let shared = FollowingService()

    // MARK: - Dependencies

    private let subscriptionService = SubscriptionService.shared
    private let personaPoolService = PersonaPoolService.shared
    private let container = iCloudContainer.shared

    // MARK: - Published State

    @Published private(set) var followedIds: Set<String> = []
    @Published private(set) var createdIds: Set<String> = []
    @Published private(set) var isLoading = false

    /// Followed personas resolved from the pool
    var followedPersonas: [Persona] {
        personaPoolService.personas(byIds: Array(followedIds))
    }

    /// User-created personas
    @Published private(set) var createdPersonas: [Persona] = []

    // MARK: - Limits

    var currentTier: SubscriptionTier {
        subscriptionService.status.tier
    }

    var maxFollows: Int {
        currentTier.maxFollows
    }

    var remainingFollows: Int {
        max(0, maxFollows - followedIds.count)
    }

    var canFollowMore: Bool {
        followedIds.count < maxFollows
    }

    var maxCreatedPersonas: Int {
        currentTier.maxCreatedPersonas
    }

    var remainingCreationSlots: Int {
        max(0, maxCreatedPersonas - createdIds.count)
    }

    var canCreateMore: Bool {
        createdIds.count < maxCreatedPersonas
    }

    // MARK: - Initialization

    private init() {}

    // MARK: - Loading

    func load(from preferences: Preferences) {
        followedIds = Set(preferences.followedPersonaIds)
        createdIds = Set(preferences.createdPersonaIds)
        Task {
            await loadCreatedPersonas()
        }
    }

    private func loadCreatedPersonas() async {
        guard FileManager.default.fileExists(atPath: container.userPersonasURL.path) else {
            createdPersonas = []
            return
        }

        do {
            let data = try Data(contentsOf: container.userPersonasURL)
            let decoder = JSONDecoder()
            let personas = try decoder.decode([Persona].self, from: data)
            createdPersonas = personas.filter { createdIds.contains($0.personaId) }
        } catch {
            print("[FollowingService] Failed to load created personas: \(error)")
            createdPersonas = []
        }
    }

    // MARK: - Follow Operations

    func isFollowing(_ personaId: String) -> Bool {
        followedIds.contains(personaId)
    }

    func follow(_ personaId: String) -> FollowResult {
        guard !followedIds.contains(personaId) else {
            return .alreadyFollowing
        }

        guard canFollowMore else {
            return .limitReached
        }

        followedIds.insert(personaId)
        return .success
    }

    func unfollow(_ personaId: String) -> FollowResult {
        guard followedIds.contains(personaId) else {
            return .notFollowing
        }

        followedIds.remove(personaId)
        return .success
    }

    func toggleFollow(_ personaId: String) -> FollowResult {
        if isFollowing(personaId) {
            return unfollow(personaId)
        } else {
            return follow(personaId)
        }
    }

    // MARK: - Persona Creation

    func createPersona(_ persona: Persona) async -> FollowResult {
        guard canCreateMore else {
            return .limitReached
        }

        isLoading = true

        do {
            // Load existing user personas
            var userPersonas: [Persona] = []
            if FileManager.default.fileExists(atPath: container.userPersonasURL.path) {
                let data = try Data(contentsOf: container.userPersonasURL)
                let decoder = JSONDecoder()
                userPersonas = (try? decoder.decode([Persona].self, from: data)) ?? []
            }

            // Add new persona
            userPersonas.append(persona)

            // Save
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(userPersonas)
            try data.write(to: container.userPersonasURL, options: .atomic)

            // Update state
            createdIds.insert(persona.personaId)
            createdPersonas.append(persona)

            // Auto-follow created persona
            _ = follow(persona.personaId)

            isLoading = false
            return .success
        } catch {
            isLoading = false
            print("[FollowingService] Failed to create persona: \(error)")
            return .error(error)
        }
    }

    func deleteCreatedPersona(_ personaId: String) async -> FollowResult {
        guard createdIds.contains(personaId) else {
            return .notFollowing
        }

        isLoading = true

        do {
            // Remove from created personas file
            var userPersonas: [Persona] = []
            if FileManager.default.fileExists(atPath: container.userPersonasURL.path) {
                let data = try Data(contentsOf: container.userPersonasURL)
                let decoder = JSONDecoder()
                userPersonas = (try? decoder.decode([Persona].self, from: data)) ?? []
            }

            userPersonas.removeAll { $0.personaId == personaId }

            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(userPersonas)
            try data.write(to: container.userPersonasURL, options: .atomic)

            // Update state
            createdIds.remove(personaId)
            createdPersonas.removeAll { $0.personaId == personaId }
            followedIds.remove(personaId)

            isLoading = false
            return .success
        } catch {
            isLoading = false
            print("[FollowingService] Failed to delete persona: \(error)")
            return .error(error)
        }
    }

    // MARK: - Sync to Preferences

    func syncToPreferences(_ preferences: inout Preferences) {
        preferences.followedPersonaIds = Array(followedIds)
        preferences.createdPersonaIds = Array(createdIds)
    }
}

// MARK: - Preview Support

extension FollowingService {
    static var preview: FollowingService {
        let service = FollowingService()
        service.followedIds = ["1", "2", "3"]
        service.createdIds = []
        return service
    }
}
