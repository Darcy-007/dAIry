import SwiftUI
import HealthKit
import Photos
import CoreLocation

struct DiagnosticsView: View {
    @StateObject private var healthCollector = HealthDataCollector()
    @StateObject private var photosCollector = PhotosDataCollector()
    @StateObject private var locationCollector = LocationDataCollector()
    
    @State private var diagnosticResults: [String] = []
    
    var body: some View {
        NavigationView {
            List {
                Section("Diagnostic Results") {
                    if diagnosticResults.isEmpty {
                        Text("Tap 'Run Diagnostics' to check system status")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(diagnosticResults, id: \.self) { result in
                            Text(result)
                                .font(.system(.caption, design: .monospaced))
                        }
                    }
                }
                
                Section("Actions") {
                    Button("Run Diagnostics") {
                        runDiagnostics()
                    }
                    .buttonStyle(.borderedProminent)
                    
                    Button("Clear Results") {
                        diagnosticResults.removeAll()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .navigationTitle("Diagnostics")
        }
    }
    
    private func runDiagnostics() {
        diagnosticResults.removeAll()
        
        // HealthKit Diagnostics
        diagnosticResults.append("=== HEALTHKIT DIAGNOSTICS ===")
        diagnosticResults.append("Available: \(HKHealthStore.isHealthDataAvailable())")
        
        let bundleId = Bundle.main.bundleIdentifier ?? "unknown"
        diagnosticResults.append("Bundle ID: \(bundleId)")
        
        // Check Info.plist entries
        let healthShareUsage = Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") as? String
        let healthKitUsage = Bundle.main.object(forInfoDictionaryKey: "NSHealthKitUsageDescription") as? String
        
        diagnosticResults.append("NSHealthShareUsageDescription: \(healthShareUsage != nil ? "✅" : "❌")")
        diagnosticResults.append("NSHealthKitUsageDescription: \(healthKitUsage != nil ? "✅" : "❌")")
        
        // Current authorization statuses
        let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount)!
        let healthStore = HKHealthStore()
        
        diagnosticResults.append("Step Count Auth: \(healthStore.authorizationStatus(for: stepCountType).description)")
        
        // Photos Diagnostics
        diagnosticResults.append("")
        diagnosticResults.append("=== PHOTOS DIAGNOSTICS ===")
        let photosStatus = photosCollector.getPhotosAuthorizationStatus()
        diagnosticResults.append("Photos Auth: \(photosStatus.description)")
        
        // Location Diagnostics
        diagnosticResults.append("")
        diagnosticResults.append("=== LOCATION DIAGNOSTICS ===")
        let locationStatus = locationCollector.getLocationAuthorizationStatus()
        diagnosticResults.append("Location Auth: \(locationStatus.description)")
        
        // Device Info
        diagnosticResults.append("")
        diagnosticResults.append("=== DEVICE INFO ===")
        diagnosticResults.append("iOS Version: \(UIDevice.current.systemVersion)")
        diagnosticResults.append("Device Model: \(UIDevice.current.model)")
        
        // Entitlements check
        diagnosticResults.append("")
        diagnosticResults.append("=== ENTITLEMENTS CHECK ===")
        
        // Try to detect if HealthKit entitlement is present
        // This is indirect since we can't directly read entitlements at runtime
        let canCreateHealthStore = HKHealthStore.isHealthDataAvailable()
        diagnosticResults.append("Can create HealthStore: \(canCreateHealthStore)")
        
        // Run the full health diagnostics
        healthCollector.performDiagnostics()
    }
}

// Extensions for better descriptions
extension PHAuthorizationStatus {
    var description: String {
        switch self {
        case .notDetermined: return "notDetermined"
        case .restricted: return "restricted"
        case .denied: return "denied"
        case .authorized: return "authorized"
        case .limited: return "limited"
        @unknown default: return "unknown(\(rawValue))"
        }
    }
}

extension CLAuthorizationStatus {
    var description: String {
        switch self {
        case .notDetermined: return "notDetermined"
        case .restricted: return "restricted"
        case .denied: return "denied"
        case .authorizedAlways: return "authorizedAlways"
        case .authorizedWhenInUse: return "authorizedWhenInUse"
        @unknown default: return "unknown(\(rawValue))"
        }
    }
}

struct DiagnosticsView_Previews: PreviewProvider {
    static var previews: some View {
        DiagnosticsView()
    }
}