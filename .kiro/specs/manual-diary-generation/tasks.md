# Implementation Plan

- [x] 1. Create ManualGenerationViewModel
  - [x] 1.1 Create ManualGenerationViewModel class with state properties
    - Define @Published properties for isGenerating, generationProgress, errorMessage, showingError, showingDuplicateConfirmation, generatedEntry
    - Add dependencies for DataCollectionManager, EntryStorageManager, GeminiAPIService, PermissionManager
    - Initialize with default or injected dependencies
    - _Requirements: 1.1, 2.2, 2.3, 5.1, 5.2, 5.3_
  
  - [x] 1.2 Implement generateTodaysEntry() method
    - Create async method that coordinates the full generation workflow
    - Update progress states throughout the workflow
    - Handle errors and update error state
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5_
  
  - [x] 1.3 Implement permission checking logic
    - Create checkPermissions() method that returns PermissionCheckResult
    - Check all four data sources (Photos, Health, Location, Wallet)
    - Identify which permissions are missing
    - _Requirements: 3.1, 3.2, 3.4_
  
  - [x] 1.4 Implement API key validation
    - Create checkAPIKey() method that verifies key exists
    - Use GeminiAPIService.hasAPIKey()
    - Return boolean indicating key availability
    - _Requirements: 7.1, 7.2, 7.5_
  
  - [x] 1.5 Implement duplicate entry checking
    - Create checkExistingEntry(for:) async method
    - Use EntryStorageManager.fetchEntry(for:)
    - Return existing entry if found
    - _Requirements: 4.1, 4.2_
  
  - [x] 1.6 Implement performGeneration(for:) method
    - Collect data using DataCollectionManager.collectDailyData(for:)
    - Generate entry using GeminiAPIService.generateDairyEntry(from:)
    - Save entry using EntryStorageManager
    - Update progress states at each step
    - _Requirements: 1.2, 1.3, 1.4, 9.1, 9.2, 9.3, 9.4_
  
  - [x] 1.7 Implement error handling
    - Create handleError(_:) method
    - Map errors to user-friendly messages
    - Update errorMessage and showingError states
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5_
  
  - [ ]* 1.8 Write property test for button tap triggering data collection
    - **Property 1: Button tap triggers data collection**
    - **Validates: Requirements 1.1**
  
  - [ ]* 1.9 Write property test for data collection triggering API generation
    - **Property 2: Data collection triggers API generation**
    - **Validates: Requirements 1.3**
  
  - [ ]* 1.10 Write property test for API generation triggering storage
    - **Property 3: API generation triggers storage**
    - **Validates: Requirements 1.4**
  
  - [ ]* 1.11 Write property test for storage completion triggering navigation
    - **Property 4: Storage completion triggers navigation**
    - **Validates: Requirements 1.5, 2.4, 10.2**

- [ ] 2. Create supporting types and enums
  - [ ] 2.1 Create GenerationProgress enum
    - Define cases: idle, checkingPermissions, checkingAPIKey, checkingExistingEntry, collectingData, generatingEntry, savingEntry, complete
    - Add displayText computed property for each case
    - _Requirements: 5.1, 5.2, 5.3_
  
  - [ ] 2.2 Create PermissionCheckResult struct
    - Define allGranted boolean property
    - Define missingPermissions array of DataSource
    - Add message computed property
    - _Requirements: 3.1, 3.2_
  
  - [ ]* 2.3 Write property test for permission check preceding data collection
    - **Property 8: Permission check precedes data collection**
    - **Validates: Requirements 3.1, 3.4**
  
  - [ ]* 2.4 Write property test for missing permissions showing specific message
    - **Property 9: Missing permissions show specific message**
    - **Validates: Requirements 3.2**
  
  - [ ]* 2.5 Write property test for partial permissions allowing generation
    - **Property 10: Partial permissions allow generation**
    - **Validates: Requirements 3.5**

- [ ] 3. Update EntryListView with generation button
  - [ ] 3.1 Add ManualGenerationViewModel to EntryListView
    - Add @StateObject property for ManualGenerationViewModel
    - Add @State properties for showingGeneratedEntry and navigation
    - _Requirements: 2.1, 2.2_
  
  - [ ] 3.2 Create floating action button UI
    - Add ZStack with button in bottom-right corner
    - Style button with blue background, white icon, shadow
    - Position 16 points from edges
    - Add accessibility labels and hints
    - _Requirements: 2.1, 2.2_
  
  - [ ] 3.3 Implement button tap handler
    - Call viewModel.generateTodaysEntry() on tap
    - Disable button when isGenerating is true
    - Show loading spinner when generating
    - _Requirements: 1.1, 2.2, 8.5_
  
  - [ ]* 3.4 Write property test for button tap providing immediate feedback
    - **Property 5: Button tap provides immediate feedback**
    - **Validates: Requirements 2.2**
  
  - [ ]* 3.5 Write property test for button disabled during generation
    - **Property 21: Button disabled during generation**
    - **Validates: Requirements 8.5**

- [ ] 4. Implement loading overlay UI
  - [ ] 4.1 Create LoadingOverlayView component
    - Create semi-transparent background
    - Add white card with rounded corners
    - Add progress indicator (spinner)
    - Add progress text that updates based on GenerationProgress
    - Center on screen
    - _Requirements: 2.3, 5.1, 5.2, 5.3_
  
  - [ ] 4.2 Add loading overlay to EntryListView
    - Show overlay when viewModel.isGenerating is true
    - Pass viewModel.generationProgress for display text
    - Block user interaction during generation
    - _Requirements: 2.3, 5.3_
  
  - [ ]* 4.3 Write property test for generation showing loading indicator
    - **Property 6: Generation shows loading indicator**
    - **Validates: Requirements 2.3, 5.3**

- [ ] 5. Implement error handling UI
  - [ ] 5.1 Add error alert to EntryListView
    - Use .alert modifier with viewModel.showingError binding
    - Display viewModel.errorMessage
    - Add "OK" button to dismiss
    - Add "Retry" button for retryable errors
    - Add "Open Settings" button for permission/API key errors
    - _Requirements: 2.5, 6.1, 6.2, 6.3, 6.4, 6.5_
  
  - [ ] 5.2 Implement retry functionality
    - Add retry action that calls viewModel.generateTodaysEntry()
    - Clear error state before retrying
    - _Requirements: 6.5_
  
  - [ ] 5.3 Implement open settings functionality
    - Add action to open iOS Settings app
    - Use UIApplication.shared.open with settings URL
    - _Requirements: 3.3, 7.3_
  
  - [ ]* 5.4 Write property test for errors displaying user-friendly messages
    - **Property 7: Errors display user-friendly messages**
    - **Validates: Requirements 2.5, 6.1, 6.2, 6.3, 6.4**
  
  - [ ]* 5.5 Write property test for retry option available on error
    - **Property 16: Retry option available on error**
    - **Validates: Requirements 6.5**

- [ ] 6. Implement duplicate entry handling
  - [ ] 6.1 Add duplicate confirmation dialog to EntryListView
    - Use .alert modifier with viewModel.showingDuplicateConfirmation binding
    - Show title "Entry Already Exists"
    - Show message "An entry for today already exists. Do you want to replace it?"
    - Add "Cancel" button that dismisses and aborts
    - Add "Replace" button that continues generation
    - _Requirements: 4.2, 4.3, 4.4_
  
  - [ ] 6.2 Implement duplicate handling logic in ViewModel
    - When duplicate detected, set showingDuplicateConfirmation to true
    - On cancel, reset state and abort generation
    - On replace, delete existing entry and continue generation
    - _Requirements: 4.3, 4.4_
  
  - [ ]* 6.3 Write property test for duplicate detection preceding generation
    - **Property 11: Duplicate detection precedes generation**
    - **Validates: Requirements 4.1**
  
  - [ ]* 6.4 Write property test for duplicate showing confirmation dialog
    - **Property 12: Duplicate shows confirmation dialog**
    - **Validates: Requirements 4.2**
  
  - [ ]* 6.5 Write property test for confirmation replacing existing entry
    - **Property 13: Confirmation replaces existing entry**
    - **Validates: Requirements 4.3**
  
  - [ ]* 6.6 Write property test for cancellation preserving existing entry
    - **Property 14: Cancellation preserves existing entry**
    - **Validates: Requirements 4.4**
  
  - [ ]* 6.7 Write property test for no duplicate proceeding directly
    - **Property 15: No duplicate proceeds directly**
    - **Validates: Requirements 4.5**

- [ ] 7. Implement navigation to generated entry
  - [ ] 7.1 Add navigation handling to EntryListView
    - Use NavigationLink with viewModel.generatedEntry binding
    - Navigate to EntryDetailView when entry is set
    - Clear generatedEntry after navigation
    - _Requirements: 1.5, 2.4, 10.2_
  
  - [ ] 7.2 Update entry list after generation
    - Refresh entries list after successful generation
    - Ensure new entry appears at top
    - _Requirements: 10.5_
  
  - [ ]* 7.3 Write property test for new entry appearing at top of list
    - **Property 26: New entry appears at top of list**
    - **Validates: Requirements 10.5**

- [ ] 8. Implement API key validation
  - [ ] 8.1 Add API key check to generation workflow
    - Call checkAPIKey() before starting generation
    - Show error if key is missing
    - Provide link to settings
    - _Requirements: 7.1, 7.2, 7.3_
  
  - [ ] 8.2 Handle authentication errors
    - Catch authentication errors from API service
    - Display invalid API key message
    - Offer to open settings
    - _Requirements: 7.4_
  
  - [ ]* 8.3 Write property test for API key validation preceding generation
    - **Property 17: API key validation precedes generation**
    - **Validates: Requirements 7.1, 7.5**
  
  - [ ]* 8.4 Write property test for missing API key showing prompt
    - **Property 18: Missing API key shows prompt**
    - **Validates: Requirements 7.2**
  
  - [ ]* 8.5 Write property test for invalid API key showing authentication error
    - **Property 19: Invalid API key shows authentication error**
    - **Validates: Requirements 7.4**

- [ ] 9. Implement date range validation for data collection
  - [ ] 9.1 Ensure today's date is used for collection
    - Use Date() to get current date
    - Pass to DataCollectionManager.collectDailyData(for:)
    - Verify date range is midnight to current time
    - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5_
  
  - [ ]* 9.2 Write property test for photo collection using today's date range
    - **Property 22: Photo collection uses today's date range**
    - **Validates: Requirements 9.1**
  
  - [ ]* 9.3 Write property test for health collection using today's date range
    - **Property 23: Health collection uses today's date range**
    - **Validates: Requirements 9.2**
  
  - [ ]* 9.4 Write property test for location collection using today's date range
    - **Property 24: Location collection uses today's date range**
    - **Validates: Requirements 9.3**
  
  - [ ]* 9.5 Write property test for transaction collection using today's date range
    - **Property 25: Transaction collection uses today's date range**
    - **Validates: Requirements 9.4**

- [ ] 10. Implement duplicate prevention across generation types
  - [ ] 10.1 Verify duplicate prevention works for manual generation
    - Test that manual generation checks for existing entries
    - Test that duplicate confirmation prevents duplicates
    - _Requirements: 8.4_
  
  - [ ]* 10.2 Write property test for duplicate prevention across generation types
    - **Property 20: Duplicate prevention across generation types**
    - **Validates: Requirements 8.4**

- [ ] 11. Add accessibility support
  - [ ] 11.1 Add accessibility labels to button
    - Set accessibility label: "Generate today's diary entry"
    - Set accessibility hint: "Collects your daily data and creates a diary entry"
    - Ensure minimum touch target of 44x44 points
    - _Requirements: 2.1_
  
  - [ ] 11.2 Add accessibility support to loading overlay
    - Set accessibility label to progress text
    - Announce progress changes
    - _Requirements: 2.3_
  
  - [ ] 11.3 Ensure Dynamic Type support
    - Test all text scales with user preferences
    - Verify layout adjusts for larger text sizes
    - _Requirements: 2.1, 2.3, 2.5_

- [ ] 12. Final integration and testing
  - [ ] 12.1 Test complete workflow end-to-end
    - Test happy path: all permissions, no duplicate, successful generation
    - Test with missing permissions
    - Test with missing API key
    - Test with duplicate entry (both cancel and replace)
    - Test with network errors
    - Test with partial data
    - _Requirements: All requirements_
  
  - [ ] 12.2 Verify UI states and transitions
    - Test button states (enabled/disabled)
    - Test loading overlay appearance and dismissal
    - Test error alerts
    - Test duplicate confirmation dialog
    - Test navigation to generated entry
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_
  
  - [ ] 12.3 Test error recovery
    - Test retry functionality for various errors
    - Test opening settings from error alerts
    - Test canceling duplicate confirmation
    - _Requirements: 6.5, 3.3, 4.4_
  
  - [ ] 12.4 Ensure all tests pass
    - Run all unit tests
    - Run all property-based tests
    - Fix any failing tests
    - _Requirements: All requirements_
