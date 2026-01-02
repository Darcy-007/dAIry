import Foundation
import Photos
import HealthKit
import CoreLocation
import PassKit

// MARK: - Photos Data Collection Protocol

protocol PhotosDataCollectorProtocol {
    /// Retrieves the photo of the day for a specific date
    /// - Parameter date: The date to search for photos
    /// - Returns: PHAsset representing the photo of the day, or nil if no photo found
    func getPhotoOfTheDay(for date: Date) async throws -> PHAsset?
    
    /// Requests permission to access the user's photo library
    /// - Returns: The authorization status after the request
    func requestPhotosPermission() async -> PHAuthorizationStatus
    
    /// Gets the current authorization status for photos
    /// - Returns: Current PHAuthorizationStatus
    func getPhotosAuthorizationStatus() -> PHAuthorizationStatus
}

// MARK: - Health Data Collection Protocol

protocol HealthDataCollectorProtocol {
    /// Retrieves the step count for a specific date
    /// - Parameter date: The date to get step count for
    /// - Returns: Total step count for the day
    func getStepCount(for date: Date) async throws -> Int
    
    /// Retrieves activity summary for a specific date
    /// - Parameter date: The date to get activity summary for
    /// - Returns: HKActivitySummary for the day, or nil if not available
    func getActivitySummary(for date: Date) async throws -> HKActivitySummary?
    
    /// Requests permissions for health data access
    /// - Returns: True if permissions were granted, false otherwise
    func requestHealthPermissions() async -> Bool
    
    /// Checks if health data is available on the device
    /// - Returns: True if HealthKit is available, false otherwise
    func isHealthDataAvailable() -> Bool
}

// MARK: - Location Data Collection Protocol

protocol LocationDataCollectorProtocol {
    /// Retrieves significant locations visited during a specific date
    /// - Parameter date: The date to get location history for
    /// - Returns: Array of CLLocation objects representing significant locations
    func getSignificantLocations(for date: Date) async throws -> [CLLocation]
    
    /// Requests permission for location access
    /// - Returns: The authorization status after the request
    func requestLocationPermission() async -> CLAuthorizationStatus
    
    /// Gets the current location authorization status
    /// - Returns: Current CLAuthorizationStatus
    func getLocationAuthorizationStatus() -> CLAuthorizationStatus
    
    /// Gets the user's current location if available
    /// - Returns: Current CLLocation or nil if not available
    func getCurrentLocation() async throws -> CLLocation?
}

// MARK: - Transaction Data Collection Protocol

protocol TransactionDataCollectorProtocol {
    /// Retrieves Apple Pay transactions for a specific date
    /// - Parameter date: The date to get transactions for
    /// - Returns: Array of PKPayment objects for the day
    func getTransactions(for date: Date) async throws -> [PKPayment]
    
    /// Requests permission to access wallet/payment data
    /// - Returns: True if permission was granted, false otherwise
    func requestWalletPermission() async -> Bool
    
    /// Checks if Apple Pay is available and set up on the device
    /// - Returns: True if Apple Pay is available, false otherwise
    func isApplePayAvailable() -> Bool
    
    /// Gets transaction history within a date range
    /// - Parameters:
    ///   - startDate: Start date for transaction search
    ///   - endDate: End date for transaction search
    /// - Returns: Array of PKPayment objects within the date range
    func getTransactions(from startDate: Date, to endDate: Date) async throws -> [PKPayment]
}

// MARK: - Data Source Enumeration

enum DataSource: String, CaseIterable {
    case photos = "Photos"
    case health = "Health"
    case location = "Location"
    case wallet = "Wallet"
    
    var displayName: String {
        return self.rawValue
    }
}

// MARK: - Data Collection Errors

enum DataCollectionError: Error, LocalizedError {
    case permissionDenied(source: DataSource)
    case dataNotAvailable(source: DataSource)
    case networkError(underlying: Error)
    case invalidDateRange
    case serviceUnavailable(source: DataSource)
    
    var errorDescription: String? {
        switch self {
        case .permissionDenied(let source):
            return "Permission denied for \(source.displayName) access"
        case .dataNotAvailable(let source):
            return "No data available from \(source.displayName)"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidDateRange:
            return "Invalid date range provided"
        case .serviceUnavailable(let source):
            return "\(source.displayName) service is currently unavailable"
        }
    }
}

// MARK: - Permission State

/// Represents the current state of a permission request
enum PermissionState {
    case notRequested
    case granted
    case denied
    case limited
    case unavailable
    
    var displayText: String {
        switch self {
        case .notRequested:
            return "Not Requested"
        case .granted:
            return "Granted"
        case .denied:
            return "Denied"
        case .limited:
            return "Limited Access"
        case .unavailable:
            return "Unavailable"
        }
    }
}