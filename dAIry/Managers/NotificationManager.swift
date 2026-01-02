import Foundation
import UserNotifications
import UIKit

/// Manager responsible for handling all notification-related functionality
/// including permission requests, scheduling, and content generation
class NotificationManager: NSObject, ObservableObject {
    
    // MARK: - Properties
    
    static let shared = NotificationManager()
    
    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined
    
    private let notificationCenter = UNUserNotificationCenter.current()
    
    // Notification identifiers
    private struct NotificationIdentifiers {
        static let dailyEntry = "daily_entry_completion"
        static let categoryId = "DAIRY_ENTRY_CATEGORY"
    }
    
    // MARK: - Initialization
    
    override init() {
        super.init()
        notificationCenter.delegate = self
        setupNotificationCategories()
        checkAuthorizationStatus()
    }
    
    // MARK: - Permission Management
    
    /// Request notification permissions from the user
    /// - Returns: Boolean indicating if permission was granted
    @MainActor
    func requestNotificationPermission() async -> Bool {
        do {
            let granted = try await notificationCenter.requestAuthorization(
                options: [.alert, .sound, .badge]
            )
            
            await updateAuthorizationStatus()
            return granted
        } catch {
            print("Failed to request notification permission: \(error)")
            return false
        }
    }
    
    /// Check current notification authorization status
    private func checkAuthorizationStatus() {
        Task { @MainActor in
            await updateAuthorizationStatus()
        }
    }
    
    /// Update the current authorization status
    @MainActor
    private func updateAuthorizationStatus() async {
        let settings = await notificationCenter.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }
    
    // MARK: - Notification Scheduling
    
    /// Schedule a notification for daily entry completion
    /// - Parameters:
    ///   - entryPreview: Preview text of the generated diary entry
    ///   - date: The date the entry was generated for
    func scheduleDailyEntryNotification(entryPreview: String, for date: Date) async {
        // Check if notifications are authorized
        let settings = await notificationCenter.notificationSettings()
        guard settings.authorizationStatus == .authorized else {
            print("Notifications not authorized, skipping notification")
            return
        }
        
        // Create notification content
        let content = createNotificationContent(
            entryPreview: entryPreview,
            date: date
        )
        
        // Create immediate trigger (for when entry is just completed)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        
        // Create notification request
        let request = UNNotificationRequest(
            identifier: "\(NotificationIdentifiers.dailyEntry)_\(date.timeIntervalSince1970)",
            content: content,
            trigger: trigger
        )
        
        do {
            try await notificationCenter.add(request)
            print("Daily entry notification scheduled for \(date)")
        } catch {
            print("Failed to schedule notification: \(error)")
        }
    }
    
    /// Schedule a notification for a specific time (used for testing or manual triggers)
    /// - Parameters:
    ///   - entryPreview: Preview text of the generated diary entry
    ///   - date: The date the entry was generated for
    ///   - scheduledTime: When to deliver the notification
    func scheduleNotification(entryPreview: String, for date: Date, at scheduledTime: Date) async {
        let settings = await notificationCenter.notificationSettings()
        guard settings.authorizationStatus == .authorized else {
            print("Notifications not authorized, skipping notification")
            return
        }
        
        let content = createNotificationContent(
            entryPreview: entryPreview,
            date: date
        )
        
        // Create date-based trigger
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: scheduledTime)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        
        let request = UNNotificationRequest(
            identifier: "\(NotificationIdentifiers.dailyEntry)_\(date.timeIntervalSince1970)",
            content: content,
            trigger: trigger
        )
        
        do {
            try await notificationCenter.add(request)
            print("Notification scheduled for \(scheduledTime)")
        } catch {
            print("Failed to schedule notification: \(error)")
        }
    }
    
    // MARK: - Notification Content Creation
    
    /// Create notification content with entry preview
    /// - Parameters:
    ///   - entryPreview: Preview text of the diary entry
    ///   - date: The date the entry was generated for
    /// - Returns: Configured UNMutableNotificationContent
    private func createNotificationContent(entryPreview: String, date: Date) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        
        // Format the date for display
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        let formattedDate = dateFormatter.string(from: date)
        
        // Set notification content
        content.title = "Your Daily Entry is Ready"
        content.subtitle = "Entry for \(formattedDate)"
        
        // Create preview text (limit to reasonable length)
        let preview = createPreviewText(from: entryPreview)
        content.body = preview
        
        // Set category for actions
        content.categoryIdentifier = NotificationIdentifiers.categoryId
        
        // Add sound
        content.sound = .default
        
        // Set badge (could be count of unread entries)
        content.badge = 1
        
        // Add user info for handling notification taps
        content.userInfo = [
            "entryDate": date.timeIntervalSince1970,
            "type": "daily_entry"
        ]
        
        return content
    }
    
    /// Create a preview text from the full entry narrative
    /// - Parameter fullText: The complete diary entry text
    /// - Returns: Truncated preview suitable for notifications
    private func createPreviewText(from fullText: String) -> String {
        let maxLength = 100
        
        // Clean up the text (remove extra whitespace, newlines)
        let cleanedText = fullText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
        
        if cleanedText.count <= maxLength {
            return cleanedText
        }
        
        // Truncate at word boundary
        let truncated = String(cleanedText.prefix(maxLength))
        if let lastSpace = truncated.lastIndex(of: " ") {
            return String(truncated[..<lastSpace]) + "..."
        }
        
        return truncated + "..."
    }
    
    // MARK: - Notification Categories and Actions
    
    /// Set up notification categories and actions
    private func setupNotificationCategories() {
        // Define actions for diary entries
        let viewAction = UNNotificationAction(
            identifier: "VIEW_ENTRY",
            title: "View Entry",
            options: [.foreground]
        )
        
        let dismissAction = UNNotificationAction(
            identifier: "DISMISS",
            title: "Dismiss",
            options: []
        )
        
        // Define actions for error notifications
        let openAppAction = UNNotificationAction(
            identifier: "OPEN_APP",
            title: "Open App",
            options: [.foreground]
        )
        
        let settingsAction = UNNotificationAction(
            identifier: "OPEN_SETTINGS",
            title: "Settings",
            options: [.foreground]
        )
        
        // Create categories
        let diaryCategory = UNNotificationCategory(
            identifier: NotificationIdentifiers.categoryId,
            actions: [viewAction, dismissAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        
        let errorCategory = UNNotificationCategory(
            identifier: "ERROR_NOTIFICATION",
            actions: [openAppAction, settingsAction, dismissAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        
        // Register categories
        notificationCenter.setNotificationCategories([diaryCategory, errorCategory])
    }
    
    // MARK: - Notification Management
    
    /// Remove all pending notifications
    func removeAllPendingNotifications() {
        notificationCenter.removeAllPendingNotificationRequests()
    }
    
    /// Remove delivered notifications
    func removeAllDeliveredNotifications() {
        notificationCenter.removeAllDeliveredNotifications()
    }
    
    /// Remove specific notification by date
    /// - Parameter date: The date of the entry notification to remove
    func removeNotification(for date: Date) {
        let identifier = "\(NotificationIdentifiers.dailyEntry)_\(date.timeIntervalSince1970)"
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [identifier])
        notificationCenter.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
    
    /// Get pending notification requests (for debugging/testing)
    func getPendingNotifications() async -> [UNNotificationRequest] {
        return await notificationCenter.pendingNotificationRequests()
    }
    
    // MARK: - Additional Notification Methods for BackgroundTaskManager
    
    /// Send notification when diary generation is complete
    /// - Parameters:
    ///   - title: The notification title
    ///   - body: The notification body
    ///   - entryDate: The date of the diary entry
    func sendDiaryCompletionNotification(title: String, body: String, entryDate: Date) async {
        await scheduleDailyEntryNotification(entryPreview: body, for: entryDate)
    }
    
    /// Send notification when a retry succeeds
    func sendRetrySuccessNotification() async {
        let content = UNMutableNotificationContent()
        content.title = "Diary Generated Successfully"
        content.body = "Your diary entry has been generated after a retry."
        content.sound = .default
        content.badge = 1
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "retry_success_\(Date().timeIntervalSince1970)",
            content: content,
            trigger: trigger
        )
        
        do {
            try await notificationCenter.add(request)
            print("Retry success notification sent")
        } catch {
            print("Failed to send retry success notification: \(error)")
        }
    }
    
    /// Send error notification to user
    /// - Parameters:
    ///   - title: The error notification title
    ///   - body: The error notification body
    func sendErrorNotification(title: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.badge = 1
        
        // Add category for error notifications
        content.categoryIdentifier = "ERROR_NOTIFICATION"
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "error_\(Date().timeIntervalSince1970)",
            content: content,
            trigger: trigger
        )
        
        do {
            try await notificationCenter.add(request)
            print("Error notification sent: \(title)")
        } catch {
            print("Failed to send error notification: \(error)")
        }
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationManager: UNUserNotificationCenterDelegate {
    
    /// Handle notification when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show notification even when app is in foreground
        completionHandler([.banner, .sound, .badge])
    }
    
    /// Handle notification tap/action
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        
        switch response.actionIdentifier {
        case "VIEW_ENTRY":
            handleViewEntryAction(userInfo: userInfo)
        case UNNotificationDefaultActionIdentifier:
            // User tapped the notification itself
            if userInfo["type"] as? String == "daily_entry" {
                handleViewEntryAction(userInfo: userInfo)
            } else {
                // For error notifications, just open the app
                handleOpenAppAction()
            }
        case "OPEN_APP":
            handleOpenAppAction()
        case "OPEN_SETTINGS":
            handleOpenSettingsAction()
        case "DISMISS":
            // User dismissed the notification
            break
        default:
            break
        }
        
        completionHandler()
    }
    
    /// Handle the view entry action from notification
    /// - Parameter userInfo: User info from the notification
    private func handleViewEntryAction(userInfo: [AnyHashable: Any]) {
        guard let entryDateInterval = userInfo["entryDate"] as? TimeInterval else {
            print("No entry date found in notification user info")
            return
        }
        
        let entryDate = Date(timeIntervalSince1970: entryDateInterval)
        
        // Post notification for the app to handle navigation
        NotificationCenter.default.post(
            name: .navigateToEntry,
            object: nil,
            userInfo: ["entryDate": entryDate]
        )
    }
    
    /// Handle the open app action from error notifications
    private func handleOpenAppAction() {
        // Post notification for the app to handle opening
        NotificationCenter.default.post(
            name: .openApp,
            object: nil
        )
    }
    
    /// Handle the open settings action from error notifications
    private func handleOpenSettingsAction() {
        // Post notification for the app to handle opening settings
        NotificationCenter.default.post(
            name: .openSettings,
            object: nil
        )
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let navigateToEntry = Notification.Name("navigateToEntry")
    static let openApp = Notification.Name("openApp")
    static let openSettings = Notification.Name("openSettings")
}