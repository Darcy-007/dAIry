# Design Document: Gemini API Migration

## Overview

This document outlines the design for migrating the dAIry iOS app from Anthropic's Claude API to Google's Gemini API. The migration will replace the existing `ClaudeAPIService` with a new `GeminiAPIService` while maintaining the same interface and functionality. This ensures minimal disruption to the rest of the application while leveraging Gemini's capabilities for diary entry generation.

### Goals

- Replace Claude API integration with Gemini API
- Maintain the same service interface for backward compatibility
- Ensure secure API key storage and management
- Preserve or improve diary entry quality
- Implement robust error handling and retry logic
- Support testing through mock implementations

### Non-Goals

- Changing the UI or user-facing features beyond API key input
- Supporting multiple AI providers simultaneously
- Migrating existing diary entries or data structures
- Implementing streaming responses (Gemini supports this, but not required for MVP)

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Application Layer                        │
│  (DataCollectionManager, EntryStorageManager, Views)        │
└────────────────────────┬────────────────────────────────────┘
                         │
                         │ Uses Protocol
                         ▼
┌─────────────────────────────────────────────────────────────┐
│              GeminiAPIServiceProtocol                        │
│  - generateDairyEntry(from:) async throws -> String         │
│  - formatPrompt(from:) -> String                            │
│  - setAPIKey(_:) throws                                     │
│  - hasAPIKey() -> Bool                                      │
│  - generateDairyEntryWithFallback(from:) async -> String    │
└────────────────────────┬────────────────────────────────────┘
                         │
                         │ Implements
                         ▼
┌─────────────────────────────────────────────────────────────┐
│                   GeminiAPIService                           │
│                                                              │
│  Dependencies:                                               │
│  - URLSession (network requests)                            │
│  - KeychainManager (secure storage)                         │
│  - JSONEncoder/Decoder (serialization)                      │
│                                                              │
│  Responsibilities:                                           │
│  - Format prompts for Gemini                                │
│  - Make API calls with retry logic                          │
│  - Parse and validate responses                             │
│  - Handle errors gracefully                                 │
│  - Generate fallback entries                                │
└────────────────────────┬────────────────────────────────────┘
                         │
                         │ Uses
                         ▼
┌─────────────────────────────────────────────────────────────┐
│                    Supporting Components                     │
│                                                              │
│  ┌──────────────────┐  ┌──────────────────┐                │
│  │ GeminiAPIModels  │  │ KeychainManager  │                │
│  │                  │  │                  │                │
│  │ - GeminiRequest  │  │ - Store API key  │                │
│  │ - GeminiResponse │  │ - Retrieve key   │                │
│  │ - GeminiError    │  │ - Check exists   │                │
│  │ - Configuration  │  │ - Delete key     │                │
│  └──────────────────┘  └──────────────────┘                │
└─────────────────────────────────────────────────────────────┘
```

### File Structure

```
dAIry/
├── Services/
│   ├── GeminiAPIService.swift      (Main service implementation)
│   ├── GeminiAPIModels.swift       (Request/Response models, errors, config)
│   └── KeychainManager.swift       (Updated for Gemini key storage)
├── Models/
│   └── DailyDataBundle.swift       (No changes needed)
└── Managers/
    └── DataCollectionManager.swift (Update to use GeminiAPIService)
```

## Components and Interfaces

### 1. GeminiAPIServiceProtocol

The protocol defines the contract that the service must implement. This remains identical to the Claude version to ensure backward compatibility.

```swift
protocol GeminiAPIServiceProtocol {
    func generateDairyEntry(from data: DailyDataBundle) async throws -> String
    func formatPrompt(from data: DailyDataBundle) -> String
    func setAPIKey(_ apiKey: String) throws
    func hasAPIKey() -> Bool
    func generateDairyEntryWithFallback(from data: DailyDataBundle) async -> String
}
```

### 2. GeminiAPIService

The main service class that implements the protocol.

**Properties:**
- `urlSession: URLSession` - For making network requests
- `keychainManager: KeychainManager` - For secure API key storage
- `jsonEncoder: JSONEncoder` - For encoding requests
- `jsonDecoder: JSONDecoder` - For decoding responses

**Key Methods:**

#### generateDairyEntry(from:)
- Validates API key exists
- Retrieves API key from keychain
- Formats prompt from daily data
- Creates Gemini request
- Makes API call with retry logic
- Parses and validates response
- Returns generated diary entry

#### formatPrompt(from:)
- Takes DailyDataBundle as input
- Formats data into a structured prompt
- Includes activity, location, transaction, and photo data
- Provides clear instructions for Gemini
- Returns formatted prompt string

#### makeAPICallWithRetry(request:apiKey:maxRetries:)
- Implements exponential backoff
- Handles rate limiting with longer delays
- Retries on transient errors
- Fails fast on authentication errors
- Returns response or throws error

#### parseAndValidateResponse(_:)
- Extracts text from Gemini response
- Validates content quality (length, pronouns, narrative style)
- Cleans formatting artifacts
- Returns validated diary entry text

#### generateFallbackEntry(from:)
- Creates simple narrative from available data
- Includes note about offline generation
- Returns fallback diary entry

### 3. GeminiAPIModels

#### GeminiRequest
```swift
struct GeminiRequest: Codable {
    let contents: [GeminiContent]
    let generationConfig: GeminiGenerationConfig?
    let safetySettings: [GeminiSafetySetting]?
}

struct GeminiContent: Codable {
    let parts: [GeminiPart]
    let role: String?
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
}

struct GeminiSafetySetting: Codable {
    let category: String
    let threshold: String
}
```

#### GeminiResponse
```swift
struct GeminiResponse: Codable {
    let candidates: [GeminiCandidate]
    let promptFeedback: GeminiPromptFeedback?
    let usageMetadata: GeminiUsageMetadata?
}

struct GeminiCandidate: Codable {
    let content: GeminiContent
    let finishReason: String?
    let safetyRatings: [GeminiSafetyRating]?
    let citationMetadata: GeminiCitationMetadata?
}

struct GeminiPromptFeedback: Codable {
    let blockReason: String?
    let safetyRatings: [GeminiSafetyRating]?
}

struct GeminiSafetyRating: Codable {
    let category: String
    let probability: String
}

struct GeminiCitationMetadata: Codable {
    let citationSources: [GeminiCitationSource]?
}

struct GeminiCitationSource: Codable {
    let startIndex: Int?
    let endIndex: Int?
    let uri: String?
    let license: String?
}

struct GeminiUsageMetadata: Codable {
    let promptTokenCount: Int?
    let candidatesTokenCount: Int?
    let totalTokenCount: Int?
}
```

#### GeminiAPIError
```swift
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
    
    var errorDescription: String? { ... }
    var recoverySuggestion: String? { ... }
}
```

#### GeminiAPIConfiguration
```swift
struct GeminiAPIConfiguration {
    static let baseURL = "https://generativelanguage.googleapis.com/v1beta/models"
    static let defaultModel = "gemini-1.5-flash"
    static let defaultMaxOutputTokens = 1000
    static let defaultTemperature = 0.7
    static let defaultTopK = 40
    static let defaultTopP = 0.95
    
    static func endpoint(model: String, apiKey: String) -> String {
        return "\(baseURL)/\(model):generateContent?key=\(apiKey)"
    }
    
    static func headers() -> [String: String] {
        return [
            "Content-Type": "application/json"
        ]
    }
}
```

### 4. KeychainManager Updates

Update the KeychainManager to support Gemini API key storage:

```swift
// Add new methods
func storeGeminiAPIKey(_ apiKey: String) throws
func getGeminiAPIKey() throws -> String
func removeGeminiAPIKey() throws
func hasGeminiAPIKey() -> Bool

// Update constants
private struct Constants {
    static let service = "com.dairy.app"
    static let geminiAPIKeyAccount = "gemini_api_key"
}
```

## Data Models

### Input: DailyDataBundle
No changes needed. The existing model contains:
- `date: Date`
- `stepCount: Int`
- `activitySummary: HKActivitySummary?`
- `locations: [CLLocation]`
- `transactions: [PKPaymentTransaction]`
- `photoOfTheDay: UIImage?`

### Output: String
The generated diary entry as a plain text string.

## Error Handling

### Error Categories

1. **Authentication Errors**
   - Invalid API key
   - Missing API key
   - Authentication failed
   - Action: Prompt user to check/update API key

2. **Rate Limiting**
   - Too many requests
   - Action: Exponential backoff with longer delays (5s base)

3. **Network Errors**
   - Connection timeout
   - No internet
   - Action: Retry with exponential backoff (1s base)

4. **Server Errors**
   - 5xx status codes
   - Action: Retry with exponential backoff

5. **Content Errors**
   - Content blocked by safety filters
   - No content in response
   - Invalid response format
   - Action: Log error, use fallback entry

6. **Validation Errors**
   - Response too short/long
   - Missing first-person pronouns
   - Too many bullet points
   - Action: Retry once, then use fallback

### Retry Strategy

```
Attempt 0: Immediate
Attempt 1: Wait 1s (network) or 5s (rate limit)
Attempt 2: Wait 2s (network) or 10s (rate limit)
Attempt 3: Wait 4s (network) or 20s (rate limit)
Max: 30s (network) or 120s (rate limit)

Jitter: ±20% for network, ±10% for rate limits
```

### Fallback Behavior

When all retries fail or API is unavailable:
1. Generate simple narrative from available data
2. Include step count, locations, transactions, photos
3. Add note: "This entry was created offline"
4. Return fallback entry (never throw error to user)

## Prompt Engineering for Gemini

### Prompt Structure

The prompt will be adapted for Gemini's strengths:

1. **Clear Role Definition**
   - "You are writing a personal diary entry"
   - Sets context for first-person narrative

2. **Structured Data Presentation**
   - Use clear sections with emoji headers
   - Present data in digestible chunks
   - Provide context for each data point

3. **Explicit Instructions**
   - Specify word count (150-300 words)
   - Define tone (authentic, conversational)
   - List what to include and avoid
   - Request specific structure (opening, body, reflection)

4. **Examples and Constraints**
   - Show desired output style
   - Specify first-person perspective
   - Emphasize narrative over lists

### Differences from Claude Prompt

- **More explicit structure**: Gemini benefits from clearer formatting
- **Shorter instructions**: Gemini works well with concise directives
- **Emphasis on examples**: Showing desired output helps Gemini
- **Safety considerations**: Gemini has built-in safety filters

### Sample Prompt Template

```
You are writing a personal diary entry for [Day], [Date].

Write as if reflecting on your day in a personal journal. Make it authentic and engaging.

Here's what happened today:

🏃‍♂️ Physical Activity:
- [Activity data]

📍 Places & Movement:
- [Location data]

💳 Purchases & Spending:
- [Transaction data]

📸 Captured Moments:
- [Photo data]

Write a personal reflection (150-300 words) that:
1. Opens with the day's overall feeling
2. Weaves the data into a natural story
3. Includes emotional reflection
4. Captures the human experience
5. Ends with a reflection

Use first person, be conversational, and create an entry worth reading in a year.

Avoid listing data points, generic language, or technical details.
```

## Testing Strategy

### Unit Tests

1. **GeminiAPIServiceTests**
   - Test prompt formatting with various data combinations
   - Test API key storage and retrieval
   - Test request construction
   - Test response parsing
   - Test error handling for each error type
   - Test retry logic with mock failures
   - Test fallback entry generation

2. **GeminiAPIModelsTests**
   - Test request encoding
   - Test response decoding
   - Test error cases
   - Test configuration values

3. **KeychainManagerTests**
   - Test Gemini API key storage
   - Test key retrieval
   - Test key deletion
   - Test key existence check

### Integration Tests

1. **API Call Tests** (with real API)
   - Test successful diary entry generation
   - Test with minimal data
   - Test with full data
   - Test error scenarios (invalid key, rate limit)

2. **End-to-End Tests**
   - Test complete flow from data collection to entry generation
   - Test fallback behavior
   - Test API key management flow

### Mock Implementation

```swift
#if DEBUG
class MockGeminiAPIService: GeminiAPIServiceProtocol {
    var shouldFail = false
    var mockResponse = "Mock diary entry"
    var hasStoredAPIKey = false
    var callCount = 0
    
    func generateDairyEntry(from data: DailyDataBundle) async throws -> String {
        callCount += 1
        if shouldFail {
            throw GeminiAPIError.networkError(NSError(domain: "MockError", code: 0))
        }
        try await Task.sleep(nanoseconds: 500_000_000)
        return mockResponse
    }
    
    // ... other protocol methods
}
#endif
```

## Migration Path

### Phase 1: Create New Files
1. Create `GeminiAPIModels.swift` with all models
2. Create `GeminiAPIService.swift` with service implementation
3. Update `KeychainManager.swift` with Gemini methods

### Phase 2: Update Dependencies
1. Update `DataCollectionManager` to use `GeminiAPIService`
2. Update any views that reference the API service
3. Update settings view for Gemini API key input

### Phase 3: Remove Old Code
1. Delete `ClaudeAPIService.swift`
2. Delete `ClaudeAPIModels.swift`
3. Remove Claude-specific keychain methods

### Phase 4: Testing
1. Run unit tests
2. Test with real API key
3. Test error scenarios
4. Test fallback behavior

## Configuration

### API Settings

- **Model**: `gemini-1.5-flash` (fast, cost-effective)
- **Max Output Tokens**: 1000 (sufficient for 150-300 word entries)
- **Temperature**: 0.7 (balanced creativity and coherence)
- **Top K**: 40 (default, good for diverse outputs)
- **Top P**: 0.95 (default, nucleus sampling)

### Safety Settings

Use default safety settings (BLOCK_MEDIUM_AND_ABOVE) for:
- Harassment
- Hate speech
- Sexually explicit
- Dangerous content

This ensures diary entries are appropriate while allowing personal reflection.

## Performance Considerations

### Response Time
- Gemini 1.5 Flash: ~1-3 seconds typical response time
- Retry delays: Up to 30 seconds for network errors
- Total max time: ~40 seconds before fallback

### Token Usage
- Input: ~200-500 tokens (prompt + data)
- Output: ~200-400 tokens (diary entry)
- Total: ~400-900 tokens per request

### Cost Estimation
- Gemini 1.5 Flash: Free tier includes 15 requests per minute
- Paid tier: $0.075 per 1M input tokens, $0.30 per 1M output tokens
- Estimated cost: <$0.001 per diary entry

## Security Considerations

1. **API Key Storage**
   - Store in iOS Keychain with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`
   - Never log or expose API key
   - Clear from memory after use

2. **Data Privacy**
   - User data sent to Google's servers
   - No persistent storage on Google's side (per Gemini API terms)
   - Consider adding privacy notice in app

3. **Network Security**
   - All requests over HTTPS
   - Certificate pinning not required (Google's infrastructure)
   - Validate SSL certificates

4. **Error Messages**
   - Don't expose API key in error messages
   - Sanitize error logs
   - Provide user-friendly error descriptions

## Rollback Plan

If issues arise:
1. Keep Claude files in git history
2. Revert to previous commit
3. Restore Claude API key from backup
4. Update keychain to use Claude key

## Future Enhancements

1. **Model Selection**
   - Allow users to choose between Gemini models
   - Support Gemini 1.5 Pro for higher quality

2. **Streaming Responses**
   - Implement streaming for real-time generation
   - Show progress to user

3. **Caching**
   - Cache prompts for similar data patterns
   - Reduce API calls

4. **Multi-Provider Support**
   - Support both Claude and Gemini
   - Let users choose their preferred provider

5. **Advanced Prompting**
   - Few-shot examples
   - Style customization
   - Tone preferences
