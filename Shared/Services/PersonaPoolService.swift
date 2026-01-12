import Foundation
import Combine

/// Service for managing the full persona pool (~1000 personas)
/// Provides efficient search, filtering, and indexing
@MainActor
final class PersonaPoolService: ObservableObject {

    // MARK: - Singleton

    static let shared = PersonaPoolService()

    // MARK: - Published State

    @Published private(set) var allPersonas: [Persona] = []
    @Published private(set) var isLoading = false
    @Published private(set) var lastError: Error?

    // MARK: - Indexes for fast filtering

    private var bySpecialty: [String: [Persona]] = [:]
    private var byImprint: [String: [Persona]] = [:]
    private var byNeurochemical: [String: [Persona]] = [:]
    private var byId: [String: Persona] = [:]

    // MARK: - Unique values for filter UI

    @Published private(set) var specialties: [String] = []
    @Published private(set) var imprints: [String] = []
    @Published private(set) var neurochemicalBenefits: [String] = []

    private let container = iCloudContainer.shared

    // MARK: - Shared Registry Path (macOS)

    /// URL to the shared persona registry from B5K/xcu_my_apps
    /// This is the source of truth for all personas including publishers
    private var sharedRegistryURL: URL? {
        #if os(macOS)
        // On macOS, load from the shared registry exported for AgenticFeed
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude-social-feed/personas.json")
        #else
        // On iOS, we rely on iCloud sync from Mac
        return nil
        #endif
    }

    // MARK: - Initialization

    private init() {}

    // MARK: - Loading

    func loadPersonas() async {
        isLoading = true
        lastError = nil

        do {
            var personas: [Persona] = []

            #if os(macOS)
            // On macOS, prefer the shared registry (exported from B5K)
            if let sharedURL = sharedRegistryURL,
               let sharedPersonas = try await loadFromURL(sharedURL) {
                personas.append(contentsOf: sharedPersonas)
                print("[PersonaPoolService] Loaded \(sharedPersonas.count) personas from shared registry")
            }
            #endif

            // Then load from iCloud persona pool (may have additional personas)
            if let poolPersonas = try await loadFromURL(container.personaPoolURL) {
                personas = mergePersonas(existing: personas, new: poolPersonas)
            } else if let regularPersonas = try await loadFromURL(container.personasURL) {
                personas = mergePersonas(existing: personas, new: regularPersonas)
            }

            // Finally, load user-created personas
            if let userPersonas = try await loadFromURL(container.userPersonasURL) {
                personas.append(contentsOf: userPersonas.filter { user in
                    !personas.contains(where: { $0.personaId == user.personaId })
                })
            }

            allPersonas = personas.filter { $0.active ?? true }
            buildIndexes()
            isLoading = false
            print("[PersonaPoolService] Total personas loaded: \(allPersonas.count)")
        } catch {
            lastError = error
            isLoading = false
            print("[PersonaPoolService] Failed to load personas: \(error)")
        }
    }

    /// Merge personas, preferring newer entries over existing
    private func mergePersonas(existing: [Persona], new: [Persona]) -> [Persona] {
        var byId: [String: Persona] = [:]
        for p in existing { byId[p.personaId] = p }
        for p in new { byId[p.personaId] = p }  // New overwrites existing
        return Array(byId.values)
    }

    private func loadFromURL(_ url: URL) async throws -> [Persona]? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }

        container.startDownloadingIfNeeded(url)

        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()

        // Try PersonasContainer format first
        if let container = try? decoder.decode(PersonasContainer.self, from: data) {
            return Array(container.personas.values)
        }

        // Try direct array format
        if let personas = try? decoder.decode([Persona].self, from: data) {
            return personas
        }

        // Try dictionary format
        if let dict = try? decoder.decode([String: Persona].self, from: data) {
            return Array(dict.values)
        }

        return nil
    }

    // MARK: - Indexing

    private func buildIndexes() {
        byId.removeAll()
        bySpecialty.removeAll()
        byImprint.removeAll()
        byNeurochemical.removeAll()

        var specialtySet = Set<String>()
        var imprintSet = Set<String>()
        var neurochemicalSet = Set<String>()

        for persona in allPersonas {
            byId[persona.personaId] = persona

            // Index by specialty
            let specialty = persona.specialty
            if !specialty.isEmpty {
                specialtySet.insert(specialty)
                bySpecialty[specialty, default: []].append(persona)
            }

            // Index by imprint
            if let imprint = persona.imprint, !imprint.isEmpty {
                imprintSet.insert(imprint)
                byImprint[imprint, default: []].append(persona)
            }

            // Index by neurochemical benefit
            if let benefit = persona.neurochemicalBenefit, !benefit.isEmpty {
                neurochemicalSet.insert(benefit)
                byNeurochemical[benefit, default: []].append(persona)
            }
        }

        specialties = specialtySet.sorted()
        imprints = imprintSet.sorted()
        neurochemicalBenefits = neurochemicalSet.sorted()
    }

    // MARK: - Lookup

    func persona(byId id: String) -> Persona? {
        byId[id]
    }

    func personas(byIds ids: [String]) -> [Persona] {
        ids.compactMap { byId[$0] }
    }

    // MARK: - Filtering

    func filter(
        searchText: String = "",
        specialty: String? = nil,
        imprint: String? = nil,
        neurochemical: String? = nil
    ) -> [Persona] {
        var results = allPersonas

        // Filter by specialty
        if let specialty = specialty, !specialty.isEmpty {
            results = bySpecialty[specialty] ?? []
        }

        // Further filter by imprint
        if let imprint = imprint, !imprint.isEmpty {
            let imprintPersonas = Set(byImprint[imprint]?.map(\.personaId) ?? [])
            results = results.filter { imprintPersonas.contains($0.personaId) }
        }

        // Further filter by neurochemical
        if let neurochemical = neurochemical, !neurochemical.isEmpty {
            let neuroPersonas = Set(byNeurochemical[neurochemical]?.map(\.personaId) ?? [])
            results = results.filter { neuroPersonas.contains($0.personaId) }
        }

        // Text search
        if !searchText.isEmpty {
            let query = searchText.lowercased()
            results = results.filter { persona in
                persona.name.lowercased().contains(query) ||
                persona.specialty.lowercased().contains(query) ||
                (persona.bio?.lowercased().contains(query) ?? false) ||
                (persona.handle?.lowercased().contains(query) ?? false) ||
                (persona.interests?.contains { $0.lowercased().contains(query) } ?? false)
            }
        }

        return results
    }

    // MARK: - Starter Personas

    /// Returns 5 recommended personas for onboarding
    func starterPersonas() -> [Persona] {
        // Try to pick diverse personas covering different neurochemical benefits
        var starters: [Persona] = []
        let targetBenefits = ["Learning", "Engagement", "Breakthrough", "Mood", "Balanced"]

        for benefit in targetBenefits {
            if let matching = byNeurochemical[benefit]?.first {
                starters.append(matching)
            }
        }

        // Fill remaining slots with popular/active personas
        if starters.count < 5 {
            let starterIds = Set(starters.map(\.personaId))
            let remaining = allPersonas
                .filter { !starterIds.contains($0.personaId) }
                .prefix(5 - starters.count)
            starters.append(contentsOf: remaining)
        }

        return Array(starters.prefix(5))
    }

    // MARK: - Works Well With

    /// Get suggested personas that work well with a given persona
    func suggestedPairings(for persona: Persona, limit: Int = 5) -> [Persona] {
        // If persona has explicit worksWellWith, use those
        if let pairings = persona.worksWellWith, !pairings.isEmpty {
            return personas(byIds: Array(pairings.prefix(limit)))
        }

        // Otherwise, suggest personas with complementary benefits
        var suggestions: [Persona] = []

        // Find personas with different neurochemical benefits
        for benefit in neurochemicalBenefits where benefit != persona.neurochemicalBenefit {
            if let matching = byNeurochemical[benefit]?.first(where: { $0.personaId != persona.personaId }) {
                suggestions.append(matching)
                if suggestions.count >= limit { break }
            }
        }

        // Fill with same specialty if needed
        if suggestions.count < limit {
            let sameSpecialty = bySpecialty[persona.specialty]?
                .filter { $0.personaId != persona.personaId && !suggestions.contains(where: { $0.personaId == $0.personaId }) }
                .prefix(limit - suggestions.count) ?? []
            suggestions.append(contentsOf: sameSpecialty)
        }

        return Array(suggestions.prefix(limit))
    }
}

// MARK: - Preview Support

extension PersonaPoolService {
    static var preview: PersonaPoolService {
        let service = PersonaPoolService()
        service.allPersonas = [
            Persona(id: "1", name: "Dr. Ada Lovelace", glyph: "🔬", specialty: "Computer Science"),
            Persona(id: "2", name: "Marcus Aurelius", glyph: "📜", specialty: "Philosophy"),
            Persona(id: "3", name: "Marie Curie", glyph: "⚗️", specialty: "Physics"),
            Persona(id: "4", name: "Leonardo da Vinci", glyph: "🎨", specialty: "Art & Science"),
            Persona(id: "5", name: "Nikola Tesla", glyph: "⚡", specialty: "Engineering")
        ]
        service.buildIndexes()
        return service
    }
}
