import Foundation
import HealthKit
import Combine

/// Implementation of HealthDataCollectorProtocol for collecting health and fitness data
class HealthDataCollector: HealthDataCollectorProtocol, ObservableObject {
    
    // MARK: - Properties
    
    private let healthStore = HKHealthStore()
    
    // Health data types we need to read
    private let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount)!
    private let activeEnergyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
    private let exerciseTimeType = HKQuantityType.quantityType(forIdentifier: .appleExerciseTime)!
    private let standHourType = HKCategoryType.categoryType(forIdentifier: .appleStandHour)!
    
    // MARK: - Protocol Implementation
    
    /// Checks if health data is available on the device
    func isHealthDataAvailable() -> Bool {
        return HKHealthStore.isHealthDataAvailable()
    }
    
    /// Requests permissions for health data access
    func requestHealthPermissions() async -> Bool {
        print("🏥 HealthDataCollector: Starting permission request")
        
        guard isHealthDataAvailable() else {
            print("🏥 HealthDataCollector: HealthKit not available on this device")
            return false
        }
        
        print("🏥 HealthDataCollector: HealthKit is available, proceeding with permission request")
        
        // Define the health data types we want to read
        let typesToRead: Set<HKObjectType> = [
            stepCountType,
            activeEnergyType,
            exerciseTimeType,
            standHourType,
            HKObjectType.activitySummaryType()
        ]
        
        print("🏥 HealthDataCollector: Requesting authorization for \(typesToRead.count) data types")
        
        do {
            try await healthStore.requestAuthorization(toShare: [], read: typesToRead)
            print("🏥 HealthDataCollector: Authorization request completed")
            
            // Check individual authorization statuses
            let stepCountStatus = healthStore.authorizationStatus(for: stepCountType)
            let activeEnergyStatus = healthStore.authorizationStatus(for: activeEnergyType)
            let exerciseTimeStatus = healthStore.authorizationStatus(for: exerciseTimeType)
            let standHourStatus = healthStore.authorizationStatus(for: standHourType)
            let activitySummaryStatus = healthStore.authorizationStatus(for: HKObjectType.activitySummaryType())
            
            print("🏥 HealthDataCollector: Authorization statuses:")
            print("  - Step Count: \(stepCountStatus.rawValue) (\(stepCountStatus.description))")
            print("  - Active Energy: \(activeEnergyStatus.rawValue) (\(activeEnergyStatus.description))")
            print("  - Exercise Time: \(exerciseTimeStatus.rawValue) (\(exerciseTimeStatus.description))")
            print("  - Stand Hour: \(standHourStatus.rawValue) (\(standHourStatus.description))")
            print("  - Activity Summary: \(activitySummaryStatus.rawValue) (\(activitySummaryStatus.description))")
            
            let isAuthorized = stepCountStatus == .sharingAuthorized
            print("🏥 HealthDataCollector: Permission request result: \(isAuthorized ? "SUCCESS" : "FAILED")")
            
            return isAuthorized
        } catch {
            print("🏥 HealthDataCollector: ERROR requesting health permissions: \(error)")
            print("🏥 HealthDataCollector: Error details: \(error.localizedDescription)")
            if let nsError = error as NSError? {
                print("🏥 HealthDataCollector: Error domain: \(nsError.domain)")
                print("🏥 HealthDataCollector: Error code: \(nsError.code)")
                print("🏥 HealthDataCollector: Error userInfo: \(nsError.userInfo)")
            }
            return false
        }
    }
    
    /// Retrieves the step count for a specific date
    func getStepCount(for date: Date) async throws -> Int {
        guard isHealthDataAvailable() else {
            throw DataCollectionError.serviceUnavailable(source: .health)
        }
        
        let authStatus = healthStore.authorizationStatus(for: stepCountType)
        guard authStatus == .sharingAuthorized else {
            throw DataCollectionError.permissionDenied(source: .health)
        }
        
        // Create date range for the entire day
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: endOfDay,
            options: .strictStartDate
        )
        
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepCountType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                guard let result = result,
                      let sum = result.sumQuantity() else {
                    continuation.resume(returning: 0)
                    return
                }
                
                let stepCount = Int(sum.doubleValue(for: HKUnit.count()))
                continuation.resume(returning: stepCount)
            }
            
            healthStore.execute(query)
        }
    }
    
    /// Retrieves activity summary for a specific date
    func getActivitySummary(for date: Date) async throws -> HKActivitySummary? {
        guard isHealthDataAvailable() else {
            throw DataCollectionError.serviceUnavailable(source: .health)
        }
        
        // Check if we have permission for activity summaries
        let authStatus = healthStore.authorizationStatus(for: HKObjectType.activitySummaryType())
        guard authStatus == .sharingAuthorized else {
            throw DataCollectionError.permissionDenied(source: .health)
        }
        
        let calendar = Calendar.current
        let dateComponents = calendar.dateComponents([.year, .month, .day], from: date)
        
        let predicate = HKQuery.predicate(forActivitySummariesBetweenStart: dateComponents, end: dateComponents)
        
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKActivitySummaryQuery(predicate: predicate) { _, summaries, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                continuation.resume(returning: summaries?.first)
            }
            
            healthStore.execute(query)
        }
    }
}

// MARK: - Helper Extensions

extension HealthDataCollector {
    
    /// Gets the authorization status for step count data
    func getStepCountAuthorizationStatus() -> HKAuthorizationStatus {
        return healthStore.authorizationStatus(for: stepCountType)
    }
    
    /// Gets the authorization status for activity summaries
    func getActivitySummaryAuthorizationStatus() -> HKAuthorizationStatus {
        return healthStore.authorizationStatus(for: HKObjectType.activitySummaryType())
    }
    
    /// Retrieves active energy burned for a specific date
    func getActiveEnergyBurned(for date: Date) async throws -> Double {
        guard isHealthDataAvailable() else {
            throw DataCollectionError.serviceUnavailable(source: .health)
        }
        
        let authStatus = healthStore.authorizationStatus(for: activeEnergyType)
        guard authStatus == .sharingAuthorized else {
            throw DataCollectionError.permissionDenied(source: .health)
        }
        
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: endOfDay,
            options: .strictStartDate
        )
        
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: activeEnergyType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                guard let result = result,
                      let sum = result.sumQuantity() else {
                    continuation.resume(returning: 0.0)
                    return
                }
                
                let calories = sum.doubleValue(for: HKUnit.kilocalorie())
                continuation.resume(returning: calories)
            }
            
            healthStore.execute(query)
        }
    }
    
    /// Retrieves exercise time for a specific date
    func getExerciseTime(for date: Date) async throws -> TimeInterval {
        guard isHealthDataAvailable() else {
            throw DataCollectionError.serviceUnavailable(source: .health)
        }
        
        let authStatus = healthStore.authorizationStatus(for: exerciseTimeType)
        guard authStatus == .sharingAuthorized else {
            throw DataCollectionError.permissionDenied(source: .health)
        }
        
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: endOfDay,
            options: .strictStartDate
        )
        
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: exerciseTimeType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                guard let result = result,
                      let sum = result.sumQuantity() else {
                    continuation.resume(returning: 0.0)
                    return
                }
                
                let minutes = sum.doubleValue(for: HKUnit.minute())
                continuation.resume(returning: minutes * 60) // Convert to seconds
            }
            
            healthStore.execute(query)
        }
    }
}

// MARK: - HKAuthorizationStatus Extension for Debugging

extension HKAuthorizationStatus {
    var description: String {
        switch self {
        case .notDetermined:
            return "notDetermined"
        case .sharingDenied:
            return "sharingDenied"
        case .sharingAuthorized:
            return "sharingAuthorized"
        @unknown default:
            return "unknown(\(self.rawValue))"
        }
    }
}

// MARK: - Diagnostic Methods

extension HealthDataCollector {
    
    /// Performs comprehensive HealthKit diagnostics
    func performDiagnostics() {
        print("🔍 HealthKit Diagnostics:")
        print("  - HealthKit Available: \(HKHealthStore.isHealthDataAvailable())")
        
        // Check bundle identifier
        let bundleId = Bundle.main.bundleIdentifier ?? "unknown"
        print("  - Bundle Identifier: \(bundleId)")
        
        // Check Info.plist entries
        let healthShareUsage = Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") as? String
        let healthKitUsage = Bundle.main.object(forInfoDictionaryKey: "NSHealthKitUsageDescription") as? String
        
        print("  - NSHealthShareUsageDescription: \(healthShareUsage != nil ? "✅ Present" : "❌ Missing")")
        print("  - NSHealthKitUsageDescription: \(healthKitUsage != nil ? "✅ Present" : "❌ Missing")")
        
        // Check current authorization statuses
        print("  - Current Authorization Statuses:")
        print("    • Step Count: \(healthStore.authorizationStatus(for: stepCountType).description)")
        print("    • Active Energy: \(healthStore.authorizationStatus(for: activeEnergyType).description)")
        print("    • Exercise Time: \(healthStore.authorizationStatus(for: exerciseTimeType).description)")
        print("    • Stand Hour: \(healthStore.authorizationStatus(for: standHourType).description)")
        print("    • Activity Summary: \(healthStore.authorizationStatus(for: HKObjectType.activitySummaryType()).description)")
        
        // Check if we can create the health store
        print("  - Health Store Creation: ✅ Success")
        
        // Check device capabilities
        if let deviceModel = getDeviceModel() {
            print("  - Device Model: \(deviceModel)")
        }
        
        print("🔍 End HealthKit Diagnostics")
    }
    
    private func getDeviceModel() -> String? {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machineMirror = Mirror(reflecting: systemInfo.machine)
        let identifier = machineMirror.children.reduce("") { identifier, element in
            guard let value = element.value as? Int8, value != 0 else { return identifier }
            return identifier + String(UnicodeScalar(UInt8(value)))
        }
        return identifier
    }
}