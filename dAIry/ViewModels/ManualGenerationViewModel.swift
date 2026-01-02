import Foundation
import SwiftUI
import Combine
import CoreData

/// View model that coordinates the manual diary generation workflow
/// Manages UI state, validates permissions, checks for duplicates, and handles errors
@MainActor
class ManualGenerationViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var isGenerating: Bool = false
    @Published var generationProgress: GenerationProgress = .idle
    @Published var errorMessage: String? = nil
    @Published var showingError: Bool = false
    @Published var showingDuplicateConfirmation: Bool = false
    @Published var generatedEntry: DairyEntry? = nil
    
    // MARK: - Dependencies
    
    private let dataCollectionManager: DataCollectionManager
    private let storageManager: EntryStorageManager
    private let apiService: GeminiAPIServiceProtocol
    private let permissionManager: PermissionManager
    
    // MARK: - Private Properties
    
    private var pendingDate: Date?
    private var existingEntryToReplace: DairyEntry?
    
    // MARK: - Initialization
    
    /// Initializes the ManualGenerationViewModel with dependencies
    /// - Parameters:
    ///   - dataCollectionManager: Manager for collecting daily data
    ///   - storageManager: Manager for Core Data operations
    ///   - apiService: Service for Gemini API calls
    ///   - permissionManager: Manager for permission checks
    init(
        dataCollectionManager: DataCollectionManager? = nil,
        storageManager: EntryStorageManager? = nil,
        apiService: GeminiAPIServiceProtocol? = nil,
        permissionManager: PermissionManager? = nil
    ) {
        self.dataCollectionManager = dataCollectionManager ?? DataCollectionManager()
        self.storageManager = storageManager ?? EntryStorageManager()
        self.apiService = apiService ?? GeminiAPIService()
        self.permissionManager = permissionManager ?? PermissionManager.createShared()
    }
    
    // MARK: - Public Methods
    
    /// Main entry point for manual generation
    /// Validates permissions and API key, checks for existing entries, and coordinates generation
    func generateTodaysEntry() async {
        guard !isGenerating else { return }
        
        isGenerating = true
        generationProgress = .checkingPermissions
        clearError()
        
        do {
            let today = Date()
            
            // Step 1: Check permissions
            let permissionResult = checkPermissions()
            if !permissionResult.allGranted && permissionResult.missingPermissions.count == DataSource.allCases.count {
                throw ManualGenerationError.noPermissions
            }
            
            // Step 2: Check API key
            generationProgress = .checkingAPIKey
            if !checkAPIKey() {
                throw ManualGenerationError.noAPIKey
            }
            
            // Step 3: Check for existing entry
            generationProgress = .checkingExistingEntry
            if let existingEntry = try await checkExistingEntry(for: today) {
                // Show duplicate confirmation dialog
                existingEntryToReplace = existingEntry
                pendingDate = today
                showingDuplicateConfirmation = true
                isGenerating = false
                generationProgress = .idle
                return
            }
            
            // Step 4: Perform generation
            try await performGeneration(for: today)
            
        } catch {
            handleError(error)
        }
    }
    
    /// Handles user confirmation for duplicate entry replacement
    /// - Parameter shouldReplace: True to replace existing entry, false to cancel
    func handleDuplicateConfirmation(shouldReplace: Bool) async {
        showingDuplicateConfirmation = false
        
        guard shouldReplace, let date = pendingDate else {
            // User cancelled - reset state
            pendingDate = nil
            existingEntryToReplace = nil
            return
        }
        
        isGenerating = true
        generationProgress = .checkingExistingEntry
        
        do {
            // Delete existing entry if user confirmed replacement
            if let existingEntry = existingEntryToReplace {
                try await storageManager.deleteEntry(existingEntry)
            }
            
            // Continue with generation
            try await performGeneration(for: date)
            
        } catch {
            handleError(error)
        }
        
        // Clean up
        pendingDate = nil
        existingEntryToReplace = nil
    }
    
    /// Clears the current error state
    func clearError() {
        errorMessage = nil
        showingError = false
    }
    
    /// Clears the generated entry (used after navigation)
    func clearGeneratedEntry() {
        generatedEntry = nil
    }
}

// MARK: - Private Methods

private extension ManualGenerationViewModel {
    
    /// Checks all required permissions for data collection
    /// - Returns: PermissionCheckResult indicating which permissions are missing
    func checkPermissions() -> PermissionCheckResult {
        let permissionStates = permissionManager.permissionStates
        var missingPermissions: [DataSource] = []
        
        for source in DataSource.allCases {
            let state = permissionStates[source] ?? .notRequested
            if state != .granted && state != .limited {
                missingPermissions.append(source)
            }
        }
        
        return PermissionCheckResult(
            allGranted: missingPermissions.isEmpty,
            missingPermissions: missingPermissions
        )
    }
    
    /// Verifies that a Gemini API key exists
    /// - Returns: True if API key is available, false otherwise
    func checkAPIKey() -> Bool {
        return apiService.hasAPIKey()
    }
    
    /// Checks if an entry already exists for the given date
    /// - Parameter date: The date to check for existing entries
    /// - Returns: Existing DairyEntry if found, nil otherwise
    func checkExistingEntry(for date: Date) async throws -> DairyEntry? {
        return try await storageManager.fetchEntry(for: date)
    }
    
    /// Executes the actual generation workflow
    /// - Parameter date: The date to generate an entry for
    func performGeneration(for date: Date) async throws {
        // Step 1: Collect data
        generationProgress = .collectingData
        let dataBundle = await dataCollectionManager.collectDailyData(for: date)
        
        // Validate that we have some data
        guard dataBundle.hasAnyData() else {
            throw ManualGenerationError.noDataAvailable
        }
        
        // Step 2: Generate entry with API
        generationProgress = .generatingEntry
        let narrative: String
        do {
            narrative = try await apiService.generateDairyEntry(from: dataBundle)
        } catch {
            throw ManualGenerationError.apiGenerationFailed(error)
        }
        
        // Step 3: Save entry to storage
        generationProgress = .savingEntry
        do {
            let entry = try await storageManager.createEntry(
                date: date,
                narrative: narrative,
                stepCount: Int32(dataBundle.stepCount),
                photoAssetID: dataBundle.photoOfTheDay?.localIdentifier
            )
            
            // Step 4: Complete and set for navigation
            generationProgress = .complete
            generatedEntry = entry
            
            // Brief delay to show completion state
            try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
            
        } catch {
            throw ManualGenerationError.storageFailed(error)
        }
        
        // Reset state
        isGenerating = false
        generationProgress = .idle
    }
    
    /// Handles errors and updates UI state with user-friendly messages
    /// - Parameter error: The error that occurred
    func handleError(_ error: Error) {
        isGenerating = false
        generationProgress = .idle
        
        if let manualError = error as? ManualGenerationError {
            errorMessage = manualError.errorDescription
        } else if let storageError = error as? EntryStorageError {
            errorMessage = storageError.errorDescription
        } else if let dataError = error as? DataCollectionError {
            errorMessage = dataError.errorDescription
        } else {
            errorMessage = "An unexpected error occurred: \(error.localizedDescription)"
        }
        
        showingError = true
    }
}