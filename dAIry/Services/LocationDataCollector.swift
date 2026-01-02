import Foundation
import CoreLocation
import Combine

/// LocationDataCollector handles location data collection and permission management
/// Implements significant location tracking for diary entry generation
class LocationDataCollector: NSObject, LocationDataCollectorProtocol, ObservableObject {
    
    // MARK: - Properties
    
    private let locationManager: CLLocationManager
    private var locationContinuation: CheckedContinuation<CLLocation?, Error>?
    private var permissionContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?
    
    // MARK: - Initialization
    
    override init() {
        self.locationManager = CLLocationManager()
        super.init()
        self.locationManager.delegate = self
        self.locationManager.desiredAccuracy = kCLLocationAccuracyBest
    }
    
    // MARK: - LocationDataCollectorProtocol Implementation
    
    /// Retrieves significant locations visited during a specific date
    /// Note: iOS doesn't provide direct access to historical significant locations
    /// This implementation focuses on current location capabilities
    func getSignificantLocations(for date: Date) async throws -> [CLLocation] {
        // Check authorization status first
        let status = getLocationAuthorizationStatus()
        
        switch status {
        case .notDetermined:
            // Request permission first
            let newStatus = await requestLocationPermission()
            if newStatus != .authorizedWhenInUse && newStatus != .authorizedAlways {
                throw DataCollectionError.permissionDenied(source: .location)
            }
        case .denied, .restricted:
            throw DataCollectionError.permissionDenied(source: .location)
        case .authorizedWhenInUse, .authorizedAlways:
            break
        @unknown default:
            throw DataCollectionError.serviceUnavailable(source: .location)
        }
        
        // For the current implementation, we'll return the current location
        // In a production app, you might want to integrate with a location history service
        // or store locations locally over time
        do {
            if let currentLocation = try await getCurrentLocation() {
                return [currentLocation]
            } else {
                return []
            }
        } catch {
            // If we can't get current location, return empty array
            // This allows the app to continue with other data sources
            return []
        }
    }
    
    /// Requests permission for location access
    func requestLocationPermission() async -> CLAuthorizationStatus {
        let currentStatus = getLocationAuthorizationStatus()
        
        // If already determined, return current status
        if currentStatus != .notDetermined {
            return currentStatus
        }
        
        // Request permission
        return await withCheckedContinuation { continuation in
            self.permissionContinuation = continuation
            
            // Request when-in-use authorization (sufficient for our needs)
            locationManager.requestWhenInUseAuthorization()
        }
    }
    
    /// Gets the current location authorization status
    func getLocationAuthorizationStatus() -> CLAuthorizationStatus {
        return locationManager.authorizationStatus
    }
    
    /// Gets the user's current location if available
    func getCurrentLocation() async throws -> CLLocation? {
        let status = getLocationAuthorizationStatus()
        
        // Check if we have permission
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            throw DataCollectionError.permissionDenied(source: .location)
        }
        
        // Check if location services are enabled
        guard CLLocationManager.locationServicesEnabled() else {
            throw DataCollectionError.serviceUnavailable(source: .location)
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            self.locationContinuation = continuation
            
            // Request a one-time location update
            locationManager.requestLocation()
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension LocationDataCollector: CLLocationManagerDelegate {
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Get the most recent location
        let location = locations.last
        
        // Resume the continuation with the location
        locationContinuation?.resume(returning: location)
        locationContinuation = nil
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Resume the continuation with the error
        if let clError = error as? CLError {
            switch clError.code {
            case .denied:
                locationContinuation?.resume(throwing: DataCollectionError.permissionDenied(source: .location))
            case .network:
                locationContinuation?.resume(throwing: DataCollectionError.networkError(underlying: error))
            case .locationUnknown:
                // Location service was unable to determine location, but keep trying
                locationContinuation?.resume(returning: nil)
            default:
                locationContinuation?.resume(throwing: DataCollectionError.serviceUnavailable(source: .location))
            }
        } else {
            locationContinuation?.resume(throwing: error)
        }
        
        locationContinuation = nil
    }
    
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        // Resume permission continuation if waiting
        permissionContinuation?.resume(returning: status)
        permissionContinuation = nil
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // This method is called when authorization status changes
        // Resume permission continuation if waiting
        permissionContinuation?.resume(returning: manager.authorizationStatus)
        permissionContinuation = nil
    }
}