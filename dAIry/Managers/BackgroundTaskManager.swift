import Foundation
import BackgroundTasks
import UserNotifications
import UIKit

/// BackgroundTaskManager handles scheduled background processing for daily diary generation
/// Implements BGAppRefreshTask for daily 11 PM execution with proper lifecycle management
class BackgroundTaskManager {
    
    // MARK: - Properties
    
    private let dataCollectionManager: DataCollectionManager
    private let claudeAPIService: ClaudeAPIServiceProtocol
    private let entryStorageManager: EntryStorageManagerProtocol
    private let notificationManager: NotificationManager
    
    /// Background task identifier for diary generation
    static let backgroundTaskIdentifier = "com.dairy.background-diary-generation"
    
    /// Scheduled time for daily diary generation (11 PM)
    private let scheduledHour = 23 // 11 PM in 24-hour format
    
    /// Maximum background execution time (iOS allows up to 30 seconds for BGAppRefreshTask)
    private let maxBackgroundExecutionTime: TimeInterval = 25.0
    
    /// Retry configuration for failed background tasks
    private let maxRetryAttempts = 3
    private let retryDelayHours = 2
    
    /// UserDefaults keys for tracking retry attempts and failures
    private let retryCountKey = "BackgroundTaskRetryCount"
    private let lastFailureKey = "BackgroundTaskLastFailure"
    private let consecutiveFailuresKey = "BackgroundTaskConsecutiveFailures"
    
    // MARK: - Initialization
    
    /// Initializes the BackgroundTaskManager with required dependencies
    /// - Parameters:
    ///   - dataCollectionManager: Manager for collecting daily data
    ///   - claudeAPIService: Service for AI processing
    ///   - entryStorageManager: Manager for storing diary entries
    ///   - notificationManager: Manager for sending notifications
    init(
        dataCollectionManager: DataCollectionManager = DataCollectionManager(),
        claudeAPIService: ClaudeAPIServiceProtocol = ClaudeAPIService(),
        entryStorageManager: EntryStorageManagerProtocol = EntryStorageManager(),
        notificationManager: NotificationManager = NotificationManager()
    ) {
        self.dataCollectionManager = dataCollectionManager
        self.claudeAPIService = claudeAPIService
        self.entryStorageManager = entryStorageManager
        self.notificationManager = notificationManager
    }
}

// MARK: - Public Methods

extension BackgroundTaskManager {
    
    /// Registers the background task handler and schedules the next execution
    /// Should be called during app launch
    func setupBackgroundProcessing() {
        registerBackgroundTaskHandler()
        scheduleNextBackgroundTask()
    }
    
    /// Schedules the next background task for diary generation
    /// Called after successful completion or when the app becomes active
    func scheduleNextBackgroundTask() {
        let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTaskIdentifier)
        
        // Calculate next 11 PM
        let nextExecutionDate = calculateNext11PM()
        request.earliestBeginDate = nextExecutionDate
        
        do {
            try BGTaskScheduler.shared.submit(request)
            print("Background task scheduled for: \(nextExecutionDate)")
        } catch {
            print("Failed to schedule background task: \(error)")
            handleBackgroundTaskSchedulingError(error)
        }
    }
    
    /// Manually triggers diary generation (for testing or user-initiated generation)
    /// - Parameter date: The date to generate diary for (defaults to today)
    /// - Returns: True if generation was successful, false otherwise
    @discardableResult
    func manuallyGenerateDiary(for date: Date = Date()) async -> Bool {
        print("Manually generating diary for \(date)")
        
        do {
            let success = try await performDiaryGeneration(for: date, isBackgroundTask: false)
            
            if success {
                print("Manual diary generation completed successfully")
            } else {
                print("Manual diary generation completed with partial success")
            }
            
            return success
        } catch {
            print("Manual diary generation failed: \(error)")
            return false
        }
    }
    
    /// Cancels any pending background tasks
    /// Useful when the user disables background processing
    func cancelBackgroundTasks() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.backgroundTaskIdentifier)
        print("Background tasks cancelled")
    }
    

    
    /// Checks if background app refresh is available
    /// - Returns: True if background app refresh is available, false otherwise
    func isBackgroundRefreshAvailable() -> Bool {
        // For now, assume it's available - this can be enhanced later with proper status checking
        return true
    }
    
    /// Handles app becoming active - checks for failed background tasks and retries if needed
    func handleAppBecameActive() async {
        await checkAndRetryFailedTasks()
    }
    
    /// Gets background processing statistics for debugging/monitoring
    /// - Returns: Dictionary containing retry counts and failure information
    func getBackgroundProcessingStats() -> [String: Any] {
        let retryCount = UserDefaults.standard.integer(forKey: retryCountKey)
        let consecutiveFailures = UserDefaults.standard.integer(forKey: consecutiveFailuresKey)
        let lastFailure = UserDefaults.standard.object(forKey: lastFailureKey) as? Date
        
        var stats: [String: Any] = [
            "retryCount": retryCount,
            "consecutiveFailures": consecutiveFailures
        ]
        
        if let lastFailure = lastFailure {
            stats["lastFailure"] = lastFailure
        }
        
        return stats
    }
    
    /// Resets retry counters (useful after successful manual generation)
    func resetRetryCounters() {
        UserDefaults.standard.removeObject(forKey: retryCountKey)
        UserDefaults.standard.removeObject(forKey: consecutiveFailuresKey)
        UserDefaults.standard.removeObject(forKey: lastFailureKey)
        print("Background task retry counters reset")
    }
}

// MARK: - Private Background Task Management

private extension BackgroundTaskManager {
    
    /// Registers the background task handler with the system
    func registerBackgroundTaskHandler() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: Self.backgroundTaskIdentifier,
            using: nil
        ) { [weak self] task in
            guard let self = self else {
                task.setTaskCompleted(success: false)
                return
            }
            
            self.handleBackgroundTask(task as! BGAppRefreshTask)
        }
    }
    
    /// Handles the execution of a background task
    /// - Parameter task: The background task to execute
    func handleBackgroundTask(_ task: BGAppRefreshTask) {
        print("Background task started at: \(Date())")
        
        // Check iOS background execution limitations
        guard isBackgroundRefreshAvailable() else {
            print("Background app refresh not available")
            recordBackgroundTaskFailure(BackgroundTaskError.backgroundRefreshDisabled)
            task.setTaskCompleted(success: false)
            return
        }
        
        // Schedule the next task immediately to ensure continuity
        scheduleNextBackgroundTask()
        
        // Set up task completion handling
        var isCompleted = false
        let startTime = Date()
        
        task.expirationHandler = {
            print("Background task expired after \(Date().timeIntervalSince(startTime)) seconds")
            if !isCompleted {
                isCompleted = true
                self.recordBackgroundTaskFailure(BackgroundTaskError.backgroundTaskExpired)
                task.setTaskCompleted(success: false)
            }
        }
        
        // Create a timeout task to ensure we don't exceed background execution limits
        let timeoutTask = Task {
            try await Task.sleep(nanoseconds: UInt64(maxBackgroundExecutionTime * 1_000_000_000))
            if !isCompleted {
                print("Background task timed out after \(maxBackgroundExecutionTime) seconds")
                isCompleted = true
                self.recordBackgroundTaskFailure(BackgroundTaskError.backgroundTaskExpired)
                task.setTaskCompleted(success: false)
            }
        }
        
        // Perform the diary generation with enhanced error handling
        Task {
            defer {
                timeoutTask.cancel()
            }
            
            do {
                let success = try await performDiaryGenerationWithRetry(for: Date(), isBackgroundTask: true)
                
                if !isCompleted {
                    isCompleted = true
                    
                    if success {
                        // Reset failure counters on success
                        resetRetryCounters()
                        print("Background task completed successfully")
                    }
                    
                    task.setTaskCompleted(success: success)
                }
            } catch {
                print("Background task failed: \(error)")
                
                if !isCompleted {
                    isCompleted = true
                    recordBackgroundTaskFailure(error)
                    task.setTaskCompleted(success: false)
                }
                
                // Handle background processing errors with retry logic
                await handleBackgroundProcessingError(error)
            }
        }
    }
    
    /// Calculates the next 11 PM occurrence
    /// - Returns: The date and time of the next 11 PM
    func calculateNext11PM() -> Date {
        let calendar = Calendar.current
        let now = Date()
        
        // Get today at 11 PM
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = scheduledHour
        components.minute = 0
        components.second = 0
        
        guard let todayAt11PM = calendar.date(from: components) else {
            // Fallback: add 24 hours to current time
            return calendar.date(byAdding: .hour, value: 24, to: now) ?? now
        }
        
        // If it's already past 11 PM today, schedule for tomorrow
        if now >= todayAt11PM {
            return calendar.date(byAdding: .day, value: 1, to: todayAt11PM) ?? todayAt11PM
        } else {
            return todayAt11PM
        }
    }
}

// MARK: - Retry Logic and Failure Tracking

private extension BackgroundTaskManager {
    
    /// Checks for failed background tasks and retries if appropriate
    func checkAndRetryFailedTasks() async {
        let retryCount = UserDefaults.standard.integer(forKey: retryCountKey)
        let consecutiveFailures = UserDefaults.standard.integer(forKey: consecutiveFailuresKey)
        
        // Don't retry if we've exceeded max attempts or have too many consecutive failures
        guard retryCount < maxRetryAttempts && consecutiveFailures < 5 else {
            print("Max retry attempts reached or too many consecutive failures")
            return
        }
        
        // Check if we should retry based on last failure time
        if let lastFailure = UserDefaults.standard.object(forKey: lastFailureKey) as? Date {
            let timeSinceFailure = Date().timeIntervalSince(lastFailure)
            let retryDelaySeconds = TimeInterval(retryDelayHours * 3600)
            
            guard timeSinceFailure >= retryDelaySeconds else {
                print("Not enough time passed since last failure for retry")
                return
            }
        }
        
        // Check if we need to generate an entry for today
        let today = Date()
        if let _ = try? await entryStorageManager.fetchEntry(for: today) {
            print("Entry already exists for today, no retry needed")
            return
        }
        
        print("Retrying failed background task (attempt \(retryCount + 1))")
        
        // Increment retry count
        UserDefaults.standard.set(retryCount + 1, forKey: retryCountKey)
        
        // Attempt manual generation
        let success = await manuallyGenerateDiary(for: today)
        
        if success {
            resetRetryCounters()
            await sendRetrySuccessNotification()
        } else {
            recordBackgroundTaskFailure(BackgroundTaskError.retryFailed)
        }
    }
    
    /// Records a background task failure for tracking and retry logic
    /// - Parameter error: The error that caused the failure
    func recordBackgroundTaskFailure(_ error: Error) {
        let consecutiveFailures = UserDefaults.standard.integer(forKey: consecutiveFailuresKey)
        UserDefaults.standard.set(consecutiveFailures + 1, forKey: consecutiveFailuresKey)
        UserDefaults.standard.set(Date(), forKey: lastFailureKey)
        
        print("Background task failure recorded: \(error.localizedDescription)")
        
        // Schedule retry if appropriate
        if consecutiveFailures < 3 {
            scheduleRetryTask()
        }
    }
    
    /// Schedules a retry task for failed background processing
    func scheduleRetryTask() {
        let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTaskIdentifier)
        
        // Schedule retry in 2 hours
        let retryDate = Calendar.current.date(byAdding: .hour, value: retryDelayHours, to: Date()) ?? Date()
        request.earliestBeginDate = retryDate
        
        do {
            try BGTaskScheduler.shared.submit(request)
            print("Retry task scheduled for: \(retryDate)")
        } catch {
            print("Failed to schedule retry task: \(error)")
        }
    }
    
    /// Sends a notification when a retry succeeds
    func sendRetrySuccessNotification() async {
        await notificationManager.sendRetrySuccessNotification()
    }
}

// MARK: - Diary Generation Logic

private extension BackgroundTaskManager {
    
    /// Performs diary generation with built-in retry logic for transient failures
    /// - Parameters:
    ///   - date: The date to generate diary for
    ///   - isBackgroundTask: Whether this is running as a background task
    /// - Returns: True if generation was completely successful, false if partial success
    /// - Throws: BackgroundTaskError if generation fails completely after retries
    func performDiaryGenerationWithRetry(for date: Date, isBackgroundTask: Bool) async throws -> Bool {
        var lastError: Error?
        let maxInternalRetries = isBackgroundTask ? 2 : 1 // More retries for background tasks
        
        for attempt in 0..<maxInternalRetries {
            do {
                return try await performDiaryGeneration(for: date, isBackgroundTask: isBackgroundTask)
            } catch let error as BackgroundTaskError {
                lastError = error
                
                // Don't retry certain errors
                switch error {
                case .insufficientData, .backgroundTaskExpired, .backgroundRefreshDisabled:
                    throw error
                case .aiGenerationFailed, .storageFailed, .networkError, .retryFailed:
                    // These can be retried
                    if attempt < maxInternalRetries - 1 {
                        let delay = calculateRetryDelay(attempt: attempt)
                        print("Retrying diary generation in \(delay) seconds (attempt \(attempt + 1))")
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                        continue
                    }
                }
            } catch {
                lastError = error
                if attempt < maxInternalRetries - 1 {
                    let delay = calculateRetryDelay(attempt: attempt)
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    continue
                }
            }
        }
        
        throw lastError ?? BackgroundTaskError.retryFailed
    }
    
    /// Calculates retry delay with exponential backoff
    /// - Parameter attempt: The current attempt number (0-based)
    /// - Returns: Delay in seconds
    func calculateRetryDelay(attempt: Int) -> TimeInterval {
        let baseDelay: TimeInterval = 2.0
        let maxDelay: TimeInterval = 10.0
        
        let delay = min(baseDelay * pow(2.0, Double(attempt)), maxDelay)
        
        // Add jitter to prevent synchronized retries
        let jitter = Double.random(in: 0.8...1.2)
        
        return delay * jitter
    }
    
    /// Performs the complete diary generation process
    /// - Parameters:
    ///   - date: The date to generate diary for
    ///   - isBackgroundTask: Whether this is running as a background task
    /// - Returns: True if generation was completely successful, false if partial success
    /// - Throws: BackgroundTaskError if generation fails completely
    func performDiaryGeneration(for date: Date, isBackgroundTask: Bool) async throws -> Bool {
        let startTime = Date()
        print("Starting diary generation for \(date)")
        
        // Step 1: Check if entry already exists for this date
        if (try? await entryStorageManager.fetchEntry(for: date)) != nil {
            print("Diary entry already exists for \(date), skipping generation")
            return true
        }
        
        // Step 2: Collect daily data
        print("Collecting daily data...")
        let dataBundle = await dataCollectionManager.collectDailyData(for: date)
        
        // Step 3: Validate collected data
        let validationResult = dataCollectionManager.validateDataBundle(dataBundle)
        
        guard validationResult.canProceed else {
            print("Data validation failed: \(validationResult.summary)")
            throw BackgroundTaskError.insufficientData(validationResult.issues)
        }
        
        if !validationResult.warnings.isEmpty {
            print("Data validation warnings: \(validationResult.warnings.joined(separator: ", "))")
        }
        
        // Step 4: Generate narrative using Claude API
        print("Generating narrative with AI...")
        let narrative: String
        
        do {
            narrative = try await claudeAPIService.generateDairyEntry(from: dataBundle)
            print("AI narrative generated successfully")
        } catch {
            print("AI generation failed, using fallback: \(error)")
            
            // Use fallback narrative generation
            narrative = await claudeAPIService.generateDairyEntryWithFallback(from: dataBundle)
            
            // This is partial success - we have an entry but not AI-generated
            if isBackgroundTask {
                await handleBackgroundProcessingError(BackgroundTaskError.aiGenerationFailed(error))
            }
        }
        
        // Step 5: Create and save diary entry
        print("Saving diary entry...")
        let diaryEntry = createDiaryEntry(from: dataBundle, narrative: narrative)
        
        do {
            try await entryStorageManager.saveEntry(diaryEntry)
            print("Diary entry saved successfully")
        } catch {
            print("Failed to save diary entry: \(error)")
            throw BackgroundTaskError.storageFailed(error)
        }
        
        // Step 6: Send notification (only for background tasks)
        if isBackgroundTask {
            await sendCompletionNotification(for: diaryEntry, dataQuality: dataBundle.assessDataQuality())
        }
        
        let executionTime = Date().timeIntervalSince(startTime)
        print("Diary generation completed in \(String(format: "%.2f", executionTime)) seconds")
        
        return true
    }
    
    /// Creates a DairyEntry object from the data bundle and narrative
    /// - Parameters:
    ///   - dataBundle: The collected daily data
    ///   - narrative: The generated narrative text
    /// - Returns: A configured DairyEntry object
    func createDiaryEntry(from dataBundle: DailyDataBundle, narrative: String) -> DairyEntry {
        let context = PersistenceController.shared.container.viewContext
        let entry = DairyEntry(context: context)
        
        entry.date = dataBundle.date
        entry.narrative = narrative
        entry.stepCount = Int32(dataBundle.stepCount)
        entry.createdAt = Date()
        
        // Store photo asset ID if available
        if let photoAsset = dataBundle.photoOfTheDay {
            entry.photoAssetID = photoAsset.localIdentifier
        }
        
        return entry
    }
    
    /// Sends a notification when diary generation is complete
    /// - Parameters:
    ///   - entry: The generated diary entry
    ///   - dataQuality: The quality of the collected data
    func sendCompletionNotification(for entry: DairyEntry, dataQuality: DataQuality) async {
        let narrative = entry.narrative ?? ""
        let entryDate = entry.date ?? Date()
        let preview = generateNotificationPreview(from: narrative)
        let title = "Your Daily Diary is Ready"
        
        var body: String
        switch dataQuality {
        case .excellent:
            body = "Today's entry captures all your activities: \(preview)"
        case .good:
            body = "Today's entry is ready with most of your activities: \(preview)"
        case .moderate:
            body = "Today's entry is ready with some of your activities: \(preview)"
        case .minimal:
            body = "Today's entry is ready: \(preview)"
        case .noData:
            body = "Today's entry is ready: \(preview)"
        }
        
        await notificationManager.sendDiaryCompletionNotification(
            title: title,
            body: body,
            entryDate: entryDate
        )
        
        print("Completion notification sent")
    }
    
    /// Generates a preview text for notifications from the full narrative
    /// - Parameter narrative: The full diary entry narrative
    /// - Returns: A shortened preview suitable for notifications
    func generateNotificationPreview(from narrative: String) -> String {
        let maxLength = 100
        let sentences = narrative.components(separatedBy: ". ")
        
        if let firstSentence = sentences.first {
            if firstSentence.count <= maxLength {
                return firstSentence + (sentences.count > 1 ? "..." : "")
            } else {
                let truncated = String(firstSentence.prefix(maxLength - 3))
                return truncated + "..."
            }
        }
        
        // Fallback if no sentences found
        if narrative.count <= maxLength {
            return narrative
        } else {
            return String(narrative.prefix(maxLength - 3)) + "..."
        }
    }
}

// MARK: - Error Handling

private extension BackgroundTaskManager {
    
    /// Handles errors that occur during background processing
    /// - Parameter error: The error that occurred
    func handleBackgroundProcessingError(_ error: Error) async {
        print("Background processing error: \(error)")
        
        let consecutiveFailures = UserDefaults.standard.integer(forKey: consecutiveFailuresKey)
        
        // Send error notification to user if appropriate
        if let backgroundError = error as? BackgroundTaskError {
            switch backgroundError {
            case .insufficientData(_):
                // Only notify if this is a recurring issue
                if consecutiveFailures >= 2 {
                    await sendErrorNotification(
                        title: "Diary Data Issue",
                        body: "Unable to collect enough data for diary generation. Please check app permissions."
                    )
                }
                
            case .aiGenerationFailed(let underlyingError):
                // Check if this is a network vs API issue
                if isNetworkError(underlyingError) {
                    // Don't notify for network errors unless it's been failing repeatedly
                    if consecutiveFailures >= 3 {
                        await sendErrorNotification(
                            title: "Connectivity Issue",
                            body: "Diary generation has been failing due to network issues. Entries will be created when connectivity improves."
                        )
                    }
                } else {
                    await sendErrorNotification(
                        title: "Diary Generation Issue",
                        body: "Your diary was created but AI processing was unavailable. A basic entry has been saved."
                    )
                }
                
            case .storageFailed(_):
                await sendErrorNotification(
                    title: "Diary Save Failed",
                    body: "Unable to save today's diary entry. Please try again manually or check available storage."
                )
                
            case .backgroundTaskExpired:
                // Only notify if this happens repeatedly
                if consecutiveFailures >= 2 {
                    await sendErrorNotification(
                        title: "Background Processing Limited",
                        body: "iOS is limiting background processing time. Please open the app daily to ensure diary generation."
                    )
                }
                
            case .backgroundRefreshDisabled:
                await handleBackgroundRefreshDisabledError()
                
            case .networkError(_):
                // Only notify for persistent network issues
                if consecutiveFailures >= 4 {
                    await sendErrorNotification(
                        title: "Persistent Network Issue",
                        body: "Diary generation has been failing due to network connectivity. Please check your internet connection."
                    )
                }
                
            case .retryFailed:
                await sendErrorNotification(
                    title: "Diary Generation Failed",
                    body: "Unable to generate today's diary after multiple attempts. Please try manually in the app."
                )
            }
        } else {
            // Handle unexpected errors
            print("Unexpected background processing error: \(error)")
            
            if consecutiveFailures >= 3 {
                await sendErrorNotification(
                    title: "Diary Generation Issue",
                    body: "Experiencing technical difficulties with diary generation. Please try manually in the app."
                )
            }
        }
    }
    
    /// Handles background refresh disabled errors with specific guidance
    func handleBackgroundRefreshDisabledError() async {
        let title = "Background Processing Unavailable"
        let body = "Background processing is currently unavailable. Please open the app daily to generate your diary entries."
        
        await sendErrorNotification(title: title, body: body)
    }
    
    /// Checks if an error is network-related
    /// - Parameter error: The error to check
    /// - Returns: True if the error is network-related
    func isNetworkError(_ error: Error) -> Bool {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost:
                return true
            default:
                return false
            }
        }
        
        if let nsError = error as NSError? {
            return nsError.domain == NSURLErrorDomain
        }
        
        return false
    }
    
    /// Handles errors that occur when scheduling background tasks
    /// - Parameter error: The scheduling error
    func handleBackgroundTaskSchedulingError(_ error: Error) {
        print("Background task scheduling error: \(error)")
        
        // For now, just log the error - background refresh status checking can be enhanced later
        print("Background task scheduling failed - this may be due to background app refresh settings")
    }
    
    /// Sends an error notification to the user
    /// - Parameters:
    ///   - title: The notification title
    ///   - body: The notification body
    func sendErrorNotification(title: String, body: String) async {
        await notificationManager.sendErrorNotification(title: title, body: body)
    }
}

// MARK: - Supporting Types

/// Errors that can occur during background task execution
enum BackgroundTaskError: Error, LocalizedError {
    case insufficientData([String])
    case aiGenerationFailed(Error)
    case storageFailed(Error)
    case backgroundTaskExpired
    case backgroundRefreshDisabled
    case networkError(Error)
    case retryFailed
    
    var errorDescription: String? {
        switch self {
        case .insufficientData(let issues):
            return "Insufficient data for diary generation: \(issues.joined(separator: ", "))"
        case .aiGenerationFailed(let error):
            return "AI generation failed: \(error.localizedDescription)"
        case .storageFailed(let error):
            return "Storage failed: \(error.localizedDescription)"
        case .backgroundTaskExpired:
            return "Background task expired due to iOS time limitations"
        case .backgroundRefreshDisabled:
            return "Background app refresh is disabled or restricted"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .retryFailed:
            return "All retry attempts failed"
        }
    }
    
    /// Indicates whether this error type should trigger a retry
    var shouldRetry: Bool {
        switch self {
        case .insufficientData, .backgroundTaskExpired, .backgroundRefreshDisabled, .retryFailed:
            return false
        case .aiGenerationFailed, .storageFailed, .networkError:
            return true
        }
    }
    
    /// Indicates the severity of the error for notification purposes
    var severity: ErrorSeverity {
        switch self {
        case .insufficientData, .networkError:
            return .low
        case .aiGenerationFailed, .backgroundTaskExpired:
            return .medium
        case .storageFailed, .backgroundRefreshDisabled, .retryFailed:
            return .high
        }
    }
}

/// Error severity levels for determining notification behavior
enum ErrorSeverity {
    case low    // Don't notify unless persistent
    case medium // Notify after a few failures
    case high   // Notify immediately
}

