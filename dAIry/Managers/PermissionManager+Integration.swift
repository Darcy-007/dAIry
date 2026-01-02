import Foundation
import SwiftUI

// MARK: - Integration Example
//
// This file demonstrates how to integrate PermissionManager into the dAIry app.
// The PermissionManager should be created once and shared throughout the app.

/// Example: Creating a shared PermissionManager instance
extension PermissionManager {
    /// Creates a shared instance of PermissionManager with all required data collectors
    /// This should be called once during app initialization
    static func createShared() -> PermissionManager {
        let photosCollector = PhotosDataCollector()
        let healthCollector = HealthDataCollector()
        let locationCollector = LocationDataCollector()
        let transactionCollector = TransactionDataCollector()
        
        return PermissionManager(
            photosCollector: photosCollector,
            healthCollector: healthCollector,
            locationCollector: locationCollector,
            transactionCollector: transactionCollector
        )
    }
}

// MARK: - SwiftUI Environment Integration

/// Environment key for PermissionManager
struct PermissionManagerKey: EnvironmentKey {
    static let defaultValue: PermissionManager = .createShared()
}

extension EnvironmentValues {
    var permissionManager: PermissionManager {
        get { self[PermissionManagerKey.self] }
        set { self[PermissionManagerKey.self] = newValue }
    }
}

// MARK: - Usage in Views

/*
 
 Example 1: Using PermissionManager in ContentView
 
 struct ContentView: View {
     @Environment(\.permissionManager) var permissionManager
     
     var body: some View {
         VStack {
             if permissionManager.hasAnyPermissions {
                 EntryListView()
             } else {
                 OnboardingView()
             }
         }
         .onAppear {
             permissionManager.refreshAllPermissionStates()
         }
     }
 }
 
 
 Example 2: Using PermissionManager in OnboardingView
 
 struct OnboardingView: View {
     @Environment(\.permissionManager) var permissionManager
     
     var body: some View {
         VStack {
             Text("Grant Permissions")
             
             Button("Request All Permissions") {
                 Task {
                     await permissionManager.requestAllPermissions()
                 }
             }
             
             // Show permission status
             ForEach(DataSource.allCases, id: \.self) { source in
                 HStack {
                     Text(source.displayName)
                     Spacer()
                     if let state = permissionManager.permissionStates[source] {
                         Text(state.displayText)
                             .foregroundColor(state.color)
                     }
                 }
             }
         }
     }
 }
 
 
 Example 3: Using PermissionManager in DataCollectionManager
 
 class DataCollectionManager {
     private let permissionManager: PermissionManager
     
     init(permissionManager: PermissionManager) {
         self.permissionManager = permissionManager
     }
     
     func collectDailyData(for date: Date) async throws -> DailyDataBundle {
         // Get available data sources
         let availableSources = permissionManager.getAvailableDataSources()
         
         // Collect data only from available sources
         var photoOfTheDay: PHAsset? = nil
         var stepCount: Int = 0
         var locations: [CLLocation] = []
         var transactions: [PKPayment] = []
         
         if availableSources.contains(.photos) {
             // Collect photos
         }
         
         if availableSources.contains(.health) {
             // Collect health data
         }
         
         if availableSources.contains(.location) {
             // Collect location data
         }
         
         if availableSources.contains(.wallet) {
             // Collect transaction data
         }
         
         return DailyDataBundle(
             date: date,
             photoOfTheDay: photoOfTheDay,
             stepCount: stepCount,
             activitySummary: nil,
             locations: locations,
             transactions: transactions
         )
     }
 }
 
 
 Example 4: Updating dAIryApp.swift to provide PermissionManager
 
 @main
 struct dAIryApp: App {
     let persistenceController = PersistenceController.shared
     let backgroundTaskManager = BackgroundTaskManager()
     let permissionManager = PermissionManager.createShared()
     
     var body: some Scene {
         WindowGroup {
             ContentView()
                 .environment(\.managedObjectContext, persistenceController.container.viewContext)
                 .environment(\.permissionManager, permissionManager)
         }
     }
 }
 
 */
