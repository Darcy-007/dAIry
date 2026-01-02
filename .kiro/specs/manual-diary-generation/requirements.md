# Requirements Document

## Introduction

This document outlines the requirements for adding a manual diary generation feature to the dAIry iOS app. This feature allows users to trigger on-demand collection of their daily data (photos, health metrics, location, and wallet transactions) and generate a diary entry using the Gemini API, without waiting for the automatic 11 PM background generation.

## Glossary

- **System**: The dAIry iOS application
- **User**: The person using the dAIry app
- **Daily Data**: Collection of photos, health metrics (steps), location history, and wallet transactions for a specific date
- **Diary Entry**: AI-generated narrative text created from daily data
- **Gemini API**: Google's generative AI service used to create diary entries
- **Manual Generation**: User-initiated diary creation triggered by button press

## Requirements

### Requirement 1: Manual Generation Trigger

**User Story:** As a user, I want to manually trigger diary generation for today, so that I can create an entry on-demand without waiting for the automatic 11 PM generation.

#### Acceptance Criteria

1. WHEN a user taps the generate button THEN the System SHALL initiate data collection for the current date
2. WHEN data collection starts THEN the System SHALL collect photos, health data, location data, and transaction data in parallel
3. WHEN all data is collected THEN the System SHALL send the data to Gemini API for diary generation
4. WHEN the diary entry is generated THEN the System SHALL save it to Core Data storage
5. WHEN the generation completes THEN the System SHALL display the newly created entry to the user

### Requirement 2: User Interface Integration

**User Story:** As a user, I want a clear and accessible button to generate diary entries, so that I can easily trigger generation when I want to capture my day.

#### Acceptance Criteria

1. WHEN viewing the entry list THEN the System SHALL display a prominent "Generate Today's Entry" button
2. WHEN the button is tapped THEN the System SHALL provide immediate visual feedback
3. WHEN generation is in progress THEN the System SHALL display a loading indicator with progress information
4. WHEN generation completes successfully THEN the System SHALL navigate to the newly created entry
5. WHEN an error occurs THEN the System SHALL display a user-friendly error message

### Requirement 3: Permission Validation

**User Story:** As a user, I want to be informed about missing permissions before generation starts, so that I can grant necessary permissions for complete data collection.

#### Acceptance Criteria

1. WHEN the generate button is tapped THEN the System SHALL check all required permissions before starting
2. WHEN any permission is denied THEN the System SHALL display which permissions are missing
3. WHEN permissions are missing THEN the System SHALL offer to open system settings
4. WHEN all permissions are granted THEN the System SHALL proceed with data collection
5. WHEN some permissions are denied THEN the System SHALL allow generation with partial data

### Requirement 4: Duplicate Entry Prevention

**User Story:** As a user, I want to avoid creating duplicate entries for the same day, so that my diary remains organized and uncluttered.

#### Acceptance Criteria

1. WHEN the generate button is tapped THEN the System SHALL check if an entry already exists for today
2. WHEN an entry exists for today THEN the System SHALL display a confirmation dialog
3. WHEN the user confirms replacement THEN the System SHALL delete the existing entry and create a new one
4. WHEN the user cancels THEN the System SHALL abort generation and keep the existing entry
5. WHEN no entry exists THEN the System SHALL proceed with generation without confirmation

### Requirement 5: Loading States and Progress

**User Story:** As a user, I want to see what's happening during diary generation, so that I understand the process and know the app hasn't frozen.

#### Acceptance Criteria

1. WHEN generation starts THEN the System SHALL display "Collecting data..." status
2. WHEN data collection completes THEN the System SHALL display "Generating diary entry..." status
3. WHEN API call is in progress THEN the System SHALL show an indeterminate progress indicator
4. WHEN generation completes THEN the System SHALL briefly show "Complete!" before navigating
5. WHEN the process takes longer than 5 seconds THEN the System SHALL display estimated time remaining

### Requirement 6: Error Handling and Recovery

**User Story:** As a user, I want clear error messages when generation fails, so that I can understand what went wrong and how to fix it.

#### Acceptance Criteria

1. WHEN data collection fails THEN the System SHALL display which data source failed
2. WHEN the API call fails THEN the System SHALL display a network error message
3. WHEN the API key is missing THEN the System SHALL prompt the user to add their Gemini API key
4. WHEN storage fails THEN the System SHALL display a storage error message
5. WHEN any error occurs THEN the System SHALL offer a "Retry" option

### Requirement 7: API Key Validation

**User Story:** As a user, I want to be notified if my API key is missing or invalid before attempting generation, so that I don't waste time on a process that will fail.

#### Acceptance Criteria

1. WHEN the generate button is tapped THEN the System SHALL verify a Gemini API key exists
2. WHEN no API key is found THEN the System SHALL display a prompt to add an API key
3. WHEN the prompt is shown THEN the System SHALL provide a link to settings
4. WHEN the API key is invalid THEN the System SHALL display an authentication error
5. WHEN the API key is valid THEN the System SHALL proceed with generation

### Requirement 8: Background Task Coordination

**User Story:** As a developer, I want manual generation to work independently of background tasks, so that users can generate entries at any time without conflicts.

#### Acceptance Criteria

1. WHEN manual generation is triggered THEN the System SHALL execute in the foreground
2. WHEN a background task is running THEN the System SHALL allow manual generation to proceed
3. WHEN manual generation completes THEN the System SHALL not interfere with scheduled background tasks
4. WHEN both manual and background generation occur THEN the System SHALL prevent duplicate entries
5. WHEN manual generation is in progress THEN the System SHALL disable the generate button

### Requirement 9: Data Freshness

**User Story:** As a user, I want the diary entry to include the most recent data available, so that my entry accurately reflects my day up to the current moment.

#### Acceptance Criteria

1. WHEN collecting photos THEN the System SHALL fetch photos from midnight to the current time
2. WHEN collecting health data THEN the System SHALL fetch step count from midnight to the current time
3. WHEN collecting location data THEN the System SHALL fetch significant locations from midnight to the current time
4. WHEN collecting transactions THEN the System SHALL fetch transactions from midnight to the current time
5. WHEN data is collected THEN the System SHALL use the most recent available data for each source

### Requirement 10: Success Feedback

**User Story:** As a user, I want clear confirmation when my diary entry is successfully created, so that I know the process completed and can read my entry.

#### Acceptance Criteria

1. WHEN generation succeeds THEN the System SHALL display a success message
2. WHEN the entry is saved THEN the System SHALL automatically navigate to the entry detail view
3. WHEN navigating to the entry THEN the System SHALL highlight the newly created entry
4. WHEN the entry is displayed THEN the System SHALL show all collected data and generated narrative
5. WHEN returning to the list THEN the System SHALL show the new entry at the top
