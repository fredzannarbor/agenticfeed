import Foundation
import Combine

/// Service for iOS to request post generation from Mac
@MainActor
final class TriggerService: ObservableObject {
    // MARK: - Published State

    @Published private(set) var isWaitingForResponse = false
    @Published private(set) var lastResponse: TriggerResponse?
    @Published private(set) var lastError: Error?

    // MARK: - Private

    private let container = iCloudContainer.shared
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private var responseMonitor: Task<Void, Never>?

    // MARK: - Initialization

    init() {
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]

        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    deinit {
        responseMonitor?.cancel()
    }

    // MARK: - Trigger Generation

    /// Request the Mac to generate new posts
    /// - Parameters:
    ///   - count: Number of posts to generate (default 10)
    ///   - persona: Optional specific persona to use
    /// - Returns: The trigger request that was sent
    @discardableResult
    func requestGeneration(count: Int = 10, persona: String? = nil) async throws -> TriggerRequest {
        isWaitingForResponse = true
        lastError = nil
        lastResponse = nil

        let request = TriggerRequest(postCount: count, personaFilter: persona)
        let data = try encoder.encode(request)
        try data.write(to: container.triggerURL, options: .atomic)

        // Start monitoring for response
        startResponseMonitoring(requestId: request.requestId)

        return request
    }

    /// Cancel waiting for a response
    func cancelWaiting() {
        responseMonitor?.cancel()
        responseMonitor = nil
        isWaitingForResponse = false
    }

    // MARK: - Response Monitoring

    private func startResponseMonitoring(requestId: String) {
        responseMonitor?.cancel()

        responseMonitor = Task { [weak self] in
            let responseURL = iCloudContainer.shared.responseURL
            let startTime = Date()
            let timeout: TimeInterval = 120 // 2 minute timeout

            while !Task.isCancelled {
                // Check for timeout
                if Date().timeIntervalSince(startTime) > timeout {
                    await MainActor.run {
                        self?.lastError = TriggerError.timeout
                        self?.isWaitingForResponse = false
                    }
                    return
                }

                // Check for response file
                if FileManager.default.fileExists(atPath: responseURL.path) {
                    do {
                        let data = try Data(contentsOf: responseURL)
                        let response = try self?.decoder.decode(TriggerResponse.self, from: data)

                        if response?.requestId == requestId {
                            await MainActor.run {
                                self?.lastResponse = response
                                self?.isWaitingForResponse = false
                            }

                            // Clean up response file
                            try? FileManager.default.removeItem(at: responseURL)
                            return
                        }
                    } catch {
                        // Response file exists but couldn't be read, keep waiting
                    }
                }

                // Poll every second
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }
}

// MARK: - Errors

enum TriggerError: LocalizedError {
    case timeout
    case macNotResponding
    case generationFailed(String)

    var errorDescription: String? {
        switch self {
        case .timeout:
            return "Request timed out. Make sure your Mac is running the ASF watcher."
        case .macNotResponding:
            return "Mac is not responding to trigger requests."
        case .generationFailed(let message):
            return "Generation failed: \(message)"
        }
    }
}

// MARK: - Mac-specific: Trigger Watcher

#if os(macOS)
extension TriggerService {
    /// Watch for trigger files and process them (Mac only)
    func startWatching() {
        let triggerURL = container.triggerURL

        // Use DispatchSource for file monitoring
        let fileDescriptor = open(container.activeDirectory.path, O_EVTONLY)
        guard fileDescriptor >= 0 else {
            print("Failed to open directory for monitoring")
            return
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fileDescriptor,
            eventMask: .write,
            queue: .global()
        )

        source.setEventHandler { [weak self] in
            Task {
                await self?.checkForTrigger()
            }
        }

        source.setCancelHandler {
            close(fileDescriptor)
        }

        source.resume()
    }

    private func checkForTrigger() async {
        let triggerURL = container.triggerURL

        guard FileManager.default.fileExists(atPath: triggerURL.path) else {
            return
        }

        do {
            let data = try Data(contentsOf: triggerURL)
            let request = try decoder.decode(TriggerRequest.self, from: data)

            // Process the request
            await processRequest(request)

        } catch {
            print("Failed to process trigger: \(error)")
        }
    }

    private func processRequest(_ request: TriggerRequest) async {
        // Run Claude Code to generate posts
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/local/bin/claude")
        process.arguments = ["-p", "Run /socialfeed to generate \(request.postCount) new posts"]

        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = outputPipe

        do {
            try process.run()
            process.waitUntilExit()

            let success = process.terminationStatus == 0

            // Sync from local to iCloud
            if success {
                try await container.syncFromLocalClaudeFeed()
            }

            // Write response
            let response = TriggerResponse(
                requestId: request.requestId,
                completedAt: Date(),
                postsGenerated: success ? request.postCount : 0,
                success: success,
                errorMessage: success ? nil : "Claude Code exited with status \(process.terminationStatus)"
            )

            let responseData = try encoder.encode(response)
            try responseData.write(to: container.responseURL, options: .atomic)

            // Remove trigger file
            try FileManager.default.removeItem(at: container.triggerURL)

        } catch {
            print("Failed to run Claude: \(error)")
        }
    }
}
#endif
