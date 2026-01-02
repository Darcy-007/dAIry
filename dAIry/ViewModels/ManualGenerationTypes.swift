import Foundation

// MARK: - Generation Progress

/// Represents the current state of the manual generation process
enum GenerationProgress {
    case idle
    case checkingPermissions
    case checkingAPIKey
    case checkingExistingEntry
    case collectingData
    case generatingEntry
    case savingEntry
    case complete
    
    var displayText: String {
        switch self {
        case .idle:
            return ""
        case .checkingPermissions:
            return "Checking permissions..."
        case .checkingAPIKey:
            return "Validating API key..."
        case .checkingExistingEntry:
            return "Checking for existing entry..."
        case .collectingData:
            return "Collecting your daily data..."
        case .generatingEntry:
            return "Generating diary entry..."
        case .savingEntry:
            return "Saving entry..."
        case .complete:
            return "Complete!"
        }
    }
}

// MARK: - Permission Check Result

/// Result of permission validation for manual generation
struct PermissionCheckResult {
    let allGranted: Bool
    let missingPermissions: [DataSource]
    
    var message: String {
        if allGranted {
            return "All permissions granted"
        } else {
            let names = missingPermissions.map { $0.displayName }.joined(separator: ", ")
            return "Missing permissions: \(names)"
        }
    }
}

// MARK: - Manual Generation Errors

/// Errors specific to manual diary generation
enum ManualGenerationError: LocalizedError {
    case noAPIKey
    case invalidAPIKey
    case noPermissions
    case dataCollectionFailed(Error)
    case apiGenerationFailed(Error)
    case storageFailed(Error)
    case duplicateEntryExists(Date)
    case noDataAvailable
    
    var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return "Gemini API key not found. Please add your API key in Settings."
        case .invalidAPIKey:
            return "Your Gemini API key appears to be invalid. Please check your API key in Settings."
        case .noPermissions:
            return "No permissions granted. Please grant at least one permission to collect data."
        case .dataCollectionFailed(let error):
            return "Failed to collect daily data: \(error.localizedDescription)"
        case .apiGenerationFailed(let error):
            return "Failed to generate diary entry: \(error.localizedDescription)"
        case .storageFailed(let error):
            return "Failed to save diary entry: \(error.localizedDescription)"
        case .duplicateEntryExists(let date):
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            return "An entry for \(formatter.string(from: date)) already exists"
        case .noDataAvailable:
            return "No data available to create a diary entry"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .noAPIKey, .invalidAPIKey:
            return "Go to Settings and add or update your Gemini API key."
        case .noPermissions:
            return "Go to Settings and grant permissions for Photos, Health, Location, or Wallet data."
        case .dataCollectionFailed, .apiGenerationFailed, .storageFailed:
            return "Please try again. If the problem persists, check your internet connection."
        case .duplicateEntryExists:
            return "You can replace the existing entry or cancel to keep it."
        case .noDataAvailable:
            return "Grant permissions for data sources or try again later when you have more activity."
        }
    }
}