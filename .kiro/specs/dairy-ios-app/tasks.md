# Implementation Plan

- [x] 1. Set up iOS project structure and core dependencies
  - Create new iOS project with SwiftUI and Core Data
  - Add required framework imports (Photos, HealthKit, Core Location, PassKit, UserNotifications)
  - Configure Info.plist with usage descriptions for permissions
  - Set up project structure with folders for Models, Services, Views, and Managers
  - _Requirements: 1.1, 4.1, 4.4_

- [x] 2. Implement Core Data stack and data models
  - [x] 2.1 Create Core Data model with DairyEntry entity
    - Define DairyEntry entity with date, narrative, photoAssetID, stepCount, createdAt attributes
    - Set up Core Data stack with persistent container and context management
    - _Requirements: 5.1, 5.2, 5.3_
  
  - [x] 2.2 Implement EntryStorageManager
    - Create protocol and implementation for Core Data operations
    - Add methods for saving, fetching, and deleting diary entries
    - Implement error handling for storage operations
    - _Requirements: 5.1, 5.2, 5.3_
  
  - [x] 2.3 Write unit tests for storage operations
    - Test Core Data operations with in-memory store
    - Test error handling scenarios
    - _Requirements: 5.1, 5.2, 5.3_

- [x] 3. Create data collection protocols and base implementations
  - [x] 3.1 Define data collection protocols
    - Create PhotosDataCollectorProtocol with photo retrieval methods
    - Create HealthDataCollectorProtocol with step count and activity methods
    - Create LocationDataCollectorProtocol with location history methods
    - Create TransactionDataCollectorProtocol with Apple Pay transaction methods
    - _Requirements: 1.1, 1.2, 1.3, 1.4_
  
  - [x] 3.2 Create DailyDataBundle model
    - Define struct to hold all collected daily data
    - Add convenience methods for data validation and formatting
    - _Requirements: 1.1, 1.2, 1.3, 1.4_

- [x] 4. Implement Photos Framework integration
  - [x] 4.1 Create PhotosDataCollector implementation
    - Implement photo permission request handling
    - Add method to fetch photo of the day based on creation date
    - Handle Photos framework authorization states
    - _Requirements: 1.1, 4.1, 4.5_
  
  - [x] 4.2 Write unit tests for PhotosDataCollector
    - Mock PHPhotoLibrary responses
    - Test permission handling scenarios
    - _Requirements: 1.1, 4.1, 4.5_

- [-] 5. Implement HealthKit integration
  - [x] 5.1 Create HealthDataCollector implementation
    - Set up HealthKit store and request permissions for step count data
    - Implement step count retrieval for specific dates
    - Add activity summary fetching capabilities
    - Handle HealthKit authorization and error states
    - _Requirements: 1.3, 4.2, 4.5_
  
  - [ ]* 5.2 Write unit tests for HealthDataCollector
    - Mock HKHealthStore responses
    - Test permission and data retrieval scenarios
    - _Requirements: 1.3, 4.2, 4.5_

- [-] 6. Implement Core Location integration
  - [x] 6.1 Create LocationDataCollector implementation
    - Set up location manager and request appropriate permissions
    - Implement significant location retrieval for date ranges
    - Handle location authorization states and privacy
    - _Requirements: 1.4, 4.3, 4.5_
  
  - [ ]* 6.2 Write unit tests for LocationDataCollector
    - Mock CLLocationManager responses
    - Test location permission handling
    - _Requirements: 1.4, 4.3, 4.5_

- [x] 7. Implement Apple Pay transaction integration
  - [x] 7.1 Create TransactionDataCollector implementation
    - Set up PassKit integration for transaction history
    - Implement transaction filtering by date
    - Handle wallet permissions and availability
    - _Requirements: 1.2, 4.5_
  
  - [ ]* 7.2 Write unit tests for TransactionDataCollector
    - Mock PassKit transaction responses
    - Test transaction filtering and error handling
    - _Requirements: 1.2, 4.5_

- [x] 8. Implement Claude API integration
  - [x] 8.1 Create Claude API service and models
    - Define ClaudeRequest and ClaudeResponse models
    - Implement ClaudeAPIService with network layer
    - Add API key management using iOS Keychain
    - _Requirements: 2.1, 2.2_
  
  - [x] 8.2 Implement prompt engineering and data formatting
    - Create method to format DailyDataBundle into Claude prompt
    - Design prompt template for diary entry generation
    - Add response parsing and validation
    - _Requirements: 2.1, 2.2, 2.3_
  
  - [x] 8.3 Add error handling and retry logic
    - Implement exponential backoff for API failures
    - Add fallback messaging for when API is unavailable
    - Handle rate limiting and authentication errors
    - _Requirements: 2.4, 2.5_
  
  - [ ]* 8.4 Write unit tests for Claude API service
    - Mock network responses and test prompt generation
    - Test error handling and retry scenarios
    - _Requirements: 2.1, 2.2, 2.4_

- [x] 9. Create data collection orchestration manager
  - [x] 9.1 Implement DataCollectionManager
    - Create manager to coordinate all data collectors
    - Implement parallel data collection with proper error handling
    - Add data validation and DailyDataBundle creation
    - _Requirements: 1.1, 1.5, 2.5_
  
  - [ ]* 9.2 Write integration tests for data collection flow
    - Test end-to-end data collection process
    - Test partial data collection scenarios
    - _Requirements: 1.1, 1.5, 2.5_

- [x] 10. Implement background processing and scheduling
  - [x] 10.1 Create BackgroundTaskManager
    - Set up BGAppRefreshTask for daily 11 PM execution
    - Implement background data collection and AI processing
    - Add proper background task lifecycle management
    - _Requirements: 6.1, 6.2, 6.4_
  
  - [x] 10.2 Add background processing error handling
    - Handle iOS background execution limitations
    - Implement retry logic for failed background tasks
    - Add user notification for background processing issues
    - _Requirements: 6.3, 6.4, 6.5_
  
  - [ ]* 10.3 Write tests for background processing
    - Test background task scheduling and execution
    - Test error handling and retry scenarios
    - _Requirements: 6.1, 6.2, 6.4_

- [ ] 11. Implement notification system
  - [x] 11.1 Create NotificationManager
    - Set up User Notifications framework integration
    - Implement daily entry completion notifications
    - Add notification content with entry preview
    - Handle notification permissions and user preferences
    - _Requirements: 3.1, 3.2, 3.3_
  
  - [ ]* 11.2 Write tests for notification handling
    - Test notification scheduling and content generation
    - Test notification tap handling
    - _Requirements: 3.1, 3.2, 3.3_

- [ ] 12. Create SwiftUI user interface
  - [x] 12.1 Implement EntryListView
    - Create chronological list of diary entries
    - Add pull-to-refresh and loading states
    - Implement navigation to entry detail view
    - _Requirements: 5.1, 5.2, 5.5_
  
  - [x] 12.2 Implement EntryDetailView
    - Display full narrative text with proper formatting
    - Show associated photo of the day if available
    - Add sharing capabilities for entries
    - _Requirements: 5.3, 5.4_
  
  - [x] 12.3 Create OnboardingView
    - Design permission request flow with explanations
    - Implement step-by-step permission granting
    - Add app introduction and feature overview
    - _Requirements: 4.1, 4.2, 4.3, 4.4_
  
  - [x] 12.4 Implement basic SettingsView
    - Show current permission status for all data sources
    - Add links to system settings for permission changes
    - Display app version and basic information
    - _Requirements: 4.5_

- [ ] 13. Implement permission management system
  - [x] 13.1 Create PermissionManager
    - Centralize permission checking and requesting
    - Implement graceful degradation for denied permissions
    - Add permission status monitoring and updates
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5_
  
  - [ ]* 13.2 Write tests for permission handling
    - Test various permission state combinations
    - Test graceful degradation scenarios
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5_

- [ ] 14. Integrate all components and implement main app flow
  - [ ] 14.1 Create main App struct and coordinate dependencies
    - Set up dependency injection for all managers and services
    - Implement app lifecycle handling and initialization
    - Connect background processing with UI updates
    - _Requirements: All requirements_
  
  - [ ] 14.2 Implement notification tap handling
    - Handle notification taps to open specific diary entries
    - Add deep linking support for entry navigation
    - _Requirements: 3.2_
  
  - [ ] 14.3 Add manual diary generation trigger
    - Implement button to manually trigger diary generation for testing
    - Add loading states and progress indicators
    - _Requirements: Development/Testing support_
  
  - [ ]* 14.4 Write end-to-end integration tests
    - Test complete app flow from data collection to UI display
    - Test notification handling and background processing
    - _Requirements: All requirements_