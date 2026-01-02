import Foundation
import Photos
import HealthKit
import CoreLocation
import PassKit

/// DataCollectionManager coordinates data collection from all sources and creates DailyDataBundle objects
/// Implements parallel data collection with proper error handling and graceful degradation
class DataCollectionManager {
    
    // MARK: - Properties
    
    private let photosCollector: PhotosDataCollectorProtocol
    private let healthCollector: HealthDataCollectorProtocol
    private let locationCollector: LocationDataCollectorProtocol
    private let transactionCollector: TransactionDataCollectorProtocol
    private let apiService: GeminiAPIServiceProtocol
    
    // MARK: - Initialization
    
    /// Initializes the DataCollectionManager with data collectors
    /// - Parameters:
    ///   - photosCollector: Photos data collector implementation
    ///   - healthCollector: Health data collector implementation
    ///   - locationCollector: Location data collector implementation
    ///   - transactionCollector: Transaction data collector implementation
    ///   - apiService: API service for generating diary entries
    init(
        photosCollector: PhotosDataCollectorProtocol = PhotosDataCollector(),
        healthCollector: HealthDataCollectorProtocol = HealthDataCollector(),
        locationCollector: LocationDataCollectorProtocol = LocationDataCollector(),
        transactionCollector: TransactionDataCollectorProtocol = TransactionDataCollector(),
        apiService: GeminiAPIServiceProtocol = GeminiAPIService()
    ) {
        self.photosCollector = photosCollector
        self.healthCollector = healthCollector
        self.locationCollector = locationCollector
        self.transactionCollector = transactionCollector
        self.apiService = apiService
    }
}

// MARK: - Public Methods

extension DataCollectionManager {
    
    /// Collects data from all available sources for a specific date
    /// - Parameter date: The date to collect data for
    /// - Returns: DailyDataBundle containing all collected data
    /// - Note: This method implements graceful degradation - if some data sources fail, it continues with available data
    func collectDailyData(for date: Date) async -> DailyDataBundle {
        // Validate the input date
        guard isValidDate(date) else {
            print("Invalid date provided: \(date). Using current date.")
            return await collectDailyData(for: Date())
        }
        
        // Collect data from all sources in parallel
        async let photoResult = collectPhotoData(for: date)
        async let healthResult = collectHealthData(for: date)
        async let locationResult = collectLocationData(for: date)
        async let transactionResult = collectTransactionData(for: date)
        
        // Wait for all results and handle any failures gracefully
        let photo = await photoResult
        let (stepCount, activitySummary) = await healthResult
        let locations = await locationResult
        let transactions = await transactionResult
        
        // Create and validate the data bundle
        let dataBundle = DailyDataBundle(
            date: date,
            photoOfTheDay: photo,
            stepCount: stepCount,
            activitySummary: activitySummary,
            locations: locations,
            transactions: transactions
        )
        
        // Log collection results for debugging
        logCollectionResults(dataBundle)
        
        return dataBundle
    }
    
    /// Requests all necessary permissions from the user
    /// - Returns: Dictionary mapping data sources to their permission status
    func requestAllPermissions() async -> [DataSource: Bool] {
        var permissionResults: [DataSource: Bool] = [:]
        
        // Request permissions in parallel
        async let photosPermission = requestPhotosPermission()
        async let healthPermission = requestHealthPermission()
        async let locationPermission = requestLocationPermission()
        async let walletPermission = requestWalletPermission()
        
        // Collect results
        permissionResults[.photos] = await photosPermission
        permissionResults[.health] = await healthPermission
        permissionResults[.location] = await locationPermission
        permissionResults[.wallet] = await walletPermission
        
        return permissionResults
    }
    
    /// Checks the current permission status for all data sources
    /// - Returns: Dictionary mapping data sources to their current permission status
    func checkPermissionStatus() -> [DataSource: Bool] {
        var statusResults: [DataSource: Bool] = [:]
        
        // Check photos permission
        let photosStatus = photosCollector.getPhotosAuthorizationStatus()
        statusResults[.photos] = photosStatus == .authorized || photosStatus == .limited
        
        // Check health permission
        statusResults[.health] = healthCollector.isHealthDataAvailable()
        
        // Check location permission
        let locationStatus = locationCollector.getLocationAuthorizationStatus()
        statusResults[.location] = locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways
        
        // Check wallet permission
        statusResults[.wallet] = transactionCollector.isApplePayAvailable()
        
        return statusResults
    }
    
    /// Validates a DailyDataBundle to ensure it meets minimum requirements for processing
    /// - Parameter dataBundle: The data bundle to validate
    /// - Returns: ValidationResult indicating if the bundle is valid and any issues found
    func validateDataBundle(_ dataBundle: DailyDataBundle) -> ValidationResult {
        var issues: [String] = []
        var warnings: [String] = []
        
        // Check if the bundle has any data at all
        guard dataBundle.hasAnyData() else {
            issues.append("No data available from any source")
            return ValidationResult(isValid: false, issues: issues, warnings: warnings)
        }
        
        // Check date validity
        if !dataBundle.isDateValid() {
            issues.append("Invalid date: \(dataBundle.date)")
        }
        
        // Check for missing data sources and add warnings
        let missingDataSources = dataBundle.getMissingDataSources()
        for source in missingDataSources {
            warnings.append("No data available from \(source.displayName)")
        }
        
        // Check data quality
        let quality = dataBundle.assessDataQuality()
        if quality == .minimal {
            warnings.append("Limited data available - entry quality may be reduced")
        }
        
        let isValid = issues.isEmpty && quality.canGenerateEntry
        return ValidationResult(isValid: isValid, issues: issues, warnings: warnings)
    }
}

// MARK: - Private Data Collection Methods

private extension DataCollectionManager {
    
    /// Collects photo data for the specified date
    /// - Parameter date: The date to collect photo data for
    /// - Returns: PHAsset for the photo of the day, or nil if not available
    func collectPhotoData(for date: Date) async -> PHAsset? {
        do {
            return try await photosCollector.getPhotoOfTheDay(for: date)
        } catch {
            print("Failed to collect photo data: \(error)")
            return nil
        }
    }
    
    /// Collects health data for the specified date
    /// - Parameter date: The date to collect health data for
    /// - Returns: Tuple containing step count and activity summary
    func collectHealthData(for date: Date) async -> (stepCount: Int, activitySummary: HKActivitySummary?) {
        var stepCount = 0
        var activitySummary: HKActivitySummary?
        
        // Collect step count
        do {
            stepCount = try await healthCollector.getStepCount(for: date)
        } catch {
            print("Failed to collect step count: \(error)")
        }
        
        // Collect activity summary
        do {
            activitySummary = try await healthCollector.getActivitySummary(for: date)
        } catch {
            print("Failed to collect activity summary: \(error)")
        }
        
        return (stepCount: stepCount, activitySummary: activitySummary)
    }
    
    /// Collects location data for the specified date
    /// - Parameter date: The date to collect location data for
    /// - Returns: Array of significant locations
    func collectLocationData(for date: Date) async -> [CLLocation] {
        do {
            return try await locationCollector.getSignificantLocations(for: date)
        } catch {
            print("Failed to collect location data: \(error)")
            return []
        }
    }
    
    /// Collects transaction data for the specified date
    /// - Parameter date: The date to collect transaction data for
    /// - Returns: Array of transactions
    func collectTransactionData(for date: Date) async -> [PKPayment] {
        do {
            return try await transactionCollector.getTransactions(for: date)
        } catch {
            print("Failed to collect transaction data: \(error)")
            return []
        }
    }
}

// MARK: - Private Permission Methods

private extension DataCollectionManager {
    
    /// Requests photos permission
    /// - Returns: True if permission granted, false otherwise
    func requestPhotosPermission() async -> Bool {
        let status = await photosCollector.requestPhotosPermission()
        return status == .authorized || status == .limited
    }
    
    /// Requests health permission
    /// - Returns: True if permission granted, false otherwise
    func requestHealthPermission() async -> Bool {
        return await healthCollector.requestHealthPermissions()
    }
    
    /// Requests location permission
    /// - Returns: True if permission granted, false otherwise
    func requestLocationPermission() async -> Bool {
        let status = await locationCollector.requestLocationPermission()
        return status == .authorizedWhenInUse || status == .authorizedAlways
    }
    
    /// Requests wallet permission
    /// - Returns: True if permission granted, false otherwise
    func requestWalletPermission() async -> Bool {
        return await transactionCollector.requestWalletPermission()
    }
}

// MARK: - Private Utility Methods

private extension DataCollectionManager {
    
    /// Validates if a date is reasonable for data collection
    /// - Parameter date: The date to validate
    /// - Returns: True if the date is valid, false otherwise
    func isValidDate(_ date: Date) -> Bool {
        let calendar = Calendar.current
        let now = Date()
        
        // Date should not be more than 1 day in the future (allowing for timezone differences)
        guard let oneDayFromNow = calendar.date(byAdding: .day, value: 1, to: now),
              date <= oneDayFromNow else {
            return false
        }
        
        // Date should not be more than 1 year old
        guard let oneYearAgo = calendar.date(byAdding: .year, value: -1, to: now),
              date >= oneYearAgo else {
            return false
        }
        
        return true
    }
    
    /// Logs the results of data collection for debugging purposes
    /// - Parameter dataBundle: The collected data bundle
    func logCollectionResults(_ dataBundle: DailyDataBundle) {
        let quality = dataBundle.assessDataQuality()
        let sourceCount = dataBundle.availableDataSourcesCount()
        
        print("Data collection completed for \(dataBundle.formattedDate())")
        print("Data quality: \(quality.rawValue) (\(sourceCount) sources)")
        print("Summary: \(dataBundle.dataSummary())")
        
        if !dataBundle.getMissingDataSources().isEmpty {
            let missingSources = dataBundle.getMissingDataSources().map { $0.displayName }.joined(separator: ", ")
            print("Missing data from: \(missingSources)")
        }
    }
}

// MARK: - Supporting Types

/// Result of data bundle validation
struct ValidationResult {
    let isValid: Bool
    let issues: [String]
    let warnings: [String]
    
    /// Indicates if the validation passed without critical issues
    var canProceed: Bool {
        return isValid && issues.isEmpty
    }
    
    /// Gets a formatted summary of validation results
    var summary: String {
        var components: [String] = []
        
        if !issues.isEmpty {
            components.append("Issues: \(issues.joined(separator: ", "))")
        }
        
        if !warnings.isEmpty {
            components.append("Warnings: \(warnings.joined(separator: ", "))")
        }
        
        if components.isEmpty {
            return "Validation passed"
        }
        
        return components.joined(separator: "; ")
    }
}

// MARK: - Error Handling Extensions

extension DataCollectionManager {
    
    /// Handles data collection errors with appropriate fallback strategies
    /// - Parameters:
    ///   - error: The error that occurred
    ///   - source: The data source that failed
    /// - Returns: Appropriate fallback action
    func handleDataCollectionError(_ error: Error, from source: DataSource) -> DataCollectionFallback {
        if let dataError = error as? DataCollectionError {
            switch dataError {
            case .permissionDenied:
                return .skipSource(reason: "Permission denied for \(source.displayName)")
            case .dataNotAvailable:
                return .skipSource(reason: "No data available from \(source.displayName)")
            case .serviceUnavailable:
                return .retryLater(reason: "\(source.displayName) service temporarily unavailable")
            case .networkError:
                return .retryLater(reason: "Network error accessing \(source.displayName)")
            case .invalidDateRange:
                return .skipSource(reason: "Invalid date range for \(source.displayName)")
            }
        }
        
        // For unknown errors, skip the source but log the error
        print("Unknown error from \(source.displayName): \(error)")
        return .skipSource(reason: "Unexpected error from \(source.displayName)")
    }
}

/// Fallback strategies for data collection failures
enum DataCollectionFallback {
    case skipSource(reason: String)
    case retryLater(reason: String)
    
    var shouldRetry: Bool {
        switch self {
        case .skipSource:
            return false
        case .retryLater:
            return true
        }
    }
    
    var reason: String {
        switch self {
        case .skipSource(let reason), .retryLater(let reason):
            return reason
        }
    }
}