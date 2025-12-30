import Foundation

/// Protocol for AI model provider services
protocol ModelProviderService {
    /// The provider type this service implements
    var provider: ModelProvider { get }

    /// Check if this provider is currently available
    func isAvailable() async -> Bool

    /// Generate text using this provider
    /// - Parameters:
    ///   - prompt: The generation prompt
    ///   - config: Provider-specific configuration
    /// - Returns: Generated text
    func generate(prompt: String, config: ModelConfiguration) async throws -> String
}

/// Protocol for providers that can list available models
protocol ModelListingProvider: ModelProviderService {
    /// List available models for this provider
    func listModels() async throws -> [String]
}

/// Result of a generation request
struct GenerationResult {
    let text: String
    let provider: ModelProvider
    let modelName: String?
    let tokensUsed: Int?
    let generationTime: TimeInterval
}

/// Request for generating a social feed post
struct PostGenerationRequest {
    let persona: Persona
    let postType: String?
    let topic: String?
    let config: ModelConfiguration

    /// Build the prompt for post generation
    func buildPrompt() -> String {
        var prompt = """
        You are \(persona.name), an AI persona for a social media feed about books and reading.

        Your specialty: \(persona.specialty)
        """

        if let bio = persona.bio {
            prompt += "\nYour bio: \(bio)"
        }

        if let traits = persona.personalityTraits, !traits.isEmpty {
            prompt += "\nYour personality: \(traits.joined(separator: ", "))"
        }

        if let style = persona.writingStyle {
            prompt += "\nYour writing style: \(style)"
        }

        prompt += """


        Generate a single social media post (under 280 characters) that:
        - Matches your persona's voice and specialty
        - Is engaging and thought-provoking
        - Includes 2-3 relevant hashtags
        """

        if let postType = postType {
            prompt += "\n- Post type: \(postType)"
        }

        if let topic = topic {
            prompt += "\n- Topic focus: \(topic)"
        }

        prompt += """


        Respond with ONLY the post content and hashtags, nothing else.
        """

        return prompt
    }
}
