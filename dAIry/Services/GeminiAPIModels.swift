//
//  GeminiAPIModels.swift
//  dAIry
//
//  Created for Gemini API integration
//

import Foundation

// MARK: - Request Models

struct GeminiRequest: Codable {
    let contents: [GeminiContent]
    let generationConfig: GeminiGenerationConfig?
    let safetySettings: [GeminiSafetySetting]?
    
    init(contents: [GeminiContent], generationConfig: GeminiGenerationConfig? = nil, safetySettings: [GeminiSafetySetting]? = nil) {
        self.contents = contents
        self.generationConfig = generationConfig
        self.safetySettings = safetySettings
    }
}

struct GeminiContent: Codable {
    let parts: [GeminiPart]
    let role: String?
    
    init(parts: [GeminiPart], role: String? = nil) {
        self.parts = parts
        self.role = role
    }
}

struct GeminiPart: Codable {
    let text: String
}

struct GeminiGenerationConfig: Codable {
    let temperature: Double?
    let topK: Int?
    let topP: Double?
    let maxOutputTokens: Int?
    let stopSequences: [String]?
    
    enum CodingKeys: String, CodingKey {
        case temperature
        case topK
        case topP
        case maxOutputTokens
        case stopSequences
    }
    
    init(temperature: Double? = nil, topK: Int? = nil, topP: Double? = nil, maxOutputTokens: Int? = nil, stopSequences: [String]? = nil) {
        self.temperature = temperature
        self.topK = topK
        self.topP = topP
        self.maxOutputTokens = maxOutputTokens
        self.stopSequences = stopSequences
    }
}

struct GeminiSafetySetting: Codable {
    let category: String
    let threshold: String
}

// MARK: - Response Models

struct GeminiResponse: Codable {
    let candidates: [GeminiCandidate]
    let promptFeedback: GeminiPromptFeedback?
    let usageMetadata: GeminiUsageMetadata?
    
    enum CodingKeys: String, CodingKey {
        case candidates
        case promptFeedback
        case usageMetadata
    }
}

struct GeminiCandidate: Codable {
    let content: GeminiContent
    let finishReason: String?
    let safetyRatings: [GeminiSafetyRating]?
    let citationMetadata: GeminiCitationMetadata?
    
    enum CodingKeys: String, CodingKey {
        case content
        case finishReason
        case safetyRatings
        case citationMetadata
    }
}

struct GeminiPromptFeedback: Codable {
    let blockReason: String?
    let safetyRatings: [GeminiSafetyRating]?
    
    enum CodingKeys: String, CodingKey {
        case blockReason
        case safetyRatings
    }
}

struct GeminiSafetyRating: Codable {
    let category: String
    let probability: String
}

struct GeminiCitationMetadata: Codable {
    let citationSources: [GeminiCitationSource]?
    
    enum CodingKeys: String, CodingKey {
        case citationSources
    }
}

struct GeminiCitationSource: Codable {
    let startIndex: Int?
    let endIndex: Int?
    let uri: String?
    let license: String?
    
    enum CodingKeys: String, CodingKey {
        case startIndex
        case endIndex
        case uri
        case license
    }
}

struct GeminiUsageMetadata: Codable {
    let promptTokenCount: Int?
    let candidatesTokenCount: Int?
    let totalTokenCount: Int?
    
    enum CodingKeys: String, CodingKey {
        case promptTokenCount
        case candidatesTokenCount
        case totalTokenCount
    }
}

// MARK: - Error Types

enum GeminiAPIError: Error, LocalizedError {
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
    case contentBlocked(String)
    case validationFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .networkError(let error):
            return "Network error occurred: \(error.localizedDescription)"
        case .invalidResponse:
            return "The server returned an invalid response"
        case .rateLimited:
            return "Rate limit exceeded. Please try again later"
        case .authenticationFailed:
            return "Authentication failed. Please check your API key"
        case .invalidAPIKey:
            return "Invalid API key. Please verify your Gemini API key"
        case .requestTooLarge:
            return "Request is too large. Please reduce the amount of data"
        case .serverError(let code):
            return "Server error occurred (HTTP \(code))"
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        case .noContent:
            return "No content was generated in the response"
        case .apiKeyNotFound:
            return "API key not found. Please set your Gemini API key in settings"
        case .contentBlocked(let reason):
            return "Content was blocked: \(reason)"
        case .validationFailed(let reason):
            return "Response validation failed: \(reason)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .networkError:
            return "Check your internet connection and try again"
        case .invalidResponse:
            return "This may be a temporary issue. Please try again"
        case .rateLimited:
            return "Wait a few moments before making another request"
        case .authenticationFailed, .invalidAPIKey:
            return "Go to Settings and verify your Gemini API key is correct"
        case .requestTooLarge:
            return "Try reducing the amount of data being sent"
        case .serverError:
            return "This is a server-side issue. Please try again later"
        case .decodingError:
            return "This may indicate an API change. Please update the app"
        case .noContent:
            return "Try generating the entry again"
        case .apiKeyNotFound:
            return "Go to Settings and enter your Gemini API key"
        case .contentBlocked:
            return "The content may have triggered safety filters. Try again with different data"
        case .validationFailed:
            return "The generated content didn't meet quality standards. Try again"
        }
    }
}

// MARK: - Configuration

struct GeminiAPIConfiguration {
    static let baseURL = "https://generativelanguage.googleapis.com/v1beta/models"
    static let defaultModel = "gemini-1.5-flash"
    static let defaultMaxOutputTokens = 1000
    static let defaultTemperature = 0.7
    static let defaultTopK = 40
    static let defaultTopP = 0.95
    
    static func endpoint(model: String = defaultModel, apiKey: String) -> String {
        return "\(baseURL)/\(model):generateContent?key=\(apiKey)"
    }
    
    static func headers() -> [String: String] {
        return [
            "Content-Type": "application/json"
        ]
    }
    
    static func defaultGenerationConfig() -> GeminiGenerationConfig {
        return GeminiGenerationConfig(
            temperature: defaultTemperature,
            topK: defaultTopK,
            topP: defaultTopP,
            maxOutputTokens: defaultMaxOutputTokens,
            stopSequences: nil
        )
    }
    
    static func defaultSafetySettings() -> [GeminiSafetySetting] {
        return [
            GeminiSafetySetting(category: "HARM_CATEGORY_HARASSMENT", threshold: "BLOCK_MEDIUM_AND_ABOVE"),
            GeminiSafetySetting(category: "HARM_CATEGORY_HATE_SPEECH", threshold: "BLOCK_MEDIUM_AND_ABOVE"),
            GeminiSafetySetting(category: "HARM_CATEGORY_SEXUALLY_EXPLICIT", threshold: "BLOCK_MEDIUM_AND_ABOVE"),
            GeminiSafetySetting(category: "HARM_CATEGORY_DANGEROUS_CONTENT", threshold: "BLOCK_MEDIUM_AND_ABOVE")
        ]
    }
}
