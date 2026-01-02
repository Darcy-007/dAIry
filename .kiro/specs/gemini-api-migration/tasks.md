# Implementation Plan

- [x] 1. Create Gemini API models and configuration
  - Create `GeminiAPIModels.swift` file with all request/response structures
  - Implement `GeminiRequest`, `GeminiContent`, `GeminiPart`, and `GeminiGenerationConfig` models
  - Implement `GeminiResponse`, `GeminiCandidate`, and related response models
  - Implement `GeminiAPIError` enum with all error cases and descriptions
  - Implement `GeminiAPIConfiguration` struct with endpoint, model, and parameter defaults
  - Ensure all models conform to `Codable` with proper `CodingKeys` for snake_case conversion
  - _Requirements: 1.3, 1.4, 3.1, 3.2, 3.3, 3.4, 3.5, 6.1, 6.2, 6.3, 6.4, 6.5, 6.6_

- [x] 2. Update KeychainManager for Gemini API key storage
  - Add `geminiAPIKeyAccount` constant to `Constants` struct
  - Implement `storeGeminiAPIKey(_:)` method
  - Implement `getGeminiAPIKey()` method
  - Implement `removeGeminiAPIKey()` method
  - Implement `hasGeminiAPIKey()` method
  - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_

- [x] 3. Create GeminiAPIService protocol and main implementation
  - Define `GeminiAPIServiceProtocol` with all required methods
  - Create `GeminiAPIService` class implementing the protocol
  - Add properties for `urlSession`, `keychainManager`, `jsonEncoder`, and `jsonDecoder`
  - Implement initializer with dependency injection support
  - Configure JSON encoder/decoder with appropriate date formatting
  - _Requirements: 1.1, 8.1, 8.2, 8.3, 8.4, 8.5_

- [x] 4. Implement prompt formatting for Gemini
  - Implement `formatPrompt(from:)` method
  - Format date and day of week information
  - Add physical activity section with step count and activity summary
  - Add location section with visit count and time spread analysis
  - Add transaction section with purchase count and spending patterns
  - Add photo section when photo of the day exists
  - Include clear instructions for Gemini optimized for its capabilities
  - Implement helper methods: `categorizeStepCount(_:)`, `categorizeSpendingPattern(_:)`, `getTimeSpreadDescription(for:)`
  - _Requirements: 1.1, 4.1, 4.2, 4.3, 4.4, 4.5_

- [x] 5. Implement API key management methods
  - Implement `setAPIKey(_:)` method using KeychainManager
  - Implement `hasAPIKey()` method checking keychain
  - Handle keychain errors appropriately
  - _Requirements: 2.1, 2.2, 2.3_

- [x] 6. Implement core API call functionality
  - Implement `makeAPICall(request:apiKey:)` private method
  - Construct URL using `GeminiAPIConfiguration.endpoint(model:apiKey:)`
  - Create URLRequest with POST method
  - Set headers using `GeminiAPIConfiguration.headers()`
  - Encode request body to JSON
  - Make network request using URLSession
  - Handle HTTP status codes (200-299 success, 400 bad request, 401/403 auth, 429 rate limit, 500+ server errors)
  - Decode response JSON to `GeminiResponse`
  - Throw appropriate `GeminiAPIError` for each failure case
  - _Requirements: 1.2, 1.3, 1.4, 5.3_

- [x] 7. Implement retry logic with exponential backoff
  - Implement `makeAPICallWithRetry(request:apiKey:maxRetries:)` method
  - Add retry loop with max 3 attempts
  - Implement `calculateExponentialBackoffDelay(attempt:)` for network errors (1s base, 30s max, ±20% jitter)
  - Implement `calculateRateLimitDelay(attempt:)` for rate limits (5s base, 120s max, ±10% jitter)
  - Don't retry authentication, invalid API key, or request too large errors
  - Retry network errors, server errors, and rate limits
  - Use `Task.sleep(nanoseconds:)` for delays
  - _Requirements: 5.1, 5.2, 5.4, 5.5_

- [x] 8. Implement response parsing and validation
  - Implement `parseAndValidateResponse(_:)` method
  - Extract text from first candidate's content parts
  - Implement `validateResponseContent(_:)` method
  - Check minimum length (50 characters)
  - Check maximum length (2000 characters)
  - Verify presence of first-person pronouns (i, my, me, myself)
  - Ensure content is narrative, not just bullet points (< 30% bullets)
  - Implement `cleanResponseText(_:)` method
  - Remove markdown formatting (**, __)
  - Remove instruction artifacts
  - Clean up extra whitespace and newlines
  - _Requirements: 1.5, 7.1, 7.2, 7.3, 7.4, 7.5_

- [x] 9. Implement main diary entry generation method
  - Implement `generateDairyEntry(from:)` method
  - Validate API key exists using `hasAPIKey()`
  - Retrieve API key from keychain
  - Format prompt using `formatPrompt(from:)`
  - Create `GeminiRequest` with model, generation config, and content
  - Call `makeAPICallWithRetry(request:apiKey:)`
  - Parse and validate response
  - Return generated diary entry text
  - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5_

- [x] 10. Implement fallback entry generation
  - Implement `generateFallbackEntry(from:)` private method
  - Format date using DateFormatter
  - Build narrative from available data (steps, locations, transactions, photos)
  - Categorize step count (quiet, moderate, active, very active, extremely active)
  - Include location visit count
  - Include transaction count
  - Mention photo if available
  - Add note indicating offline generation
  - Implement `generateDairyEntryWithFallback(from:)` method
  - Try `generateDairyEntry(from:)` first
  - Catch errors and return fallback entry
  - Log errors for debugging
  - _Requirements: 5.5, 10.1, 10.2, 10.3, 10.4, 10.5_

- [ ] 11. Implement mock service for testing
  - Create `MockGeminiAPIService` class in DEBUG configuration
  - Implement `GeminiAPIServiceProtocol`
  - Add configurable properties: `shouldFail`, `mockResponse`, `hasStoredAPIKey`, `callCount`
  - Implement all protocol methods with mock behavior
  - Simulate network delay with `Task.sleep`
  - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5_

- [ ]* 12. Write unit tests for GeminiAPIService
  - Test prompt formatting with various data combinations (empty, partial, full)
  - Test API key storage and retrieval
  - Test request construction
  - Test response parsing with valid responses
  - Test error handling for each error type
  - Test retry logic with mock failures
  - Test fallback entry generation
  - Test validation logic (length, pronouns, bullet points)
  - _Requirements: All requirements_

- [x] 13. Update DataCollectionManager to use GeminiAPIService
  - Replace `ClaudeAPIService` import with `GeminiAPIService`
  - Update property declaration from `ClaudeAPIServiceProtocol` to `GeminiAPIServiceProtocol`
  - Update initialization to use `GeminiAPIService()` instead of `ClaudeAPIService()`
  - Verify all method calls remain compatible
  - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

- [x] 14. Update UI for Gemini API key input
  - Update `SettingsView` or `OnboardingView` to reference Gemini instead of Claude
  - Update text labels from "Claude API Key" to "Gemini API Key"
  - Update placeholder text with Gemini API key format
  - Update help text or links to point to Gemini API documentation
  - Ensure API key validation still works
  - _Requirements: 2.1, 2.2_

- [ ] 15. Keep Claude implementation for future use
  - Keep `ClaudeAPIService.swift` file (no changes needed)
  - Keep `ClaudeAPIModels.swift` file (no changes needed)
  - Keep Claude-specific methods in KeychainManager for potential future use
  - Verify Claude code is not actively used but remains available
  - _Requirements: All requirements (maintaining flexibility)_

- [ ]* 16. Perform integration testing with real API
  - Test successful diary entry generation with real Gemini API key
  - Test with minimal data (only date)
  - Test with partial data (steps only, locations only, etc.)
  - Test with full data (all fields populated)
  - Test error scenarios (invalid key, rate limit if possible)
  - Test fallback behavior by simulating network failure
  - Verify diary entry quality meets standards
  - _Requirements: All requirements_
