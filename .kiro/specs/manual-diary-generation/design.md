# Design Document: Manual Diary Generation

## Overview

This document outlines the design for adding a manual diary generation feature to the dAIry iOS app. The feature allows users to trigger on-demand collection of their daily data (photos, health metrics, location, and wallet transactions) and generate a diary entry using the Gemini API, without waiting for the automatic 11 PM background generation.

### Goals

- Add a prominent "Generate Today's Entry" button to the entry list view
- Implement manual data collection and diary generation workflow
- Provide clear loading states and progress feedback
- Handle errors gracefully with user-friendly messages
- Prevent duplicate entries with confirmation dialogs
- Validate permissions before starting generation
- Ensure seamless integration with existing architecture

### Non-Goals

- Modifying the automatic 11 PM background generation
- Changing the data collection or API service implementations
- Adding generation for past dates (only today's date)
- Implementing batch generation for multiple dates
- Adding customization options for diary entry style

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      EntryListView                           │
│  - Display entries list                                      │
│  - Show "Generate Today's Entry" button                      │
│  - Handle user interactions                                  │
└────────────────────────┬────────────────────────────────────┘
                         │
                         │ Uses
                         ▼
┌─────────────────────────────────────────────────────────────┐
│              ManualGenerationViewModel                       │
│  - Coordinate generation workflow                            │
│  - Manage UI state (loading, errors, progress)              │
│  - Validate permissions                                      │
│  - Check for duplicate entries                               │
│  - Handle errors and recovery                                │
└────────────────────────┬────────────────────────────────────┘
                         │
                         │ Uses
                         ▼
┌─────────────────────────────────────────────────────────────┐
│              Existing Managers & Services                    │
│                                                              │
│  ┌──────────────────────┐  ┌──────────────────────┐        │
│  │ DataCollectionManager│  │ EntryStorageManager  │        │
│  │                      │  │                      │        │
│  │ - collectDailyData() │  │ - saveEntry()        │        │
│  │ - checkPermissions() │  │ - fetchEntry()       │        │
│  │ - validateDataBundle()│  │ - deleteEntry()      │        │
│  └──────────────────────┘  └──────────────────────┘        │
│                                                              │
│  ┌──────────────────────┐  ┌──────────────────────┐        │
│  │ GeminiAPIService     │  │ PermissionManager    │        │
│  │                      │  │                      │        │
│  │ - generateDairyEntry()│  │ - checkPermissions() │        │
│  │ - hasAPIKey()        │  │ - requestPermissions()│        │
│  └──────────────────────┘  └──────────────────────┘        │
└─────────────────────────────────────────────────────────────┘
```

### Component Interaction Flow

```
User Taps Button
       │
       ▼
Check Permissions ──────► Missing? ──► Show Alert ──► Open Settings
       │                                      │
       │ All Granted                          │ User Grants
       ▼                                      ▼
Check API Key ──────────► Missing? ──► Show Alert ──► Navigate to Settings
       │                                      │
       │ Present                              │ User Adds Key
       ▼                                      ▼
Check Existing Entry ───► Exists? ───► Show Confirmation
       │                                      │
       │ None                                 │ User Confirms
       ▼                                      ▼
Show Loading State                     Delete Existing Entry
       │                                      │
       ▼                                      ▼
Collect Data (parallel)              Collect Data (parallel)
       │                                      │
       ▼                                      ▼
Generate with Gemini                 Generate with Gemini
       │                                      │
       ▼                                      ▼
Save to Core Data                    Save to Core Data
       │                                      │
       ▼                                      ▼
Navigate to Entry Detail             Navigate to Entry Detail
       │                                      │
       ▼                                      ▼
Show Success                         Show Success
```

## Components and Interfaces

### 1. ManualGenerationViewModel

A view model that coordinates the manual diary generation workflow.

**Properties:**
- `isGenerating: Bool` - Indicates if generation is in progress
- `generationProgress: GenerationProgress` - Current progress state
- `errorMessage: String?` - Error message to display
- `showingError: Bool` - Controls error alert visibility
- `showingDuplicateConfirmation: Bool` - Controls duplicate entry confirmation dialog
- `generatedEntry: DairyEntry?` - The newly generated entry for navigation
- `dataCollectionManager: DataCollectionManager` - Manager for data collection
- `storageManager: EntryStorageManager` - Manager for Core Data operations
- `apiService: GeminiAPIServiceProtocol` - Service for API calls
- `permissionManager: PermissionManager` - Manager for permission checks

**Key Methods:**

#### generateTodaysEntry()
```swift
func generateTodaysEntry() async
```
- Main entry point for manual generation
- Validates permissions and API key
- Checks for existing entries
- Coordinates data collection and generation
- Handles errors and updates UI state

#### checkPermissions() -> PermissionCheckResult
```swift
private func checkPermissions() -> PermissionCheckResult
```
- Checks all required permissions (Photos, Health, Location, Wallet)
- Returns result indicating if all permissions are granted
- Identifies which permissions are missing

#### checkAPIKey() -> Bool
```swift
private func checkAPIKey() -> Bool
```
- Verifies Gemini API key exists
- Returns true if key is available

#### checkExistingEntry(for date: Date) async -> DairyEntry?
```swift
private func checkExistingEntry(for date: Date) async -> DairyEntry?
```
- Checks if an entry already exists for the given date
- Returns the existing entry if found

#### performGeneration(for date: Date) async throws
```swift
private func performGeneration(for date: Date) async throws
```
- Executes the actual generation workflow
- Updates progress states
- Collects data, generates entry, saves to storage

#### handleError(_ error: Error)
```swift
private func handleError(_ error: Error)
```
- Processes errors and creates user-friendly messages
- Updates UI state to show error alerts

### 2. GenerationProgress Enum

Represents the current state of the generation process.

```swift
enum GenerationProgress {
    case idle
    case checkingPermissions
    case checkingAPIKey
    case checkingExistingEntry
    case collectingData
    case generatingEntry
    case savingEntry
    case complete
    
    var displayText: String {
        switch self {
        case .idle:
            return ""
        case .checkingPermissions:
            return "Checking permissions..."
        case .checkingAPIKey:
            return "Validating API key..."
        case .checkingExistingEntry:
            return "Checking for existing entry..."
        case .collectingData:
            return "Collecting your daily data..."
        case .generatingEntry:
            return "Generating diary entry..."
        case .savingEntry:
            return "Saving entry..."
        case .complete:
            return "Complete!"
        }
    }
}
```

### 3. PermissionCheckResult Struct

Result of permission validation.

```swift
struct PermissionCheckResult {
    let allGranted: Bool
    let missingPermissions: [DataSource]
    
    var message: String {
        if allGranted {
            return "All permissions granted"
        } else {
            let names = missingPermissions.map { $0.displayName }.joined(separator: ", ")
            return "Missing permissions: \(names)"
        }
    }
}
```

### 4. EntryListView Updates

Updates to the existing EntryListView to add the generation button.

**New Properties:**
- `@StateObject private var generationViewModel = ManualGenerationViewModel()`
- `@State private var showingGeneratedEntry = false`

**New UI Elements:**
- Floating action button for "Generate Today's Entry"
- Loading overlay during generation
- Error alerts
- Duplicate confirmation dialog
- Navigation to generated entry

**Button Placement:**
- Floating action button in bottom-right corner
- Always visible when not generating
- Disabled during generation
- Shows loading indicator when active

## Data Models

### Input: Date
- Current date (today) for data collection
- Automatically determined when button is tapped

### Output: DairyEntry
- Core Data entity with generated narrative
- Saved to persistent storage
- Displayed in entry detail view

### Intermediate: DailyDataBundle
- Existing model used by DataCollectionManager
- Contains all collected data for the day

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Button tap triggers data collection
*For any* button tap event, the system should initiate data collection for the current date.
**Validates: Requirements 1.1**

### Property 2: Data collection triggers API generation
*For any* completed data collection, the system should send the collected data to the Gemini API for diary generation.
**Validates: Requirements 1.3**

### Property 3: API generation triggers storage
*For any* successful API generation, the system should save the generated entry to Core Data storage.
**Validates: Requirements 1.4**

### Property 4: Storage completion triggers navigation
*For any* successful storage operation, the system should navigate to the newly created entry detail view.
**Validates: Requirements 1.5, 2.4, 10.2**

### Property 5: Button tap provides immediate feedback
*For any* button tap, the system should immediately update the button state to show generation is in progress.
**Validates: Requirements 2.2**

### Property 6: Generation shows loading indicator
*For any* generation in progress, the system should display a loading indicator with current progress information.
**Validates: Requirements 2.3, 5.3**

### Property 7: Errors display user-friendly messages
*For any* error during generation, the system should display a user-friendly error message appropriate to the error type.
**Validates: Requirements 2.5, 6.1, 6.2, 6.3, 6.4**

### Property 8: Permission check precedes data collection
*For any* generation attempt, the system should check all required permissions before starting data collection.
**Validates: Requirements 3.1, 3.4**

### Property 9: Missing permissions show specific message
*For any* generation attempt with denied permissions, the system should display which specific permissions are missing.
**Validates: Requirements 3.2**

### Property 10: Partial permissions allow generation
*For any* generation attempt where some (but not all) permissions are denied, the system should proceed with generation using available data sources.
**Validates: Requirements 3.5**

### Property 11: Duplicate detection precedes generation
*For any* generation attempt, the system should check if an entry already exists for today before proceeding.
**Validates: Requirements 4.1**

### Property 12: Duplicate shows confirmation dialog
*For any* generation attempt where an entry already exists for today, the system should display a confirmation dialog before proceeding.
**Validates: Requirements 4.2**

### Property 13: Confirmation replaces existing entry
*For any* duplicate confirmation where the user confirms replacement, the system should delete the existing entry and create a new one.
**Validates: Requirements 4.3**

### Property 14: Cancellation preserves existing entry
*For any* duplicate confirmation where the user cancels, the system should abort generation and keep the existing entry unchanged.
**Validates: Requirements 4.4**

### Property 15: No duplicate proceeds directly
*For any* generation attempt where no entry exists for today, the system should proceed with generation without showing a confirmation dialog.
**Validates: Requirements 4.5**

### Property 16: Retry option available on error
*For any* error during generation, the system should offer a retry option to the user.
**Validates: Requirements 6.5**

### Property 17: API key validation precedes generation
*For any* generation attempt, the system should verify a Gemini API key exists before starting.
**Validates: Requirements 7.1, 7.5**

### Property 18: Missing API key shows prompt
*For any* generation attempt without an API key, the system should display a prompt to add an API key.
**Validates: Requirements 7.2**

### Property 19: Invalid API key shows authentication error
*For any* generation attempt with an invalid API key, the system should display an authentication error message.
**Validates: Requirements 7.4**

### Property 20: Duplicate prevention across generation types
*For any* generation (manual or background), the system should prevent creating duplicate entries for the same date.
**Validates: Requirements 8.4**

### Property 21: Button disabled during generation
*For any* generation in progress, the generate button should be disabled.
**Validates: Requirements 8.5**

### Property 22: Photo collection uses today's date range
*For any* photo collection during manual generation, the system should fetch photos from midnight to the current time of the current date.
**Validates: Requirements 9.1**

### Property 23: Health collection uses today's date range
*For any* health data collection during manual generation, the system should fetch step count from midnight to the current time of the current date.
**Validates: Requirements 9.2**

### Property 24: Location collection uses today's date range
*For any* location data collection during manual generation, the system should fetch significant locations from midnight to the current time of the current date.
**Validates: Requirements 9.3**

### Property 25: Transaction collection uses today's date range
*For any* transaction collection during manual generation, the system should fetch transactions from midnight to the current time of the current date.
**Validates: Requirements 9.4**

### Property 26: New entry appears at top of list
*For any* successful generation, when returning to the entry list, the new entry should appear at the top of the list.
**Validates: Requirements 10.5**

## Error Handling

### Error Categories

1. **Permission Errors**
   - Missing photos permission
   - Missing health permission
   - Missing location permission
   - Missing wallet permission
   - Action: Display alert with missing permissions, offer to open Settings

2. **API Key Errors**
   - No API key configured
   - Invalid API key
   - Action: Display alert prompting user to add/update API key in Settings

3. **Data Collection Errors**
   - Photos collection failed
   - Health data unavailable
   - Location data unavailable
   - Transactions unavailable
   - Action: Continue with partial data, log warning

4. **API Errors**
   - Network error
   - Rate limit exceeded
   - Server error
   - Action: Display error message with retry option

5. **Storage Errors**
   - Failed to save entry
   - Core Data context unavailable
   - Action: Display error message, offer retry

6. **Duplicate Entry**
   - Entry already exists for today
   - Action: Show confirmation dialog with replace/cancel options

### Error Messages

User-friendly error messages for each category:

- **Missing Permissions**: "Some permissions are missing: [list]. Please grant these permissions in Settings to collect all your daily data."
- **No API Key**: "Gemini API key not found. Please add your API key in Settings to generate diary entries."
- **Invalid API Key**: "Your Gemini API key appears to be invalid. Please check your API key in Settings."
- **Network Error**: "Unable to connect to Gemini API. Please check your internet connection and try again."
- **Rate Limit**: "Too many requests. Please wait a moment and try again."
- **Storage Error**: "Failed to save diary entry. Please try again."
- **Data Collection Partial**: "Some data sources were unavailable, but we generated an entry with the available data."

### Retry Strategy

- **Permission Errors**: No automatic retry, user must grant permissions
- **API Key Errors**: No automatic retry, user must add/update key
- **Network Errors**: Offer manual retry button
- **Rate Limit**: Offer manual retry button with delay suggestion
- **Storage Errors**: Offer manual retry button
- **Data Collection**: Automatic graceful degradation (no retry needed)

## User Interface Design

### Generate Button

**Appearance:**
- Floating action button (FAB) style
- Blue background color (accent color)
- White icon (plus or sparkles symbol)
- Shadow for depth
- 60x60 points size

**Position:**
- Bottom-right corner of screen
- 16 points from right edge
- 16 points from bottom edge (above tab bar if present)
- Floats above list content

**States:**
- **Idle**: Blue background, white icon, enabled
- **Generating**: Gray background, loading spinner, disabled
- **Error**: Red background briefly, then returns to idle

### Loading Overlay

**Appearance:**
- Semi-transparent dark background
- White card with rounded corners
- Progress indicator (spinner)
- Progress text below spinner
- Centered on screen

**Content:**
- Progress text changes based on GenerationProgress state
- Spinner animates continuously
- Cannot be dismissed by tapping outside

### Error Alert

**Appearance:**
- Standard iOS alert dialog
- Title: "Error"
- Message: User-friendly error description
- Buttons: "OK" and optionally "Retry" or "Open Settings"

**Behavior:**
- Dismisses loading overlay when shown
- "OK" button dismisses alert
- "Retry" button triggers generation again
- "Open Settings" button opens iOS Settings app

### Duplicate Confirmation Dialog

**Appearance:**
- Standard iOS alert dialog
- Title: "Entry Already Exists"
- Message: "An entry for today already exists. Do you want to replace it?"
- Buttons: "Cancel" and "Replace"

**Behavior:**
- "Cancel" dismisses dialog and aborts generation
- "Replace" deletes existing entry and continues generation

### Success Navigation

**Behavior:**
- Automatically navigates to EntryDetailView
- Shows newly generated entry
- Brief "Complete!" message before navigation
- Entry is highlighted in list when returning

## Testing Strategy

### Unit Tests

1. **ManualGenerationViewModelTests**
   - Test permission checking logic
   - Test API key validation
   - Test duplicate entry detection
   - Test error handling for each error type
   - Test state transitions during generation
   - Test progress updates

2. **Integration Tests**
   - Test complete generation workflow with mock services
   - Test generation with missing permissions
   - Test generation with missing API key
   - Test generation with existing entry
   - Test generation with data collection failures
   - Test generation with API failures

### Property-Based Tests

Property-based tests will be implemented for the correctness properties defined in this document. Each test will verify that the property holds across multiple randomized inputs.

### UI Tests

1. **Button Interaction Tests**
   - Test button tap triggers generation
   - Test button disabled during generation
   - Test button enabled after completion

2. **Alert Tests**
   - Test error alert displays correct message
   - Test duplicate confirmation dialog appears
   - Test permission alert shows missing permissions

3. **Navigation Tests**
   - Test navigation to generated entry
   - Test return to list after viewing entry

### Manual Testing Scenarios

1. **Happy Path**
   - All permissions granted
   - API key configured
   - No existing entry
   - All data sources available
   - Expected: Successful generation and navigation

2. **Missing Permissions**
   - One or more permissions denied
   - Expected: Permission alert with list of missing permissions

3. **Missing API Key**
   - No API key configured
   - Expected: API key alert with link to settings

4. **Duplicate Entry**
   - Entry already exists for today
   - Expected: Confirmation dialog
   - Test both "Cancel" and "Replace" options

5. **Partial Data**
   - Some data sources unavailable
   - Expected: Generation continues with available data

6. **Network Error**
   - No internet connection
   - Expected: Network error alert with retry option

7. **Rate Limit**
   - Multiple rapid generation attempts
   - Expected: Rate limit error with retry option

## Performance Considerations

### Response Time
- Permission check: <100ms
- API key check: <50ms
- Duplicate check: <200ms (Core Data query)
- Data collection: 1-3 seconds (parallel collection)
- API generation: 1-3 seconds (Gemini API)
- Storage: <500ms (Core Data save)
- Total: 3-7 seconds typical

### UI Responsiveness
- Button tap feedback: Immediate (<16ms)
- Loading overlay display: Immediate
- Progress updates: Every state change
- Error alerts: Immediate on error
- Navigation: Immediate after save

### Memory Usage
- View model: ~1KB
- Loading overlay: ~5KB
- Collected data: ~100KB-1MB (depends on photos)
- Generated entry: ~1-2KB

### Battery Impact
- Data collection: Moderate (GPS, HealthKit queries)
- API call: Low (single network request)
- Storage: Low (single Core Data write)
- Overall: Minimal impact for single generation

## Integration with Existing Code

### DataCollectionManager
- Use existing `collectDailyData(for:)` method
- Use existing `checkPermissionStatus()` method
- No modifications needed

### EntryStorageManager
- Use existing `saveEntry(_:)` method
- Use existing `fetchEntry(for:)` method
- Use existing `deleteEntry(_:)` method
- No modifications needed

### GeminiAPIService
- Use existing `generateDairyEntry(from:)` method
- Use existing `hasAPIKey()` method
- No modifications needed

### PermissionManager
- Use existing permission checking methods
- Use existing permission request methods
- No modifications needed

### EntryListView
- Add ManualGenerationViewModel as @StateObject
- Add floating action button
- Add loading overlay
- Add error alerts
- Add duplicate confirmation dialog
- Add navigation to generated entry

## Security Considerations

1. **API Key Protection**
   - API key stored securely in Keychain
   - Never logged or exposed in UI
   - Validated before use

2. **Data Privacy**
   - User data sent to Gemini API
   - No persistent storage on Google's servers
   - User should be aware via privacy notice

3. **Permission Handling**
   - Respect user permission choices
   - Graceful degradation when permissions denied
   - Clear explanation of why permissions needed

4. **Error Messages**
   - Don't expose sensitive information
   - User-friendly descriptions
   - No technical details that could aid attacks

## Accessibility

1. **Button**
   - Accessibility label: "Generate today's diary entry"
   - Accessibility hint: "Collects your daily data and creates a diary entry"
   - Supports VoiceOver
   - Minimum touch target: 44x44 points

2. **Loading Overlay**
   - Accessibility label: Progress text
   - Announces progress changes
   - Blocks interaction appropriately

3. **Alerts**
   - Standard iOS alert accessibility
   - Clear button labels
   - Proper focus management

4. **Dynamic Type**
   - All text scales with user preferences
   - Layout adjusts for larger text sizes

## Future Enhancements

1. **Date Selection**
   - Allow generation for past dates
   - Calendar picker for date selection

2. **Batch Generation**
   - Generate entries for multiple dates
   - Fill in missing entries

3. **Customization**
   - Choose diary entry style/tone
   - Select which data sources to include
   - Adjust entry length

4. **Scheduling**
   - Schedule generation for specific times
   - Multiple generations per day

5. **Preview**
   - Preview collected data before generation
   - Edit data before sending to API

6. **Offline Mode**
   - Queue generations when offline
   - Process when connection restored

7. **Progress Persistence**
   - Save generation state
   - Resume if app is terminated

8. **Analytics**
   - Track generation success rate
   - Monitor error types
   - Measure performance metrics
