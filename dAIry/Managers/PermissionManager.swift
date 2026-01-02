import Foundation
import Photos
import HealthKit
import CoreLocation
import PassKit
import Combine
import os.log

/// Centralized manager for handling all app permissions
/// Provides unified interface for permission checking, requesting, and status monitoring
/// Implements graceful degradation when permissions are denied
class PermissionManager: NSObject, ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var permissionStates: [DataSource: PermissionState] = [:]
    @Published var hasAllRequiredPermissions: Bool = false
    @Published var hasAnyPermissions: Bool = false
    
    // MARK: - Private Properties
    
    private let photosCollector: PhotosDataCollectorProtocol
    private let healthCollector: HealthDataCollectorProtocol
    private let locationCollector: LocationDataCollectorProtocol
    private let transactionCollector: TransactionDataCollectorProtocol
    
    private let logger = Logger(subsystem: "com.dairy.app", category: "PermissionManager")
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    init(
        photosCollector: PhotosDataCollectorProtocol,
        healthCollector: HealthDataCollectorProtocol,
        locationCollector: LocationDataCollectorProtocol,
        transactionCollector: TransactionDataCollectorProtocol
    ) {
        self.photosCollector = photosCollector
        self.healthCollector = healthCollector
        self.locationCollector = locationCollector
        self.transactionCollector = transactionCollector
        
        super.init()
        
        // Initialize permission states
        refreshAllPermissionStates()
        
        // Set up permission monitoring
        setupPermissionMonitoring()
    }
    
    // MARK: - Public Methods
    
    /// Refreshes all permission states and updates published properties
    func refreshAllPermissionStates() {
        logger.info("Refreshing all permission states")
        
        permissionStates[.photos] = getPhotosPermissionState()
        permissionStates[.health] = getHealthPermissionState()
        permissionStates[.location] = getLocationPermissionState()
        permissionStates[.wallet] = getWalletPermissionState()
        
        updatePermissionFlags()
        
        logger.info("Permission states updated: \(self.permissionStates.description)")
    }
    
    /// Requests permission for a specific data source
    /// - Parameter source: The data source to request permission for
    /// - Returns: The resulting permission state
    @discardableResult
    func requestPermission(for source: DataSource) async -> PermissionState {
        logger.info("Requesting permission for \(source.displayName)")
        
        let state: PermissionState
        
        switch source {
        case .photos:
            state = await requestPhotosPermission()
        case .health:
            state = await requestHealthPermission()
        case .location:
            state = await requestLocationPermission()
        case .wallet:
            state = await requestWalletPermission()
        }
        
        await MainActor.run {
            permissionStates[source] = state
            updatePermissionFlags()
        }
        
        logger.info("Permission request completed for \(source.displayName): \(state.displayText)")
        
        return state
    }
    
    /// Requests all permissions sequentially
    /// - Returns: Dictionary of resulting permission states
    func requestAllPermissions() async -> [DataSource: PermissionState] {
        logger.info("Requesting all permissions")
        
        for source in DataSource.allCases {
            await requestPermission(for: source)
        }
        
        return permissionStates
    }
    
    /// Checks if a specific permission is granted
    /// - Parameter source: The data source to check
    /// - Returns: True if permission is granted or limited, false otherwise
    func isPermissionGranted(for source: DataSource) -> Bool {
        let state = permissionStates[source] ?? .notRequested
        return state == .granted || state == .limited
    }
    
    /// Gets available data sources (those with granted permissions)
    /// - Returns: Array of data sources with granted permissions
    func getAvailableDataSources() -> [DataSource] {
        return DataSource.allCases.filter { isPermissionGranted(for: $0) }
    }
    
    /// Gets unavailable data sources (those without granted permissions)
    /// - Returns: Array of data sources without granted permissions
    func getUnavailableDataSources() -> [DataSource] {
        return DataSource.allCases.filter { !isPermissionGranted(for: $0) }
    }
    
    /// Checks if the app can function with current permissions (graceful degradation)
    /// - Returns: True if at least one data source is available
    func canFunctionWithCurrentPermissions() -> Bool {
        return hasAnyPermissions
    }
    
    /// Gets a user-friendly message about missing permissions
    /// - Returns: String describing which permissions are missing and their impact
    func getMissingPermissionsMessage() -> String? {
        let unavailable = getUnavailableDataSources()
        
        guard !unavailable.isEmpty else {
            return nil
        }
        
        if unavailable.count == DataSource.allCases.count {
            return "dAIry needs at least one permission to create diary entries. Please grant access to Photos, Health, Location, or Wallet data."
        }
        
        let sourceNames = unavailable.map { $0.displayName }.joined(separator: ", ")
        return "Some features are limited. Grant access to \(sourceNames) for more complete diary entries."
    }
    
    /// Opens iOS Settings app to the app's permission page
    func openAppSettings() {
        logger.info("Opening app settings")
        
        if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
            DispatchQueue.main.async {
                UIApplication.shared.open(settingsUrl)
            }
        }
    }
    
    // MARK: - Private Methods - Permission State Getters
    
    private func getPhotosPermissionState() -> PermissionState {
        let status = photosCollector.getPhotosAuthorizationStatus()
        return PermissionState.from(photosStatus: status)
    }
    
    private func getHealthPermissionState() -> PermissionState {
        guard healthCollector.isHealthDataAvailable() else {
            return .unavailable
        }
        
        // HealthKit doesn't provide a direct authorization status check
        // We check if we can access step count data
        if let healthCollectorImpl = healthCollector as? HealthDataCollector {
            let stepCountStatus = healthCollectorImpl.getStepCountAuthorizationStatus()
            
            switch stepCountStatus {
            case .notDetermined:
                return .notRequested
            case .sharingAuthorized:
                return .granted
            case .sharingDenied:
                return .denied
            @unknown default:
                return .notRequested
            }
        }
        
        return .notRequested
    }
    
    private func getLocationPermissionState() -> PermissionState {
        let status = locationCollector.getLocationAuthorizationStatus()
        return PermissionState.from(locationStatus: status)
    }
    
    private func getWalletPermissionState() -> PermissionState {
        // Wallet/PassKit doesn't require explicit permissions
        // Check if Apple Pay is available and set up
        return transactionCollector.isApplePayAvailable() ? .granted : .unavailable
    }
    
    // MARK: - Private Methods - Permission Requests
    
    private func requestPhotosPermission() async -> PermissionState {
        let status = await photosCollector.requestPhotosPermission()
        return PermissionState.from(photosStatus: status)
    }
    
    private func requestHealthPermission() async -> PermissionState {
        guard healthCollector.isHealthDataAvailable() else {
            return .unavailable
        }
        
        let granted = await healthCollector.requestHealthPermissions()
        return granted ? .granted : .denied
    }
    
    private func requestLocationPermission() async -> PermissionState {
        let status = await locationCollector.requestLocationPermission()
        return PermissionState.from(locationStatus: status)
    }
    
    private func requestWalletPermission() async -> PermissionState {
        let granted = await transactionCollector.requestWalletPermission()
        return granted ? .granted : .unavailable
    }
    
    // MARK: - Private Methods - Monitoring
    
    private func setupPermissionMonitoring() {
        // Monitor for app becoming active to refresh permissions
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                self?.refreshAllPermissionStates()
            }
            .store(in: &cancellables)
        
        logger.info("Permission monitoring set up")
    }
    
    private func updatePermissionFlags() {
        let grantedCount = permissionStates.values.filter { $0 == .granted || $0 == .limited }.count
        
        hasAllRequiredPermissions = grantedCount == DataSource.allCases.count
        hasAnyPermissions = grantedCount > 0
        
        logger.info("Permission flags updated - All: \(self.hasAllRequiredPermissions), Any: \(self.hasAnyPermissions)")
    }
}



// MARK: - Convenience Extensions

extension PermissionManager {
    /// Gets a summary of current permission states for logging/debugging
    var permissionSummary: String {
        let summaries = DataSource.allCases.map { source in
            let state = permissionStates[source] ?? .notRequested
            return "\(source.displayName): \(state.displayText)"
        }
        return summaries.joined(separator: ", ")
    }
    
    /// Checks if onboarding should be shown based on permission states
    var shouldShowOnboarding: Bool {
        // Show onboarding if no permissions have been requested yet
        let allNotRequested = permissionStates.values.allSatisfy { $0 == .notRequested || $0 == .unavailable }
        return allNotRequested
    }
}
