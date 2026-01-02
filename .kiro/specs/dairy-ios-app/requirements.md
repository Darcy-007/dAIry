# Requirements Document

## Introduction

dAIry is an iOS application that automatically generates personalized daily journal entries by aggregating data from multiple sources including photos, Apple Pay transactions, health data (steps), and location information. The app creates a narrative summary of the user's day and delivers it via push notification at a scheduled time (11 PM by default).

## Requirements

### Requirement 1

**User Story:** As a user, I want the app to automatically collect my daily data from various sources, so that I can have a comprehensive record of my activities without manual input.

#### Acceptance Criteria

1. WHEN the scheduled time arrives (11 PM) THEN the system SHALL retrieve the photo of the day from the user's photo library
2. WHEN collecting daily data THEN the system SHALL fetch Apple Pay transaction history for the current day
3. WHEN gathering health information THEN the system SHALL retrieve step count and activity data from HealthKit
4. WHEN processing location data THEN the system SHALL access location history to determine places visited
5. IF any data source is unavailable THEN the system SHALL continue processing with available data sources

### Requirement 2

**User Story:** As a user, I want the app to intelligently analyze my data using AI and create a meaningful daily narrative, so that I can understand my day's activities in context.

#### Acceptance Criteria

1. WHEN processing collected data THEN the system SHALL send the aggregated data to Anthropic Claude 4.5 API for analysis
2. WHEN calling the Claude API THEN the system SHALL format the data (photos, transactions, steps, locations) into a structured prompt
3. WHEN receiving the AI response THEN the system SHALL generate a coherent narrative combining all data sources
4. WHEN the API call fails THEN the system SHALL retry with exponential backoff and provide a fallback message if all retries fail
5. WHEN insufficient data is available THEN the system SHALL still send available data to Claude for partial entry generation

### Requirement 3

**User Story:** As a user, I want to receive a notification when my daily entry is ready, so that I can review my automatically generated journal entry.

#### Acceptance Criteria

1. WHEN the daily entry generation is complete THEN the system SHALL send a push notification to the user
2. WHEN the user taps the notification THEN the system SHALL open the app and display the generated entry
3. WHEN the notification is sent THEN it SHALL include a preview of the day's highlights
4. IF the user has disabled notifications THEN the system SHALL still generate the entry and make it available in-app

### Requirement 4

**User Story:** As a user, I want to grant appropriate permissions for data access, so that the app can function while maintaining my privacy control.

#### Acceptance Criteria

1. WHEN the app first launches THEN the system SHALL request permission for Photos access
2. WHEN setting up the app THEN the system SHALL request HealthKit permissions for step and activity data
3. WHEN configuring location features THEN the system SHALL request location access permissions
4. WHEN requesting permissions THEN the system SHALL explain why each permission is needed
5. IF a permission is denied THEN the system SHALL gracefully handle the limitation and inform the user of reduced functionality

### Requirement 5

**User Story:** As a user, I want to view my historical daily entries, so that I can look back at previous days and track patterns over time.

#### Acceptance Criteria

1. WHEN opening the app THEN the user SHALL see a list of previously generated daily entries
2. WHEN viewing the entry list THEN entries SHALL be organized chronologically with the most recent first
3. WHEN tapping on a specific entry THEN the system SHALL display the full narrative for that day
4. WHEN viewing an entry THEN the user SHALL see the associated photo of the day if available
5. WHEN no entries exist THEN the system SHALL display an appropriate onboarding message

### Requirement 6

**User Story:** As a user, I want the app to work reliably in the background, so that my daily entries are generated even when I'm not actively using the app.

#### Acceptance Criteria

1. WHEN the scheduled time arrives THEN the system SHALL execute the data collection and generation process in the background
2. WHEN the app is backgrounded THEN the system SHALL maintain the scheduled task
3. WHEN iOS limits background execution THEN the system SHALL handle graceful degradation
4. WHEN background processing fails THEN the system SHALL retry the next time the app becomes active
5. IF background app refresh is disabled THEN the system SHALL inform the user of the limitation