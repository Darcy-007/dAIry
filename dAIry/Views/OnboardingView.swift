import SwiftUI
import Photos
import HealthKit
import CoreLocation
import os.log

struct OnboardingView: View {
    @State private var currentStep = 0
    @State private var isCompleted = false
    @State private var permissionStates: [DataSource: PermissionState] = [:]
    
    @StateObject private var photosCollector = PhotosDataCollector()
    @StateObject private var healthCollector = HealthDataCollector()
    @StateObject private var locationCollector = LocationDataCollector()
    @StateObject private var transactionCollector = TransactionDataCollector()
    
    private let logger = Logger(subsystem: "com.dairy.app", category: "OnboardingView")
    
    private let onboardingSteps: [OnboardingStep] = [
        .welcome,
        .permissions,
        .photos,
        .health,
        .location,
        .wallet,
        .completion
    ]
    
    var body: some View {
        VStack {
            // Progress indicator
            ProgressView(value: Double(currentStep), total: Double(onboardingSteps.count - 1))
                .progressViewStyle(LinearProgressViewStyle())
                .padding(.horizontal)
                .padding(.top)
            
            // Main content
            TabView(selection: $currentStep) {
                ForEach(0..<onboardingSteps.count, id: \.self) { index in
                    stepView(for: onboardingSteps[index])
                        .tag(index)
                }
            }
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
            .animation(.easeInOut, value: currentStep)
        }
        .onAppear {
            initializePermissionStates()
            // Run diagnostics to help debug permission issues
            healthCollector.performDiagnostics()
        }
    }
    
    @ViewBuilder
    private func stepView(for step: OnboardingStep) -> some View {
        switch step {
        case .welcome:
            WelcomeStepView(onNext: nextStep)
        case .permissions:
            PermissionsOverviewStepView(onNext: nextStep)
        case .photos:
            PhotosPermissionStepView(
                permissionState: permissionStates[.photos] ?? .notRequested,
                onRequestPermission: { await requestPhotosPermission() },
                onNext: nextStep,
                onSkip: nextStep
            )
        case .health:
            HealthPermissionStepView(
                permissionState: permissionStates[.health] ?? .notRequested,
                onRequestPermission: { await requestHealthPermission() },
                onNext: nextStep,
                onSkip: nextStep
            )
        case .location:
            LocationPermissionStepView(
                permissionState: permissionStates[.location] ?? .notRequested,
                onRequestPermission: { await requestLocationPermission() },
                onNext: nextStep,
                onSkip: nextStep
            )
        case .wallet:
            WalletPermissionStepView(
                permissionState: permissionStates[.wallet] ?? .notRequested,
                onRequestPermission: { await requestWalletPermission() },
                onNext: nextStep,
                onSkip: nextStep
            )
        case .completion:
            CompletionStepView(
                permissionStates: permissionStates,
                onComplete: completeOnboarding
            )
        }
    }
    
    private func nextStep() {
        if currentStep < onboardingSteps.count - 1 {
            currentStep += 1
        }
    }
    
    private func completeOnboarding() {
        isCompleted = true
        // Save onboarding completion state
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        // Post notification to update ContentView
        NotificationCenter.default.post(name: .init("OnboardingCompleted"), object: nil)
        logger.info("Onboarding completed")
    }
    
    private func initializePermissionStates() {
        permissionStates[.photos] = getPhotosPermissionState()
        permissionStates[.health] = getHealthPermissionState()
        permissionStates[.location] = getLocationPermissionState()
        permissionStates[.wallet] = getWalletPermissionState()
    }
    
    // MARK: - Permission Request Methods
    
    private func requestPhotosPermission() async {
        let status = await photosCollector.requestPhotosPermission()
        await MainActor.run {
            permissionStates[.photos] = PermissionState.from(photosStatus: status)
        }
    }
    
    private func requestHealthPermission() async {
        logger.info("🎯 OnboardingView: Starting health permission request")
        let granted = await healthCollector.requestHealthPermissions()
        logger.info("🎯 OnboardingView: Health permission request completed with result: \(granted)")
        
        await MainActor.run {
            permissionStates[.health] = granted ? .granted : .denied
            logger.info("🎯 OnboardingView: Updated health permission state to: \(granted ? "granted" : "denied")")
        }
    }
    
    private func requestLocationPermission() async {
        let status = await locationCollector.requestLocationPermission()
        await MainActor.run {
            permissionStates[.location] = PermissionState.from(locationStatus: status)
        }
    }
    
    private func requestWalletPermission() async {
        let granted = await transactionCollector.requestWalletPermission()
        await MainActor.run {
            permissionStates[.wallet] = granted ? .granted : .denied
        }
    }
    
    // MARK: - Permission State Getters
    
    private func getPhotosPermissionState() -> PermissionState {
        return PermissionState.from(photosStatus: photosCollector.getPhotosAuthorizationStatus())
    }
    
    private func getHealthPermissionState() -> PermissionState {
        let isAvailable = healthCollector.isHealthDataAvailable()
        logger.info("🎯 OnboardingView: HealthKit availability check: \(isAvailable)")
        
        if !isAvailable {
            return .unavailable
        }
        
        // Check current authorization status
        let stepCountStatus = healthCollector.getStepCountAuthorizationStatus()
        logger.info("🎯 OnboardingView: Current step count authorization status: \(stepCountStatus.rawValue)")
        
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
    
    private func getLocationPermissionState() -> PermissionState {
        return PermissionState.from(locationStatus: locationCollector.getLocationAuthorizationStatus())
    }
    
    private func getWalletPermissionState() -> PermissionState {
        return transactionCollector.isApplePayAvailable() ? .notRequested : .unavailable
    }
}

// MARK: - Onboarding Steps

enum OnboardingStep: CaseIterable {
    case welcome
    case permissions
    case photos
    case health
    case location
    case wallet
    case completion
}

// MARK: - Permission State Extensions

extension PermissionState {
    var color: Color {
        switch self {
        case .notRequested:
            return .gray
        case .granted, .limited:
            return .green
        case .denied:
            return .red
        case .unavailable:
            return .orange
        }
    }
    
    static func from(photosStatus: PHAuthorizationStatus) -> PermissionState {
        switch photosStatus {
        case .notDetermined:
            return .notRequested
        case .authorized:
            return .granted
        case .denied, .restricted:
            return .denied
        case .limited:
            return .limited
        @unknown default:
            return .notRequested
        }
    }
    
    static func from(locationStatus: CLAuthorizationStatus) -> PermissionState {
        switch locationStatus {
        case .notDetermined:
            return .notRequested
        case .authorizedAlways, .authorizedWhenInUse:
            return .granted
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .notRequested
        }
    }
}

// MARK: - Step Views

struct WelcomeStepView: View {
    let onNext: () -> Void
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            Image(systemName: "book.closed")
                .font(.system(size: 80))
                .foregroundColor(.blue)
            
            VStack(spacing: 16) {
                Text("Welcome to dAIry")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                
                Text("Your AI-powered daily journal that automatically captures and narrates your day")
                    .font(.title3)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            Spacer()
            
            Button("Get Started") {
                onNext()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.bottom, 50)
        }
        .padding()
    }
}

struct PermissionsOverviewStepView: View {
    let onNext: () -> Void
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            Image(systemName: "lock.shield")
                .font(.system(size: 60))
                .foregroundColor(.green)
            
            VStack(spacing: 16) {
                Text("Privacy & Permissions")
                    .font(.title)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                
                Text("dAIry needs access to certain data to create your daily entries. We'll ask for permissions step by step and explain why each one is needed.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            VStack(alignment: .leading, spacing: 12) {
                PermissionInfoRow(icon: "photo", title: "Photos", description: "To include your photo of the day")
                PermissionInfoRow(icon: "heart", title: "Health", description: "To track your daily activity and steps")
                PermissionInfoRow(icon: "location", title: "Location", description: "To understand places you've visited")
                PermissionInfoRow(icon: "creditcard", title: "Wallet", description: "To include transaction summaries")
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
            
            Spacer()
            
            Button("Continue") {
                onNext()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.bottom, 50)
        }
        .padding()
    }
}

struct PermissionInfoRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}

struct PhotosPermissionStepView: View {
    let permissionState: PermissionState
    let onRequestPermission: () async -> Void
    let onNext: () -> Void
    let onSkip: () -> Void
    
    @State private var isRequesting = false
    
    var body: some View {
        PermissionStepView(
            icon: "photo",
            title: "Photos Access",
            description: "dAIry will select your most meaningful photo from each day to include in your diary entry. This helps create a visual story of your experiences.",
            permissionState: permissionState,
            onRequestPermission: {
                isRequesting = true
                await onRequestPermission()
                isRequesting = false
            },
            onNext: onNext,
            onSkip: onSkip,
            isRequesting: isRequesting
        )
    }
}

struct HealthPermissionStepView: View {
    let permissionState: PermissionState
    let onRequestPermission: () async -> Void
    let onNext: () -> Void
    let onSkip: () -> Void
    
    @State private var isRequesting = false
    
    var body: some View {
        PermissionStepView(
            icon: "heart",
            title: "Health Data Access",
            description: "Including your step count and activity data helps dAIry understand your daily movement and energy levels, creating more personalized entries.",
            permissionState: permissionState,
            onRequestPermission: {
                isRequesting = true
                await onRequestPermission()
                isRequesting = false
            },
            onNext: onNext,
            onSkip: onSkip,
            isRequesting: isRequesting
        )
    }
}

struct LocationPermissionStepView: View {
    let permissionState: PermissionState
    let onRequestPermission: () async -> Void
    let onNext: () -> Void
    let onSkip: () -> Void
    
    @State private var isRequesting = false
    
    var body: some View {
        PermissionStepView(
            icon: "location",
            title: "Location Access",
            description: "Location data helps dAIry understand the places you've visited throughout the day, adding context to your daily narrative.",
            permissionState: permissionState,
            onRequestPermission: {
                isRequesting = true
                await onRequestPermission()
                isRequesting = false
            },
            onNext: onNext,
            onSkip: onSkip,
            isRequesting: isRequesting
        )
    }
}

struct WalletPermissionStepView: View {
    let permissionState: PermissionState
    let onRequestPermission: () async -> Void
    let onNext: () -> Void
    let onSkip: () -> Void
    
    @State private var isRequesting = false
    
    var body: some View {
        PermissionStepView(
            icon: "creditcard",
            title: "Wallet Access",
            description: "Apple Pay transaction data helps dAIry understand your daily activities and spending patterns to create more complete diary entries.",
            permissionState: permissionState,
            onRequestPermission: {
                isRequesting = true
                await onRequestPermission()
                isRequesting = false
            },
            onNext: onNext,
            onSkip: onSkip,
            isRequesting: isRequesting
        )
    }
}

struct PermissionStepView: View {
    let icon: String
    let title: String
    let description: String
    let permissionState: PermissionState
    let onRequestPermission: () async -> Void
    let onNext: () -> Void
    let onSkip: () -> Void
    let isRequesting: Bool
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            VStack(spacing: 16) {
                Text(title)
                    .font(.title)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                
                Text(description)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            // Permission status
            if permissionState != .notRequested {
                HStack {
                    Circle()
                        .fill(permissionState.color)
                        .frame(width: 12, height: 12)
                    
                    Text(permissionState.displayText)
                        .font(.headline)
                        .foregroundColor(permissionState.color)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(8)
            }
            
            Spacer()
            
            VStack(spacing: 12) {
                if permissionState == .notRequested || permissionState == .denied {
                    Button(permissionState == .denied ? "Open Settings" : "Grant Permission") {
                        if permissionState == .denied {
                            openAppSettings()
                        } else {
                            Task {
                                await onRequestPermission()
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(isRequesting)
                    
                    if isRequesting {
                        ProgressView()
                            .scaleEffect(0.8)
                    }
                }
                
                Button(permissionState == .granted || permissionState == .limited ? "Continue" : "Skip for Now") {
                    if permissionState == .granted || permissionState == .limited {
                        onNext()
                    } else {
                        onSkip()
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding(.bottom, 50)
        }
        .padding()
    }
    
    private func openAppSettings() {
        if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(settingsUrl)
        }
    }
}

struct CompletionStepView: View {
    let permissionStates: [DataSource: PermissionState]
    let onComplete: () -> Void
    
    private var grantedCount: Int {
        permissionStates.values.filter { $0 == .granted || $0 == .limited }.count
    }
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundColor(.green)
            
            VStack(spacing: 16) {
                Text("Setup Complete!")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                
                Text("dAIry is ready to start creating your daily entries. Your first entry will be generated tonight at 11 PM.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            // Permission summary
            VStack(alignment: .leading, spacing: 8) {
                Text("Permissions Summary")
                    .font(.headline)
                    .padding(.bottom, 4)
                
                ForEach(DataSource.allCases, id: \.self) { source in
                    if let state = permissionStates[source] {
                        HStack {
                            Circle()
                                .fill(state.color)
                                .frame(width: 8, height: 8)
                            
                            Text(source.displayName)
                                .font(.body)
                            
                            Spacer()
                            
                            Text(state.displayText)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
            
            Spacer()
            
            Button("Start Using dAIry") {
                onComplete()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.bottom, 50)
        }
        .padding()
    }
}

// MARK: - Preview

struct OnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView()
    }
}