import Foundation
import Photos
import HealthKit
import CoreLocation
import PassKit

// MARK: - Claude API Service Protocol

/// Protocol defining the interface for Claude API operations
protocol ClaudeAPIServiceProtocol {
    /// Generates a diary entry from the provided daily data bundle
    /// - Parameter data: The daily data bundle containing all collected information
    /// - Returns: The generated diary entry narrative
    /// - Throws: ClaudeAPIError if the operation fails
    func generateDairyEntry(from data: DailyDataBundle) async throws -> String
    
    /// Formats the daily data bundle into a prompt for Claude
    /// - Parameter data: The daily data bundle to format
    /// - Returns: The formatted prompt string
    func formatPrompt(from data: DailyDataBundle) -> String
    
    /// Sets the API key for Claude API authentication
    /// - Parameter apiKey: The API key to store securely
    /// - Throws: KeychainError if storing the key fails
    func setAPIKey(_ apiKey: String) throws
    
    /// Checks if an API key is available
    /// - Returns: True if an API key is stored, false otherwise
    func hasAPIKey() -> Bool
    
    /// Generates a diary entry with automatic fallback if API is unavailable
    /// - Parameter data: The daily data bundle containing all collected information
    /// - Returns: The generated diary entry narrative (either from API or fallback)
    func generateDairyEntryWithFallback(from data: DailyDataBundle) async -> String
}

// MARK: - Claude API Service Implementation

/// Service for interacting with the Anthropic Claude API
class ClaudeAPIService: ClaudeAPIServiceProtocol {
    
    // MARK: - Properties
    
    private let urlSession: URLSession
    private let keychainManager: KeychainManager
    private let jsonEncoder: JSONEncoder
    private let jsonDecoder: JSONDecoder
    
    // MARK: - Initialization
    
    /// Initializes the Claude API service with optional dependencies for testing
    /// - Parameters:
    ///   - urlSession: The URL session to use for network requests
    ///   - keychainManager: The keychain manager for secure storage
    init(urlSession: URLSession = .shared, keychainManager: KeychainManager = .shared) {
        self.urlSession = urlSession
        self.keychainManager = keychainManager
        
        self.jsonEncoder = JSONEncoder()
        self.jsonDecoder = JSONDecoder()
        
        // Configure JSON encoder/decoder
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSZ"
        jsonEncoder.dateEncodingStrategy = .formatted(dateFormatter)
        jsonDecoder.dateDecodingStrategy = .formatted(dateFormatter)
    }
    
    // MARK: - Public Methods
    
    func generateDairyEntry(from data: DailyDataBundle) async throws -> String {
        // Validate that we have an API key
        guard hasAPIKey() else {
            throw ClaudeAPIError.apiKeyNotFound
        }
        
        // Get the API key from keychain
        let apiKey: String
        do {
            apiKey = try keychainManager.getClaudeAPIKey()
        } catch {
            throw ClaudeAPIError.apiKeyNotFound
        }
        
        // Format the prompt
        let prompt = formatPrompt(from: data)
        
        // Create the request
        let claudeRequest = ClaudeRequest(
            model: ClaudeAPIConfiguration.defaultModel,
            maxTokens: ClaudeAPIConfiguration.defaultMaxTokens,
            messages: [ClaudeMessage(role: .user, content: prompt)]
        )
        
        // Make the API call with retry logic
        let response = try await makeAPICallWithRetry(request: claudeRequest, apiKey: apiKey)
        
        // Extract and validate the narrative from the response
        let narrative = try parseAndValidateResponse(response)
        
        return narrative
    }
    
    func formatPrompt(from data: DailyDataBundle) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .full
        dateFormatter.timeStyle = .none
        
        let dayOfWeek = Calendar.current.component(.weekday, from: data.date)
        let dayName = DateFormatter().weekdaySymbols[dayOfWeek - 1]
        
        var prompt = """
        Create a personal diary entry for \(dayName), \(dateFormatter.string(from: data.date)).
        
        Write as if I'm reflecting on my day in my personal journal. Make it authentic, thoughtful, and engaging. 
        Weave the data points into a natural narrative that captures both the facts and feelings of my day.
        
        Here's what happened in my day:
        
        """
        
        // Add activity and health information with context
        if data.stepCount > 0 || data.activitySummary != nil {
            prompt += "🏃‍♂️ **Physical Activity:**\n"
            
            if data.stepCount > 0 {
                let stepCategory = categorizeStepCount(data.stepCount)
                prompt += "- Walked \(data.formattedStepCount()) steps (\(stepCategory))\n"
            }
            
            if let activitySummary = data.activitySummary {
                let activeEnergyBurned = activitySummary.activeEnergyBurned.doubleValue(for: .kilocalorie())
                let exerciseTime = activitySummary.appleExerciseTime.doubleValue(for: .minute())
                
                if activeEnergyBurned > 0 {
                    prompt += "- Burned \(Int(activeEnergyBurned)) active calories\n"
                }
                
                if exerciseTime > 0 {
                    prompt += "- Exercised for \(Int(exerciseTime)) minutes\n"
                }
            }
            prompt += "\n"
        }
        
        // Add location information with better context
        if !data.locations.isEmpty {
            prompt += "📍 **Places & Movement:**\n"
            let locationCount = data.locations.count
            
            if locationCount == 1 {
                prompt += "- Spent time at one main location\n"
            } else if locationCount <= 3 {
                prompt += "- Visited \(locationCount) different places\n"
            } else {
                prompt += "- Had an active day visiting \(locationCount) different locations\n"
            }
            
            // Add time-based context if possible
            let timeSpread = getTimeSpreadDescription(for: data.locations)
            if !timeSpread.isEmpty {
                prompt += "- \(timeSpread)\n"
            }
            prompt += "\n"
        }
        
        // Add transaction information with spending context
        if !data.transactions.isEmpty {
            prompt += "💳 **Purchases & Spending:**\n"
            let transactionCount = data.transactions.count
            
            if transactionCount == 1 {
                prompt += "- Made one purchase using Apple Pay\n"
            } else {
                prompt += "- Made \(transactionCount) purchases using Apple Pay\n"
            }
            
            // Add spending pattern context
            let spendingPattern = categorizeSpendingPattern(transactionCount)
            prompt += "- \(spendingPattern)\n\n"
        }
        
        // Add photo information with emotional context
        if let _ = data.photoOfTheDay {
            prompt += "📸 **Captured Moments:**\n"
            prompt += "- Took a photo that stood out from the day\n"
            prompt += "- Something worth remembering and preserving\n\n"
        }
        
        // Enhanced instructions for better narrative generation
        prompt += """
        
        **Instructions for the diary entry:**
        
        Write a cohesive, personal reflection (150-300 words) that:
        
        1. **Opens with the day's overall feeling or theme** - Was it busy, peaceful, productive, challenging?
        2. **Weaves the data into a story** - Don't just list facts, but connect them meaningfully
        3. **Includes emotional reflection** - How did these activities make me feel? What did I think about?
        4. **Captures the human experience** - Focus on moments, thoughts, and personal insights
        5. **Ends with a reflection or looking forward** - What did I learn? How do I feel about tomorrow?
        
        **Tone Guidelines:**
        - Write in first person, present or past tense
        - Be authentic and conversational, like writing to a close friend
        - Include specific details that make the day feel real and personal
        - Balance factual information with emotional and reflective content
        - If data is limited, focus on what's available and fill in with thoughtful reflection
        
        **Avoid:**
        - Simply listing data points
        - Generic or template-like language
        - Overly formal or clinical tone
        - Mentioning specific coordinates or technical details
        
        Create an entry that I would genuinely want to read back in a year to remember this day.
        """
        
        return prompt
    }
    
    func setAPIKey(_ apiKey: String) throws {
        try keychainManager.storeClaudeAPIKey(apiKey)
    }
    
    func hasAPIKey() -> Bool {
        return keychainManager.hasClaudeAPIKey()
    }
    
    func generateDairyEntryWithFallback(from data: DailyDataBundle) async -> String {
        do {
            return try await generateDairyEntry(from: data)
        } catch {
            // Log the error for debugging (in a real app, you'd use proper logging)
            print("Claude API failed with error: \(error.localizedDescription)")
            
            // Return fallback entry
            return generateFallbackEntry(from: data)
        }
    }
    
    // MARK: - Private Helper Methods for Prompt Engineering
    
    /// Categorizes step count into descriptive terms
    private func categorizeStepCount(_ steps: Int) -> String {
        switch steps {
        case 0..<3000:
            return "a quieter day"
        case 3000..<6000:
            return "moderate activity"
        case 6000..<10000:
            return "good activity level"
        case 10000..<15000:
            return "very active day"
        default:
            return "extremely active day"
        }
    }
    
    /// Provides context about spending patterns
    private func categorizeSpendingPattern(_ transactionCount: Int) -> String {
        switch transactionCount {
        case 1:
            return "A single, intentional purchase"
        case 2...3:
            return "A few purchases throughout the day"
        case 4...6:
            return "Several transactions - quite a shopping day"
        default:
            return "Many purchases - a very busy spending day"
        }
    }
    
    /// Analyzes location data to provide time-based context
    private func getTimeSpreadDescription(for locations: [CLLocation]) -> String {
        guard locations.count > 1 else { return "" }
        
        let timestamps = locations.compactMap { $0.timestamp }
        guard let earliest = timestamps.min(),
              let latest = timestamps.max() else { return "" }
        
        let timeSpan = latest.timeIntervalSince(earliest)
        let hours = Int(timeSpan / 3600)
        
        if hours < 2 {
            return "Movement concentrated in a short time period"
        } else if hours < 6 {
            return "Activity spread over several hours"
        } else {
            return "Movement throughout most of the day"
        }
    }
    
    // MARK: - Response Parsing and Validation
    
    /// Parses and validates the Claude API response
    /// - Parameter response: The raw Claude API response
    /// - Returns: The validated diary entry text
    /// - Throws: ClaudeAPIError if the response is invalid
    private func parseAndValidateResponse(_ response: ClaudeResponse) throws -> String {
        // Extract text content
        guard let firstContent = response.content.first,
              firstContent.type == "text" else {
            throw ClaudeAPIError.noContent
        }
        
        let rawText = firstContent.text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Validate content quality
        try validateResponseContent(rawText)
        
        // Clean and format the response
        let cleanedText = cleanResponseText(rawText)
        
        return cleanedText
    }
    
    /// Validates that the response content meets quality standards
    /// - Parameter text: The response text to validate
    /// - Throws: ClaudeAPIError if validation fails
    private func validateResponseContent(_ text: String) throws {
        // Check minimum length
        guard text.count >= 50 else {
            throw ClaudeAPIError.invalidResponse
        }
        
        // Check maximum length (should be reasonable for a diary entry)
        guard text.count <= 2000 else {
            throw ClaudeAPIError.invalidResponse
        }
        
        // Check for basic diary entry characteristics
        let lowercaseText = text.lowercased()
        
        // Should contain some personal pronouns (indicating first person)
        let personalPronouns = ["i ", "my ", "me ", "myself"]
        let hasPersonalPronouns = personalPronouns.contains { lowercaseText.contains($0) }
        
        guard hasPersonalPronouns else {
            throw ClaudeAPIError.invalidResponse
        }
        
        // Should not be just a list of bullet points
        let bulletPointCount = text.components(separatedBy: "•").count - 1 +
                              text.components(separatedBy: "-").count - 1 +
                              text.components(separatedBy: "*").count - 1
        
        let wordCount = text.components(separatedBy: .whitespacesAndNewlines).count
        
        // If more than 30% of the content is bullet points, it's probably not a good narrative
        guard bulletPointCount < wordCount / 3 else {
            throw ClaudeAPIError.invalidResponse
        }
    }
    
    /// Cleans and formats the response text
    /// - Parameter text: The raw response text
    /// - Returns: The cleaned and formatted text
    private func cleanResponseText(_ text: String) -> String {
        var cleanedText = text
        
        // Remove any markdown formatting that might have slipped through
        cleanedText = cleanedText.replacingOccurrences(of: "**", with: "")
        cleanedText = cleanedText.replacingOccurrences(of: "__", with: "")
        
        // Remove any instruction artifacts
        let instructionPhrases = [
            "Here's your diary entry:",
            "Here is your diary entry:",
            "Diary entry:",
            "**Diary Entry:**",
            "**Instructions for the diary entry:**"
        ]
        
        for phrase in instructionPhrases {
            cleanedText = cleanedText.replacingOccurrences(of: phrase, with: "", options: .caseInsensitive)
        }
        
        // Clean up extra whitespace and newlines
        cleanedText = cleanedText.replacingOccurrences(of: "\n\n\n+", with: "\n\n", options: .regularExpression)
        cleanedText = cleanedText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        return cleanedText
    }
    
    // MARK: - Retry Logic and Error Handling
    
    /// Makes an API call with exponential backoff retry logic
    /// - Parameters:
    ///   - request: The Claude request to send
    ///   - apiKey: The API key for authentication
    ///   - maxRetries: Maximum number of retry attempts (default: 3)
    /// - Returns: The Claude response
    /// - Throws: ClaudeAPIError if all retries fail
    private func makeAPICallWithRetry(
        request: ClaudeRequest,
        apiKey: String,
        maxRetries: Int = 3
    ) async throws -> ClaudeResponse {
        var lastError: ClaudeAPIError?
        
        for attempt in 0...maxRetries {
            do {
                return try await makeAPICall(request: request, apiKey: apiKey)
            } catch let error as ClaudeAPIError {
                lastError = error
                
                // Don't retry for certain errors
                switch error {
                case .authenticationFailed, .invalidAPIKey, .requestTooLarge:
                    throw error
                case .rateLimited:
                    // For rate limiting, use longer delays
                    if attempt < maxRetries {
                        let delay = calculateRateLimitDelay(attempt: attempt)
                        try await Task.sleep(nanoseconds: delay)
                        continue
                    }
                case .networkError, .serverError, .invalidResponse, .decodingError:
                    // These errors can be retried
                    if attempt < maxRetries {
                        let delay = calculateExponentialBackoffDelay(attempt: attempt)
                        try await Task.sleep(nanoseconds: delay)
                        continue
                    }
                case .noContent, .apiKeyNotFound:
                    // These shouldn't be retried
                    throw error
                }
            } catch {
                // Handle unexpected errors
                lastError = .networkError(error)
                if attempt < maxRetries {
                    let delay = calculateExponentialBackoffDelay(attempt: attempt)
                    try await Task.sleep(nanoseconds: delay)
                    continue
                }
            }
        }
        
        // If we get here, all retries failed
        throw lastError ?? ClaudeAPIError.networkError(NSError(domain: "UnknownError", code: 0))
    }
    
    /// Calculates exponential backoff delay for general retries
    /// - Parameter attempt: The current attempt number (0-based)
    /// - Returns: Delay in nanoseconds
    private func calculateExponentialBackoffDelay(attempt: Int) -> UInt64 {
        let baseDelay: Double = 1.0 // 1 second base delay
        let maxDelay: Double = 30.0 // Maximum 30 seconds
        
        let delay = min(baseDelay * pow(2.0, Double(attempt)), maxDelay)
        
        // Add jitter to prevent thundering herd
        let jitter = Double.random(in: 0.8...1.2)
        
        return UInt64(delay * jitter * 1_000_000_000) // Convert to nanoseconds
    }
    
    /// Calculates delay for rate limit retries (longer delays)
    /// - Parameter attempt: The current attempt number (0-based)
    /// - Returns: Delay in nanoseconds
    private func calculateRateLimitDelay(attempt: Int) -> UInt64 {
        let baseDelay: Double = 5.0 // 5 second base delay for rate limits
        let maxDelay: Double = 120.0 // Maximum 2 minutes
        
        let delay = min(baseDelay * pow(2.0, Double(attempt)), maxDelay)
        
        // Add jitter
        let jitter = Double.random(in: 0.9...1.1)
        
        return UInt64(delay * jitter * 1_000_000_000) // Convert to nanoseconds
    }
    
    /// Generates a fallback diary entry when API is unavailable
    /// - Parameter data: The daily data bundle
    /// - Returns: A fallback diary entry
    private func generateFallbackEntry(from data: DailyDataBundle) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .full
        dateFormatter.timeStyle = .none
        
        var fallbackEntry = "Today, \(dateFormatter.string(from: data.date)), "
        
        // Create a simple narrative based on available data
        var activities: [String] = []
        
        if data.stepCount > 0 {
            if data.stepCount < 5000 {
                activities.append("had a quieter day with \(data.formattedStepCount()) steps")
            } else if data.stepCount < 10000 {
                activities.append("stayed moderately active with \(data.formattedStepCount()) steps")
            } else {
                activities.append("had an active day, walking \(data.formattedStepCount()) steps")
            }
        }
        
        if !data.locations.isEmpty {
            if data.locations.count == 1 {
                activities.append("spent time in one main location")
            } else {
                activities.append("visited \(data.locations.count) different places")
            }
        }
        
        if !data.transactions.isEmpty {
            if data.transactions.count == 1 {
                activities.append("made a purchase")
            } else {
                activities.append("made \(data.transactions.count) purchases")
            }
        }
        
        if data.photoOfTheDay != nil {
            activities.append("captured a meaningful moment in a photo")
        }
        
        if activities.isEmpty {
            fallbackEntry += "was a day of rest and reflection. Sometimes the quietest days are just as important as the busiest ones."
        } else {
            fallbackEntry += activities.joined(separator: ", and ")
            fallbackEntry += ". While I don't have all the details right now, these moments made up the fabric of my day."
        }
        
        fallbackEntry += "\n\nNote: This entry was created offline. A more detailed reflection will be available when connectivity is restored."
        
        return fallbackEntry
    }
    
    // MARK: - Private Methods
    
    /// Makes the actual API call to Claude
    /// - Parameters:
    ///   - request: The Claude request to send
    ///   - apiKey: The API key for authentication
    /// - Returns: The Claude response
    /// - Throws: ClaudeAPIError if the request fails
    private func makeAPICall(request: ClaudeRequest, apiKey: String) async throws -> ClaudeResponse {
        // Create URL
        guard let url = URL(string: ClaudeAPIConfiguration.baseURL) else {
            throw ClaudeAPIError.invalidResponse
        }
        
        // Create URL request
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        
        // Set headers
        let headers = ClaudeAPIConfiguration.headers(apiKey: apiKey)
        for (key, value) in headers {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }
        
        // Encode request body
        do {
            urlRequest.httpBody = try jsonEncoder.encode(request)
        } catch {
            throw ClaudeAPIError.decodingError(error)
        }
        
        // Make the request
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await urlSession.data(for: urlRequest)
        } catch {
            throw ClaudeAPIError.networkError(error)
        }
        
        // Check HTTP response
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClaudeAPIError.invalidResponse
        }
        
        // Handle different HTTP status codes with detailed error information
        switch httpResponse.statusCode {
        case 200...299:
            break // Success
        case 400:
            // Bad request - could be invalid API key format or malformed request
            throw ClaudeAPIError.invalidAPIKey
        case 401:
            // Unauthorized - invalid API key
            throw ClaudeAPIError.authenticationFailed
        case 403:
            // Forbidden - API key doesn't have permission
            throw ClaudeAPIError.authenticationFailed
        case 413:
            // Request too large
            throw ClaudeAPIError.requestTooLarge
        case 429:
            // Rate limited - extract retry-after header if available
            throw ClaudeAPIError.rateLimited
        case 500...599:
            // Server errors - these can be retried
            throw ClaudeAPIError.serverError(httpResponse.statusCode)
        default:
            // Other client errors - don't retry
            if httpResponse.statusCode >= 400 && httpResponse.statusCode < 500 {
                throw ClaudeAPIError.invalidResponse
            } else {
                throw ClaudeAPIError.serverError(httpResponse.statusCode)
            }
        }
        
        // Decode response
        do {
            let claudeResponse = try jsonDecoder.decode(ClaudeResponse.self, from: data)
            return claudeResponse
        } catch {
            throw ClaudeAPIError.decodingError(error)
        }
    }
}

// MARK: - Mock Implementation for Testing

#if DEBUG
/// Mock implementation of Claude API service for testing
class MockClaudeAPIService: ClaudeAPIServiceProtocol {
    
    var shouldFail = false
    var mockResponse = "This is a mock diary entry generated for testing purposes."
    var hasStoredAPIKey = false
    
    func generateDairyEntry(from data: DailyDataBundle) async throws -> String {
        if shouldFail {
            throw ClaudeAPIError.networkError(NSError(domain: "MockError", code: 0))
        }
        
        // Simulate network delay
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        return mockResponse
    }
    
    func formatPrompt(from data: DailyDataBundle) -> String {
        return "Mock prompt for \(data.formattedDate())"
    }
    
    func setAPIKey(_ apiKey: String) throws {
        hasStoredAPIKey = !apiKey.isEmpty
    }
    
    func hasAPIKey() -> Bool {
        return hasStoredAPIKey
    }
    
    func generateDairyEntryWithFallback(from data: DailyDataBundle) async -> String {
        if shouldFail {
            return "Mock fallback entry for \(data.formattedDate())"
        }
        
        do {
            return try await generateDairyEntry(from: data)
        } catch {
            return "Mock fallback entry for \(data.formattedDate())"
        }
    }
}
#endif