import SwiftUI
import CoreData
import Photos
import HealthKit
import CoreLocation
import PassKit
import UserNotifications
import BackgroundTasks

@main
struct dAIryApp: App {
    let persistenceController = PersistenceController.shared
    let backgroundTaskManager = BackgroundTaskManager()
    
    init() {
        // Setup background processing during app initialization
        backgroundTaskManager.setupBackgroundProcessing()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                    // Handle app becoming active - check for failed background tasks
                    Task {
                        await backgroundTaskManager.handleAppBecameActive()
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                    // Ensure background task is scheduled when app goes to background
                    backgroundTaskManager.scheduleNextBackgroundTask()
                }
        }
    }
}