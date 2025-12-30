import Foundation

/// Service for interacting with local Ollama instance
@MainActor
final class OllamaService: ObservableObject, ModelProviderService, ModelListingProvider {
    // MARK: - Published State

    @Published private(set) var isRunning = false
    @Published private(set) var availableModels: [OllamaModel] = []
    @Published private(set) var lastError: Error?

    // MARK: - Configuration

    let provider = ModelProvider.ollama
    private let baseURL: URL
    private let session: URLSession

    // MARK: - Initialization

    init(baseURL: URL = URL(string: "http://localhost:11434")!) {
        self.baseURL = baseURL

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 300 // 5 min for generation
        self.session = URLSession(configuration: config)
    }

    // MARK: - ModelProviderService

    func isAvailable() async -> Bool {
        do {
            let url = baseURL.appendingPathComponent("api/tags")
            let (_, response) = try await session.data(from: url)

            guard let httpResponse = response as? HTTPURLResponse else {
                return false
            }

            let available = httpResponse.statusCode == 200
            await MainActor.run {
                self.isRunning = available
            }
            return available
        } catch {
            await MainActor.run {
                self.isRunning = false
            }
            return false
        }
    }

    func generate(prompt: String, config: ModelConfiguration) async throws -> String {
        guard await isAvailable() else {
            throw ModelError.ollamaNotRunning
        }

        let modelName = config.modelName ?? "llama3.2"

        let requestBody: [String: Any] = [
            "model": modelName,
            "prompt": prompt,
            "stream": false,
            "options": [
                "temperature": config.temperature,
                "num_predict": config.maxTokens ?? 2048
            ]
        ]

        let url = baseURL.appendingPathComponent("api/generate")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ModelError.generationFailed("Invalid response")
        }

        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw ModelError.generationFailed("HTTP \(httpResponse.statusCode): \(errorMessage)")
        }

        struct OllamaGenerateResponse: Codable {
            let response: String
            let done: Bool
            let totalDuration: Int64?

            enum CodingKeys: String, CodingKey {
                case response, done
                case totalDuration = "total_duration"
            }
        }

        let generateResponse = try JSONDecoder().decode(OllamaGenerateResponse.self, from: data)
        return generateResponse.response
    }

    // MARK: - ModelListingProvider

    func listModels() async throws -> [String] {
        let models = try await fetchModels()
        return models.map { $0.name }
    }

    // MARK: - Additional Methods

    /// Fetch detailed model information
    func fetchModels() async throws -> [OllamaModel] {
        guard await isAvailable() else {
            throw ModelError.ollamaNotRunning
        }

        let url = baseURL.appendingPathComponent("api/tags")
        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw ModelError.generationFailed("Failed to list models")
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let modelsResponse = try decoder.decode(OllamaModelsResponse.self, from: data)

        await MainActor.run {
            self.availableModels = modelsResponse.models
        }

        return modelsResponse.models
    }

    /// Refresh the list of available models
    func refreshModels() async {
        do {
            _ = try await fetchModels()
            lastError = nil
        } catch {
            lastError = error
        }
    }

    /// Check status and refresh models
    func checkStatus() async {
        let available = await isAvailable()
        if available {
            await refreshModels()
        }
    }

    /// Pull a new model (long-running operation)
    func pullModel(_ modelName: String, progress: @escaping (Double) -> Void) async throws {
        let url = baseURL.appendingPathComponent("api/pull")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let requestBody = ["name": modelName]
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        // Streaming response for progress
        let (bytes, response) = try await session.bytes(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw ModelError.generationFailed("Failed to pull model")
        }

        for try await line in bytes.lines {
            guard let data = line.data(using: .utf8) else { continue }

            struct PullProgress: Codable {
                let status: String
                let completed: Int64?
                let total: Int64?
            }

            if let pullProgress = try? JSONDecoder().decode(PullProgress.self, from: data) {
                if let completed = pullProgress.completed, let total = pullProgress.total, total > 0 {
                    let progressValue = Double(completed) / Double(total)
                    await MainActor.run {
                        progress(progressValue)
                    }
                }
            }
        }

        // Refresh models after pull
        await refreshModels()
    }
}

// MARK: - Preview Support

extension OllamaService {
    static var preview: OllamaService {
        let service = OllamaService()
        service.isRunning = true
        service.availableModels = [
            OllamaModel(name: "llama3.2:latest", size: 2_000_000_000, digest: "abc123", modifiedAt: Date()),
            OllamaModel(name: "mistral:latest", size: 4_000_000_000, digest: "def456", modifiedAt: Date()),
            OllamaModel(name: "codellama:7b", size: 3_800_000_000, digest: "ghi789", modifiedAt: Date())
        ]
        return service
    }
}
