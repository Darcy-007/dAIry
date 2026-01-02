# PermissionManager Usage Guide

## Overview

The `PermissionManager` provides a centralized interface for managing all app permissions. It handles permission requests, status monitoring, and graceful degradation when permissions are denied.

## Basic Usage

### Initialization

```swift
// Create data collectors
let photosCollector = PhotosDataCollector()
let healthCollector = HealthDataCollector()
let locationCollector = LocationDataCollector()
let transactionCollector = TransactionDataCollector()

// Initialize PermissionManager
let permissionManager = PermissionManager(
    photosCollector: photosCollector,
    healthCollector: healthCollector,
    locationCollector: locationCollector,
    transactionCollector: transactionCollector
)
```

### Requesting Permissions

```swift
// Request a single permission
Task {
    let state = await permissionManager.requestPermission(for: .photos)
    print("Photos permission: \(state.displayText)")
}

// Request all permissions
Task {
    let states = await permissionManager.requestAllPermissions()
    print("All permissions requested: \(states)")
}
```

### Checking Permission Status

```swift
// Check if a specific permission is granted
if permissionManager.isPermissionGranted(for: .health) {
    // Proceed with health data collection
}

// Get all available data sources
let availableSources = permissionManager.getAvailableDataSources()
print("Available sources: \(availableSources)")

// Get unavailable data sources
let unavailableSources = permissionManager.getUnavailableDataSources()
print("Unavailable sources: \(unavailableSources)")
```

### Graceful Degradation

```swift
// Check if app can function with current permissions
if permissionManager.canFunctionWithCurrentPermissions() {
    // At least one data source is available
    print("App can function with: \(permissionManager.getAvailableDataSources())")
} else {
    // No permissions granted
    if let message = permissionManager.getMissingPermissionsMessage() {
        print(message)
    }
}
```

### Monitoring Permission Changes

```swift
// Observe permission state changes
permissionManager.$permissionStates
    .sink { states in
        print("Permission states updated: \(states)")
    }
    .store(in: &cancellables)

// Observe if all permissions are granted
permissionManager.$hasAllRequiredPermissions
    .sink { hasAll in
        if hasAll {
            print("All permissions granted!")
        }
    }
    .store(in: &cancellables)

// Observe if any permissions are granted
permissionManager.$hasAnyPermissions
    .sink { hasAny in
        if hasAny {
            print("At least one permission granted")
        }
    }
    .store(in: &cancellables)
```

### Opening Settings

```swift
// Direct user to app settings to change permissions
permissionManager.openAppSettings()
```

### Convenience Properties

```swift
// Get a summary of all permission states
print(permissionManager.permissionSummary)
// Output: "Photos: Granted, Health: Denied, Location: Granted, Wallet: Unavailable"

// Check if onboarding should be shown
if permissionManager.shouldShowOnboarding {
    // Show onboarding flow
}
```

## Integration with SwiftUI

### Using in a View

```swift
struct ContentView: View {
    @StateObject private var permissionManager: PermissionManager
    
    init() {
        let photosCollector = PhotosDataCollector()
        let healthCollector = HealthDataCollector()
        let locationCollector = LocationDataCollector()
        let transactionCollector = TransactionDataCollector()
        
        _permissionManager = StateObject(wrappedValue: PermissionManager(
            photosCollector: photosCollector,
            healthCollector: healthCollector,
            locationCollector: locationCollector,
            transactionCollector: transactionCollector
        ))
    }
    
    var body: some View {
        VStack {
            if permissionManager.hasAnyPermissions {
                Text("Ready to collect data!")
            } else {
                Button("Request Permissions") {
                    Task {
                        await permissionManager.requestAllPermissions()
                    }
                }
            }
            
            // Show available data sources
            ForEach(permissionManager.getAvailableDataSources(), id: \.self) { source in
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text(source.displayName)
                }
            }
        }
    }
}
```

## Best Practices

1. **Single Instance**: Create one instance of `PermissionManager` and share it throughout your app using dependency injection or environment objects.

2. **Refresh on App Activation**: The manager automatically refreshes permission states when the app becomes active, but you can manually refresh if needed:
   ```swift
   permissionManager.refreshAllPermissionStates()
   ```

3. **Handle Graceful Degradation**: Always check which data sources are available and adapt your app's functionality accordingly:
   ```swift
   let availableSources = permissionManager.getAvailableDataSources()
   if availableSources.contains(.photos) {
       // Include photo in diary entry
   }
   if availableSources.contains(.health) {
       // Include health data in diary entry
   }
   // Continue with available data sources
   ```

4. **User Communication**: Use the provided message methods to inform users about missing permissions:
   ```swift
   if let message = permissionManager.getMissingPermissionsMessage() {
       // Show alert or banner with the message
   }
   ```

5. **Settings Integration**: Make it easy for users to grant permissions by providing a direct link to settings:
   ```swift
   Button("Enable Permissions") {
       permissionManager.openAppSettings()
   }
   ```

## Requirements Validation

This implementation satisfies the following requirements:

- **4.1**: Centralized permission checking and requesting for all data sources
- **4.2**: Graceful degradation when permissions are denied (app continues with available data)
- **4.3**: Permission status monitoring with automatic updates
- **4.4**: Clear user communication about permission states
- **4.5**: Easy access to system settings for permission changes
