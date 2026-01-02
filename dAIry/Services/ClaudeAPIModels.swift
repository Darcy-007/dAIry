import Foundation

// MARK: - Claude API Request Models

/// Request structure for Claude API calls
struct ClaudeRequest: Codable {
    let model: String
    let maxTokens: Int
    let messages: [ClaudeMessage]
    
    enum CodingKeys: String, CodingKey {
        case model
        case maxTokens = "max_tokens"
        case messages
    }
    
    init(model: String = "claude-3-5-sonnet-20241022", maxTokens: Int = 1000, messages: [ClaudeMessage]) {
        self.model = model
        self.maxTokens = maxTokens
        self.messages = messages
    }
}

/// Individual message in Claude API request
struct ClaudeMessage: Codable {
    let role: String
    let content: String
    
    init(role: MessageRole, content: String) {
        self.role = role.rawValue
        self.content = content
    }
}

/// Message roles for Claude API
enum MessageRole: String, CaseIterable {
    case user = "user"
    case assistant = "assistant"
}

// MARK: - Claude API Response Models

/// Response structure from Claude API
struct ClaudeResponse: Codable {
    let id: String
    let type: String
    let role: String
    let content: [ClaudeContent]
    let model: String
    let stopReason: String?
    let stopSequence: String?
    let usage: ClaudeUsage
    
    enum CodingKeys: String, CodingKey {
        case id, type, role, content, model
        case stopReason = "stop_reason"
        case stopSequence = "stop_sequence"
        case usage
    }
}

/// Content block in Claude API response
struct ClaudeContent: Codable {
    let type: String
    let text: String
}

/// Usage statistics from Claude API response
struct ClaudeUsage: Codable {
    let inputTokens: Int
    let outputTokens: Int
    
    enum CodingKeys: String, CodingKey {
        case inputTokens = "input_tokens"
        case outputTokens = "output_tokens"
    }
}

// MARK: - Error Models

/// Errors specific to Claude API operations
enum ClaudeAPIError: Error, LocalizedError {
    case networkError(Error)
    case invalidResponse
    case rateLimited
    case authenticationFailed
    case invalidAPIKey
    case requestTooLarge
    case serverError(Int)
    case decodingError(Error)
    case noContent
    case apiKeyNotFound
    
    var errorDescription: String? {
        switch self {
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidResponse:
            return "Invalid response from Claude API"
        case .rateLimited:
            return "Rate limit exceeded. Please try again later."
        case .authenticationFailed:
            return "Authentication failed. Please check your API key."
        case .invalidAPIKey:
            return "Invalid API key provided"
        case .requestTooLarge:
            return "Request too large for Claude API"
        case .serverError(let code):
            return "Server error with code: \(code)"
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        case .noContent:
            return "No content received from Claude API"
        case .apiKeyNotFound:
            return "API key not found in keychain"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .networkError:
            return "Check your internet connection and try again."
        case .rateLimited:
            return "Wait a few minutes before making another request."
        case .authenticationFailed, .invalidAPIKey, .apiKeyNotFound:
            return "Please verify your Claude API key in the app settings."
        case .requestTooLarge:
            return "Try reducing the amount of data in your request."
        case .serverError:
            return "This is a temporary server issue. Please try again later."
        default:
            return "Please try again or contact support if the problem persists."
        }
    }
}

// MARK: - API Configuration

/// Configuration for Claude API requests
struct ClaudeAPIConfiguration {
    static let baseURL = "https://api.anthropic.com/v1/messages"
    static let defaultModel = "claude-3-5-sonnet-20241022"
    static let defaultMaxTokens = 1000
    static let apiVersion = "2023-06-01"
    
    /// Headers required for Claude API requests
    static func headers(apiKey: String) -> [String: String] {
        return [
            "Content-Type": "application/json",
            "x-api-key": apiKey,
            "anthropic-version": apiVersion
        ]
    }
}