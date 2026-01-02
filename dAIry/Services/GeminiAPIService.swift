import Foundation
import Photos
import HealthKit
import CoreLocation
import PassKit

// MARK: - Gemini API Service Protocol

/// Protocol defining the interface for Gemini API operations
protocol GeminiAPIServiceProtocol {
    /// Generates a diary entry from the provided daily data bundle
    /// - Parameter data: The daily data bundle containing all collected information
    /// - Returns: The generated diary entry narrative
    /// - Throws: GeminiAPIError if the operation fails
    func generateDairyEntry(from data: DailyDataBundle) async throws -> String
    
    /// Formats the daily data bundle into a prompt for Gemini
    /// - Parameter data: The daily data bundle to format
    /// - Returns: The formatted prompt string
    func formatPrompt(from data: DailyDataBundle) -> String
    
    /// Sets the API key for Gemini API authentication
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

// MARK: - Gemini API Service Implementation

/// Service for interacting with the Google Gemini API
class GeminiAPIService: GeminiAPIServiceProtocol {
    
    // MARK: - Properties
    
    /// Hardcoded Gemini API key for the application
    private static let geminiAPIKey = "AIzaSyAJRFiEnu4QMHPGwDG8-NX2HmJ7SK8DSdw"
    
    private let urlSession: URLSession
    private let keychainManager: KeychainManager
    private let jsonEncoder: JSONEncoder
    private let jsonDecoder: JSONDecoder
    
    // MARK: - Initialization
    
    /// Initializes the Gemini API service with optional dependencies for testing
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
        // Use the hardcoded API key
        let apiKey = Self.geminiAPIKey
        
        // Format prompt using formatPrompt(from:)
        let prompt = formatPrompt(from: data)
        
        // Create GeminiRequest with model, generation config, and content
        let content = GeminiContent(
            parts: [GeminiPart(text: prompt)],
            role: "user"
        )
        
        let generationConfig = GeminiAPIConfiguration.defaultGenerationConfig()
        let safetySettings = GeminiAPIConfiguration.defaultSafetySettings()
        
        let request = GeminiRequest(
            contents: [content],
            generationConfig: generationConfig,
            safetySettings: safetySettings
        )
        
        // Call makeAPICallWithRetry(request:apiKey:)
        let response = try await makeAPICallWithRetry(request: request, apiKey: apiKey)
        
        // Parse and validate response
        let diaryEntry = try parseAndValidateResponse(response)
        
        // Return generated diary entry text
        return diaryEntry
    }
    
    func formatPrompt(from data: DailyDataBundle) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .full
        dateFormatter.timeStyle = .none
        
        let dayOfWeek = Calendar.current.component(.weekday, from: data.date)
        let dayName = DateFormatter().weekdaySymbols[dayOfWeek - 1]
        
        var prompt = """
        You are writing a personal diary entry for \(dayName), \(dateFormatter.string(from: data.date)).
        
        Write as if reflecting on your day in a personal journal. Make it authentic and engaging.
        
        Here's what happened today:
        
        """
        
        // Add physical activity section with step count and activity summary
        if data.stepCount > 0 || data.activitySummary != nil {
            prompt += "🏃‍♂️ Physical Activity:\n"
            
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
        
        // Add location section with visit count and time spread analysis
        if !data.locations.isEmpty {
            prompt += "📍 Places & Movement:\n"
            let locationCount = data.locations.count
            
            if locationCount == 1 {
                prompt += "- Spent time at one main location\n"
            } else if locationCount <= 3 {
                prompt += "- Visited \(locationCount) different places\n"
            } else {
                prompt += "- Had an active day visiting \(locationCount) different locations\n"
            }
            
            // Add time-based context
            let timeSpread = getTimeSpreadDescription(for: data.locations)
            if !timeSpread.isEmpty {
                prompt += "- \(timeSpread)\n"
            }
            prompt += "\n"
        }
        
        // Add transaction section with purchase count and spending patterns
        if !data.transactions.isEmpty {
            prompt += "💳 Purchases & Spending:\n"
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
        
        // Add photo section when photo of the day exists
        if let _ = data.photoOfTheDay {
            prompt += "📸 Captured Moments:\n"
            prompt += "- Took a photo that stood out from the day\n"
            prompt += "- Something worth remembering and preserving\n\n"
        }
        
        // Clear instructions for Gemini optimized for its capabilities
        prompt += """
        
        Write a personal reflection (150-300 words) that:
        1. Opens with the day's overall feeling
        2. Weaves the data into a natural story
        3. Includes emotional reflection
        4. Captures the human experience
        5. Ends with a reflection
        
        Use first person, be conversational, and create an entry worth reading in a year.
        
        Avoid listing data points, generic language, or technical details.
        """
        
        return prompt
    }
    
    func setAPIKey(_ apiKey: String) throws {
        // No-op: API key is hardcoded, but keeping method for protocol compliance
        print("⚠️ API key is hardcoded in the app. setAPIKey() has no effect.")
    }
    
    func hasAPIKey() -> Bool {
        // Always return true since we have a hardcoded key
        return true
    }
    
    func generateDairyEntryWithFallback(from data: DailyDataBundle) async -> String {
        do {
            // Try generateDairyEntry(from:) first
            return try await generateDairyEntry(from: data)
        } catch {
            // Log errors for debugging
            print("⚠️ Gemini API call failed: \(error.localizedDescription)")
            if let geminiError = error as? GeminiAPIError {
                print("   Error details: \(geminiError.recoverySuggestion ?? "No recovery suggestion")")
            }
            
            // Catch errors and return fallback entry
            return generateFallbackEntry(from: data)
        }
    }
    
    // MARK: - Fallback Entry Generation
    
    /// Generates a simple fallback diary entry when the API is unavailable
    /// - Parameter data: The daily data bundle containing all collected information
    /// - Returns: A basic narrative diary entry created from available data
    private func generateFallbackEntry(from data: DailyDataBundle) -> String {
        // Format date using DateFormatter
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .full
        dateFormatter.timeStyle = .none
        
        let dayOfWeek = Calendar.current.component(.weekday, from: data.date)
        let dayName = DateFormatter().weekdaySymbols[dayOfWeek - 1]
        
        var entry = "\(dayName), \(dateFormatter.string(from: data.date))\n\n"
        
        // Build narrative from available data
        var narrativeParts: [String] = []
        
        // Include step count with categorization
        if data.stepCount > 0 {
            let stepCategory = categorizeStepCount(data.stepCount)
            narrativeParts.append("I walked \(data.formattedStepCount()) steps today, \(stepCategory).")
        }
        
        // Include location visit count
        if !data.locations.isEmpty {
            let locationCount = data.locations.count
            if locationCount == 1 {
                narrativeParts.append("I spent time at one main location.")
            } else if locationCount <= 3 {
                narrativeParts.append("I visited \(locationCount) different places.")
            } else {
                narrativeParts.append("I had an active day, visiting \(locationCount) different locations.")
            }
        }
        
        // Include transaction count
        if !data.transactions.isEmpty {
            let transactionCount = data.transactions.count
            if transactionCount == 1 {
                narrativeParts.append("I made one purchase using Apple Pay.")
            } else {
                narrativeParts.append("I made \(transactionCount) purchases using Apple Pay.")
            }
        }
        
        // Mention photo if available
        if data.photoOfTheDay != nil {
            narrativeParts.append("I captured a photo that stood out from the day.")
        }
        
        // Combine narrative parts
        if narrativeParts.isEmpty {
            entry += "Today was a quiet day with minimal recorded activity."
        } else {
            entry += narrativeParts.joined(separator: " ")
        }
        
        // Add note indicating offline generation
        entry += "\n\n(This entry was created offline)"
        
        return entry
    }
    
    // MARK: - Private API Methods
    
    /// Makes an API call to Gemini with retry logic and exponential backoff
    /// - Parameters:
    ///   - request: The Gemini request to send
    ///   - apiKey: The API key for authentication
    ///   - maxRetries: Maximum number of retry attempts (default: 3)
    /// - Returns: The Gemini response
    /// - Throws: GeminiAPIError for various failure cases
    private func makeAPICallWithRetry(request: GeminiRequest, apiKey: String, maxRetries: Int = 3) async throws -> GeminiResponse {
        var lastError: GeminiAPIError?
        
        for attempt in 0..<maxRetries {
            do {
                // Attempt the API call
                let response = try await makeAPICall(request: request, apiKey: apiKey)
                return response
            } catch let error as GeminiAPIError {
                lastError = error
                
                // Determine if we should retry based on error type
                let shouldRetry: Bool
                let delay: TimeInterval
                
                switch error {
                // Don't retry authentication, invalid API key, or request too large errors
                case .authenticationFailed, .invalidAPIKey, .requestTooLarge:
                    shouldRetry = false
                    delay = 0
                    
                // Retry rate limits with longer delays
                case .rateLimited:
                    shouldRetry = attempt < maxRetries - 1
                    delay = calculateRateLimitDelay(attempt: attempt)
                    
                // Retry network errors and server errors
                case .networkError, .serverError:
                    shouldRetry = attempt < maxRetries - 1
                    delay = calculateExponentialBackoffDelay(attempt: attempt)
                    
                // Don't retry other errors
                default:
                    shouldRetry = false
                    delay = 0
                }
                
                // If we shouldn't retry or this is the last attempt, throw the error
                if !shouldRetry || attempt == maxRetries - 1 {
                    throw error
                }
                
                // Wait before retrying
                if delay > 0 {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
        }
        
        // This should never be reached, but throw the last error if it somehow is
        throw lastError ?? GeminiAPIError.invalidResponse
    }
    
    /// Calculates exponential backoff delay for network errors
    /// - Parameter attempt: The current attempt number (0-indexed)
    /// - Returns: Delay in seconds with jitter applied
    private func calculateExponentialBackoffDelay(attempt: Int) -> TimeInterval {
        // Base delay: 1 second
        let baseDelay: TimeInterval = 1.0
        
        // Maximum delay: 30 seconds
        let maxDelay: TimeInterval = 30.0
        
        // Calculate exponential delay: 1s, 2s, 4s, 8s, etc.
        let exponentialDelay = baseDelay * pow(2.0, Double(attempt))
        
        // Cap at maximum delay
        let cappedDelay = min(exponentialDelay, maxDelay)
        
        // Add ±20% jitter
        let jitterRange = cappedDelay * 0.2
        let jitter = TimeInterval.random(in: -jitterRange...jitterRange)
        
        return max(0, cappedDelay + jitter)
    }
    
    /// Calculates delay for rate limit errors
    /// - Parameter attempt: The current attempt number (0-indexed)
    /// - Returns: Delay in seconds with jitter applied
    private func calculateRateLimitDelay(attempt: Int) -> TimeInterval {
        // Base delay: 5 seconds
        let baseDelay: TimeInterval = 5.0
        
        // Maximum delay: 120 seconds
        let maxDelay: TimeInterval = 120.0
        
        // Calculate exponential delay: 5s, 10s, 20s, 40s, etc.
        let exponentialDelay = baseDelay * pow(2.0, Double(attempt))
        
        // Cap at maximum delay
        let cappedDelay = min(exponentialDelay, maxDelay)
        
        // Add ±10% jitter
        let jitterRange = cappedDelay * 0.1
        let jitter = TimeInterval.random(in: -jitterRange...jitterRange)
        
        return max(0, cappedDelay + jitter)
    }
    
    /// Makes an API call to Gemini with the provided request
    /// - Parameters:
    ///   - request: The Gemini request to send
    ///   - apiKey: The API key for authentication
    /// - Returns: The Gemini response
    /// - Throws: GeminiAPIError for various failure cases
    private func makeAPICall(request: GeminiRequest, apiKey: String) async throws -> GeminiResponse {
        // Construct URL using GeminiAPIConfiguration
        let urlString = GeminiAPIConfiguration.endpoint(apiKey: apiKey)
        guard let url = URL(string: urlString) else {
            throw GeminiAPIError.invalidResponse
        }
        
        // Create URLRequest with POST method
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        
        // Set headers using GeminiAPIConfiguration
        let headers = GeminiAPIConfiguration.headers()
        for (key, value) in headers {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }
        
        // Encode request body to JSON
        do {
            let requestData = try jsonEncoder.encode(request)
            urlRequest.httpBody = requestData
        } catch {
            throw GeminiAPIError.decodingError(error)
        }
        
        // Make network request using URLSession
        let data: Data
        let response: URLResponse
        
        do {
            (data, response) = try await urlSession.data(for: urlRequest)
        } catch {
            throw GeminiAPIError.networkError(error)
        }
        
        // Handle HTTP status codes
        guard let httpResponse = response as? HTTPURLResponse else {
            throw GeminiAPIError.invalidResponse
        }
        
        switch httpResponse.statusCode {
        case 200...299:
            // Success - decode response JSON to GeminiResponse
            do {
                let geminiResponse = try jsonDecoder.decode(GeminiResponse.self, from: data)
                return geminiResponse
            } catch {
                throw GeminiAPIError.decodingError(error)
            }
            
        case 400:
            // Bad request
            throw GeminiAPIError.requestTooLarge
            
        case 401, 403:
            // Authentication failed
            throw GeminiAPIError.authenticationFailed
            
        case 429:
            // Rate limit exceeded
            throw GeminiAPIError.rateLimited
            
        case 500...599:
            // Server errors
            throw GeminiAPIError.serverError(httpResponse.statusCode)
            
        default:
            // Other unexpected status codes
            throw GeminiAPIError.invalidResponse
        }
    }
    
    // MARK: - Private Helper Methods for Prompt Engineering
    
    /// Categorizes step count into descriptive terms
    /// - Parameter steps: The number of steps taken
    /// - Returns: A descriptive category for the step count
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
    
    /// Provides context about spending patterns based on transaction count
    /// - Parameter transactionCount: The number of transactions
    /// - Returns: A descriptive pattern for the spending behavior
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
    /// - Parameter locations: Array of location data points
    /// - Returns: A description of how the locations are spread over time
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
    
    /// Parses and validates the Gemini API response
    /// - Parameter response: The Gemini response to parse
    /// - Returns: The validated and cleaned diary entry text
    /// - Throws: GeminiAPIError if parsing or validation fails
    private func parseAndValidateResponse(_ response: GeminiResponse) throws -> String {
        // Check if we have candidates
        guard !response.candidates.isEmpty else {
            throw GeminiAPIError.noContent
        }
        
        // Check for content blocking
        if let promptFeedback = response.promptFeedback,
           let blockReason = promptFeedback.blockReason {
            throw GeminiAPIError.contentBlocked(blockReason)
        }
        
        // Extract text from first candidate's content parts
        let firstCandidate = response.candidates[0]
        let parts = firstCandidate.content.parts
        
        guard !parts.isEmpty else {
            throw GeminiAPIError.noContent
        }
        
        // Concatenate all text parts
        let rawText = parts.map { $0.text }.joined(separator: "\n")
        
        guard !rawText.isEmpty else {
            throw GeminiAPIError.noContent
        }
        
        // Clean the response text
        let cleanedText = cleanResponseText(rawText)
        
        // Validate the content
        try validateResponseContent(cleanedText)
        
        return cleanedText
    }
    
    /// Validates that the response content meets quality standards
    /// - Parameter content: The content to validate
    /// - Throws: GeminiAPIError.validationFailed if validation fails
    private func validateResponseContent(_ content: String) throws {
        // Check minimum length (50 characters)
        guard content.count >= 50 else {
            throw GeminiAPIError.validationFailed("Content is too short (minimum 50 characters)")
        }
        
        // Check maximum length (2000 characters)
        guard content.count <= 2000 else {
            throw GeminiAPIError.validationFailed("Content is too long (maximum 2000 characters)")
        }
        
        // Verify presence of first-person pronouns (i, my, me, myself)
        let lowercasedContent = content.lowercased()
        let firstPersonPronouns = ["i ", " i ", "i'm", "i've", "i'd", "i'll", "my ", "me ", "myself"]
        let hasFirstPerson = firstPersonPronouns.contains { lowercasedContent.contains($0) }
        
        guard hasFirstPerson else {
            throw GeminiAPIError.validationFailed("Content must be written in first person")
        }
        
        // Ensure content is narrative, not just bullet points (< 30% bullets)
        let lines = content.components(separatedBy: .newlines)
        let bulletLines = lines.filter { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return trimmed.hasPrefix("•") || 
                   trimmed.hasPrefix("-") || 
                   trimmed.hasPrefix("*") ||
                   trimmed.hasPrefix("–") ||
                   trimmed.hasPrefix("—")
        }
        
        let bulletPercentage = lines.isEmpty ? 0.0 : Double(bulletLines.count) / Double(lines.count)
        
        guard bulletPercentage < 0.3 else {
            throw GeminiAPIError.validationFailed("Content is too list-like (must be narrative)")
        }
    }
    
    /// Cleans response text by removing markdown formatting and artifacts
    /// - Parameter text: The raw text to clean
    /// - Returns: The cleaned text
    private func cleanResponseText(_ text: String) -> String {
        var cleaned = text
        
        // Remove markdown bold formatting (** and __)
        cleaned = cleaned.replacingOccurrences(of: "**", with: "")
        cleaned = cleaned.replacingOccurrences(of: "__", with: "")
        
        // Remove common instruction artifacts
        let instructionPatterns = [
            "Here is a diary entry:",
            "Here's a diary entry:",
            "Diary entry:",
            "Personal reflection:",
            "Here is my reflection:",
            "Here's my reflection:"
        ]
        
        for pattern in instructionPatterns {
            // Case-insensitive removal
            if let range = cleaned.range(of: pattern, options: .caseInsensitive) {
                cleaned.removeSubrange(range)
            }
        }
        
        // Clean up extra whitespace and newlines
        // Replace multiple spaces with single space
        cleaned = cleaned.replacingOccurrences(of: "  +", with: " ", options: .regularExpression)
        
        // Replace multiple newlines with double newline (paragraph break)
        cleaned = cleaned.replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
        
        // Trim leading and trailing whitespace
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        
        return cleaned
    }
}
