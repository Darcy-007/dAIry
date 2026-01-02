import SwiftUI
import Photos
import HealthKit
import CoreLocation
import os.log

struct SettingsView: View {
    @StateObject private var photosCollector = PhotosDataCollector()
    @StateObject private var healthCollector = HealthDataCollector()
    @StateObject private var locationCollector = LocationDataCollector()
    @StateObject private var transactionCollector = TransactionDataCollector()
    
    @State private var permissionStates: [DataSource: PermissionState] = [:]
    @State private var showingPermissionAlert = false
    @State private var selectedPermissionSource: DataSource?
    
    private let logger = Logger(subsystem: "com.dairy.app", category: "SettingsView")
    
    var body: some View {
        NavigationView {
            List {
                // App Information Section
                Section {
                    appInfoSection
                }
                
                // Permissions Section
                Section("Data Permissions") {
                    permissionsSection
                }
                
                // About Section
                Section("About") {
                    aboutSection
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                refreshPermissionStates()
            }
            .alert("Permission Required", isPresented: $showingPermissionAlert) {
                Button("Open Settings") {
                    openAppSettings()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                if let source = selectedPermissionSource {
                    Text("To enable \(source.displayName) access, please go to Settings > Privacy & Security > \(source.displayName) and enable access for dAIry.")
                }
            }
        }
    }
    
    // MARK: - App Information Section
    
    private var appInfoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "book.closed")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("dAIry")
                        .font(.title3)
                        .fontWeight(.semibold)
                    
                    Text("AI-Powered Daily Journal")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Text(appVersion)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Text("Automatically generates personalized daily journal entries using AI analysis of your photos, health data, location, and transactions.")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 4)
        }
        .padding(.vertical, 8)
    }
    
    // MARK: - Permissions Section
    
    private var permissionsSection: some View {
        ForEach(DataSource.allCases, id: \.self) { source in
            PermissionRowView(
                source: source,
                state: permissionStates[source] ?? .notRequested,
                onTap: {
                    handlePermissionTap(for: source)
                }
            )
        }
    }
    
    // MARK: - About Section
    
    private var aboutSection: some View {
        Group {
            NavigationLink(destination: PrivacyPolicyView()) {
                Label("Privacy Policy", systemImage: "hand.raised")
            }
            
            NavigationLink(destination: DataUsageView()) {
                Label("How We Use Your Data", systemImage: "info.circle")
            }
            
            Button(action: {
                openAppSettings()
            }) {
                Label("App Settings", systemImage: "gear")
                    .foregroundColor(.primary)
            }
            
            Button(action: {
                resetOnboarding()
            }) {
                Label("Reset Onboarding", systemImage: "arrow.clockwise")
                    .foregroundColor(.orange)
            }
            
            NavigationLink(destination: DiagnosticsView()) {
                Label("System Diagnostics", systemImage: "stethoscope")
                    .foregroundColor(.blue)
            }
        }
    }
    
    // MARK: - Helper Properties
    
    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(version) (\(build))"
    }
    
    // MARK: - Methods
    
    private func refreshPermissionStates() {
        permissionStates[.photos] = PermissionState.from(photosStatus: photosCollector.getPhotosAuthorizationStatus())
        permissionStates[.health] = healthCollector.isHealthDataAvailable() ? getHealthPermissionState() : .unavailable
        permissionStates[.location] = PermissionState.from(locationStatus: locationCollector.getLocationAuthorizationStatus())
        permissionStates[.wallet] = transactionCollector.isApplePayAvailable() ? getWalletPermissionState() : .unavailable
    }
    
    private func getHealthPermissionState() -> PermissionState {
        // HealthKit doesn't provide a direct way to check authorization status
        // We'll assume it's granted if HealthKit is available and we can request data
        return .notRequested // This would need to be implemented based on actual usage
    }
    
    private func getWalletPermissionState() -> PermissionState {
        // Similar to HealthKit, wallet permissions are implicit
        return transactionCollector.isApplePayAvailable() ? .granted : .unavailable
    }
    
    private func handlePermissionTap(for source: DataSource) {
        let currentState = permissionStates[source] ?? .notRequested
        
        switch currentState {
        case .denied, .notRequested:
            selectedPermissionSource = source
            showingPermissionAlert = true
        case .granted, .limited:
            // Already granted, show info about current status
            break
        case .unavailable:
            // Show info about why it's unavailable
            break
        }
    }
    
    private func openAppSettings() {
        if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(settingsUrl)
        }
    }
    
    private func resetOnboarding() {
        UserDefaults.standard.set(false, forKey: "hasCompletedOnboarding")
        logger.info("Onboarding reset - user will see onboarding flow on next app launch")
    }
}

// MARK: - Permission Row View

struct PermissionRowView: View {
    let source: DataSource
    let state: PermissionState
    let onTap: () -> Void
    
    private var iconName: String {
        switch source {
        case .photos:
            return "photo"
        case .health:
            return "heart"
        case .location:
            return "location"
        case .wallet:
            return "creditcard"
        }
    }
    
    private var description: String {
        switch source {
        case .photos:
            return "Access to select daily photos"
        case .health:
            return "Step count and activity data"
        case .location:
            return "Location history for context"
        case .wallet:
            return "Apple Pay transaction summaries"
        }
    }
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: iconName)
                    .font(.title3)
                    .foregroundColor(.blue)
                    .frame(width: 24)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(source.displayName)
                        .font(.body)
                        .foregroundColor(.primary)
                    
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(state.color)
                            .frame(width: 8, height: 8)
                        
                        Text(state.displayText)
                            .font(.caption)
                            .foregroundColor(state.color)
                    }
                    
                    if state == .denied || state == .notRequested {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Supporting Views

struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Privacy Policy")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Group {
                    privacySection(
                        title: "Data Collection",
                        content: "dAIry collects data from your device including photos, health information, location data, and transaction history to generate personalized diary entries. All data processing happens locally on your device and through secure API calls to Google's Gemini AI service."
                    )
                    
                    privacySection(
                        title: "Data Storage",
                        content: "Your diary entries and associated metadata are stored locally on your device using Core Data with encryption. We do not store your personal data on external servers beyond what's necessary for AI processing."
                    )
                    
                    privacySection(
                        title: "Data Sharing",
                        content: "Your data is only shared with Google's Gemini AI service for the purpose of generating diary entries. No data is shared with other third parties or used for advertising purposes."
                    )
                    
                    privacySection(
                        title: "Your Rights",
                        content: "You can revoke permissions at any time through iOS Settings. You can also delete all stored diary entries by deleting the app. We respect your privacy choices and provide granular control over data access."
                    )
                }
            }
            .padding()
        }
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func privacySection(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .fontWeight(.semibold)
            
            Text(content)
                .font(.body)
                .foregroundColor(.secondary)
        }
    }
}

struct DataUsageView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("How We Use Your Data")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Group {
                    dataUsageSection(
                        icon: "photo",
                        title: "Photos",
                        description: "We analyze your photo library to select the most representative photo from each day. Photos are processed locally and only metadata is used for AI analysis."
                    )
                    
                    dataUsageSection(
                        icon: "heart",
                        title: "Health Data",
                        description: "Step counts and activity summaries help create context about your daily movement and energy levels in your diary entries."
                    )
                    
                    dataUsageSection(
                        icon: "location",
                        title: "Location",
                        description: "Significant location data helps understand the places you've visited, adding geographical context to your daily narrative."
                    )
                    
                    dataUsageSection(
                        icon: "creditcard",
                        title: "Transactions",
                        description: "Apple Pay transaction summaries (without sensitive details) help understand your daily activities and spending patterns."
                    )
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("AI Processing")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("All collected data is formatted into a prompt and sent to Google's Gemini AI service to generate your personalized diary entry. The AI creates a narrative that connects your daily activities into a coherent story.")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle("Data Usage")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func dataUsageSection(icon: String, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Text(description)
                    .font(.body)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Preview

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}