# Design Document

## Overview

dAIry is an iOS application built using SwiftUI and UIKit that automatically generates daily journal entries by collecting data from multiple iOS frameworks and processing it through the Anthropic Claude 4.5 API. The app operates on a scheduled basis (11 PM daily) to create personalized narratives from the user's digital footprint.

## Architecture

### High-Level Architecture

```mermaid
graph TB
    A[iOS App] --> B[Data Collection Layer]
    B --> C[Photos Framework]
    B --> D[HealthKit]
    B --> E[Core Location]
    B --> F[PassKit/Wallet]
    
    A --> G[AI Processing Layer]
    G --> H[Claude 4.5 API]
    
    A --> I[Storage Layer]
    I --> J[Core Data]
    
    A --> K[Notification Layer]
    K --> L[User Notifications Framework]
    
    A --> M[Background Processing]
    M --> N[Background App Refresh]
```

### Core Components

1. **Data Collection Manager**: Orchestrates data gathering from all sources
2. **AI Narrative Generator**: Handles Claude API integration and prompt engineering
3. **Entry Storage Manager**: Manages local data persistence with Core Data
4. **Notification Manager**: Handles push notifications and scheduling
5. **Permission Manager**: Manages user permissions for all data sources
6. **Background Task Manager**: Handles scheduled background processing

## Components and Interfaces

### Data Collection Layer

#### PhotosDataCollector
```swift
protocol PhotosDataCollectorProtocol {
    func getPhotoOfTheDay(for date: Date) async throws -> PHAsset?
    func requestPhotosPermission() async -> PHAuthorizationStatus
}
```

#### HealthDataCollector
```swift
protocol HealthDataCollectorProtocol {
    func getStepCount(for date: Date) async throws -> Int
    func getActivitySummary(for date: Date) async throws -> HKActivitySummary?
    func requestHealthPermissions() async -> Bool
}
```

#### LocationDataCollector
```swift
protocol LocationDataCollectorProtocol {
    func getSignificantLocations(for date: Date) async throws -> [CLLocation]
    func requestLocationPermission() async -> CLAuthorizationStatus
}
```

#### TransactionDataCollector
```swift
protocol TransactionDataCollectorProtocol {
    func getTransactions(for date: Date) async throws -> [PKPaymentTransaction]
    func requestWalletPermission() async -> Bool
}
```

### AI Processing Layer

#### ClaudeAPIService
```swift
protocol ClaudeAPIServiceProtocol {
    func generateDairyEntry(from data: DailyDataBundle) async throws -> String
    func formatPrompt(from data: DailyDataBundle) -> String
}
```

#### DailyDataBundle
```swift
struct DailyDataBundle {
    let date: Date
    let photoOfTheDay: PHAsset?
    let stepCount: Int
    let activitySummary: HKActivitySummary?
    let locations: [CLLocation]
    let transactions: [PKPaymentTransaction]
}
```

### Storage Layer

#### DairyEntry (Core Data Entity)
```swift
@objc(DairyEntry)
public class DairyEntry: NSManagedObject {
    @NSManaged public var date: Date
    @NSManaged public var narrative: String
    @NSManaged public var photoAssetID: String?
    @NSManaged public var stepCount: Int32
    @NSManaged public var createdAt: Date
}
```

#### EntryStorageManager
```swift
protocol EntryStorageManagerProtocol {
    func saveEntry(_ entry: DairyEntry) async throws
    func fetchEntries() async throws -> [DairyEntry]
    func fetchEntry(for date: Date) async throws -> DairyEntry?
}
```

### User Interface Layer

#### Main Views (SwiftUI)
- **EntryListView**: Displays chronological list of diary entries
- **EntryDetailView**: Shows full narrative and photo for a specific day
- **OnboardingView**: Handles initial setup and permissions
- **SettingsView**: Basic app settings and permission status

## Data Models

### Core Data Schema

```
DairyEntry
├── date: Date (Primary Key)
├── narrative: String
├── photoAssetID: String? (Photos Framework identifier)
├── stepCount: Int32
├── createdAt: Date
└── rawDataJSON: String? (Backup of original collected data)
```

### API Models

#### Claude API Request
```swift
struct ClaudeRequest {
    let model: String = "claude-3-5-sonnet-20241022"
    let maxTokens: Int = 1000
    let messages: [ClaudeMessage]
}

struct ClaudeMessage {
    let role: String
    let content: String
}
```

#### Claude API Response
```swift
struct ClaudeResponse {
    let content: [ClaudeContent]
    let usage: ClaudeUsage
}

struct ClaudeContent {
    let type: String
    let text: String
}
```

## Error Handling

### Error Types
```swift
enum DairyError: Error {
    case permissionDenied(source: DataSource)
    case dataCollectionFailed(source: DataSource, underlying: Error)
    case apiError(ClaudeAPIError)
    case storageError(Error)
    case backgroundTaskFailed
}

enum DataSource {
    case photos, health, location, wallet
}

enum ClaudeAPIError: Error {
    case networkError(Error)
    case invalidResponse
    case rateLimited
    case authenticationFailed
}
```

### Error Recovery Strategies
1. **Permission Errors**: Graceful degradation with partial data
2. **API Errors**: Retry with exponential backoff, fallback to cached templates
3. **Data Collection Errors**: Continue with available data sources
4. **Background Task Errors**: Retry on next app activation

## Testing Strategy

### Unit Testing
- **Data Collectors**: Mock framework responses, test data parsing
- **Claude API Service**: Mock API responses, test prompt generation
- **Storage Manager**: Test Core Data operations with in-memory store
- **Permission Manager**: Test permission state handling

### Integration Testing
- **End-to-End Flow**: Test complete data collection → AI processing → storage cycle
- **Background Processing**: Test scheduled task execution
- **Permission Flows**: Test various permission combinations

### UI Testing
- **Entry List Navigation**: Test scrolling and entry selection
- **Onboarding Flow**: Test permission request sequence
- **Notification Handling**: Test notification tap behavior

## Security and Privacy

### Data Protection
- All collected data stored locally using Core Data with encryption
- Photos accessed via PHAsset identifiers, not direct image data
- Health data accessed with minimal required permissions
- Location data aggregated to significant locations only

### API Security
- Claude API key stored in iOS Keychain
- Network requests use certificate pinning
- API responses validated before processing

### User Privacy
- Clear permission explanations during onboarding
- Granular permission handling (app continues with partial data)
- No data transmitted to third parties except Claude API for processing
- User can view and delete stored entries

## Performance Considerations

### Background Processing
- Use BGAppRefreshTask for scheduled daily processing
- Implement efficient data collection with minimal battery impact
- Cache frequently accessed data to reduce API calls

### Memory Management
- Lazy loading of diary entries in list view
- Efficient image handling using PHImageManager
- Proper cleanup of background tasks and network requests

### Network Optimization
- Batch API requests when possible
- Implement request caching for repeated prompts
- Handle offline scenarios gracefully