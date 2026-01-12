import Foundation

/// A record of a post generation event
struct GenerationRecord: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let postsRequested: Int
    let postsGenerated: Int
    let provider: String
    let target: String?
    let durationSeconds: Double?
    let tokensUsed: Int?
    let success: Bool
    let errorMessage: String?

    init(
        postsRequested: Int,
        postsGenerated: Int,
        provider: String,
        target: String? = nil,
        durationSeconds: Double? = nil,
        tokensUsed: Int? = nil,
        success: Bool = true,
        errorMessage: String? = nil
    ) {
        self.id = UUID()
        self.timestamp = Date()
        self.postsRequested = postsRequested
        self.postsGenerated = postsGenerated
        self.provider = provider
        self.target = target
        self.durationSeconds = durationSeconds
        self.tokensUsed = tokensUsed
        self.success = success
        self.errorMessage = errorMessage
    }
}

/// Manages generation history with persistence
@MainActor
final class GenerationHistory: ObservableObject {
    static let shared = GenerationHistory()

    @Published private(set) var records: [GenerationRecord] = []

    private let storageKey = "generationHistory"
    private let maxRecords = 100

    private init() {
        load()
    }

    // MARK: - Statistics

    var totalGenerations: Int { records.count }

    var totalPostsGenerated: Int {
        records.reduce(0) { $0 + $1.postsGenerated }
    }

    var totalTokensUsed: Int {
        records.compactMap(\.tokensUsed).reduce(0, +)
    }

    var successRate: Double {
        guard !records.isEmpty else { return 0 }
        let successful = records.filter(\.success).count
        return Double(successful) / Double(records.count) * 100
    }

    var providerBreakdown: [(provider: String, count: Int)] {
        let grouped = Dictionary(grouping: records, by: \.provider)
        return grouped.map { (provider: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count }
    }

    var averageDuration: Double? {
        let durations = records.compactMap(\.durationSeconds)
        guard !durations.isEmpty else { return nil }
        return durations.reduce(0, +) / Double(durations.count)
    }

    // MARK: - Actions

    func addRecord(_ record: GenerationRecord) {
        records.insert(record, at: 0)

        // Trim to max records
        if records.count > maxRecords {
            records = Array(records.prefix(maxRecords))
        }

        save()
    }

    func clearHistory() {
        records = []
        save()
    }

    // MARK: - Persistence

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(records) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let loaded = try? decoder.decode([GenerationRecord].self, from: data) {
            records = loaded
        }
    }
}
