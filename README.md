# dAIry - AI-Powered Daily Journal iOS App

dAIry is an iOS application that automatically generates personalized daily journal entries by aggregating data from multiple sources and processing it through AI.

## Project Structure

```
dAIry/
├── dAIry.xcodeproj/           # Xcode project file
├── dAIry/                     # Main app source code
│   ├── dAIryApp.swift         # Main app entry point
│   ├── ContentView.swift      # Main content view
│   ├── Persistence.swift      # Core Data stack
│   ├── Info.plist            # App configuration and permissions
│   ├── DataModel.xcdatamodeld/ # Core Data model
│   ├── Assets.xcassets/       # App assets and icons
│   ├── Preview Content/       # SwiftUI preview assets
│   ├── Models/               # Data models and entities
│   ├── Services/             # External service integrations
│   ├── Views/                # SwiftUI views
│   └── Managers/             # Business logic managers
└── README.md                 # This file
```

## Features

- **Automatic Data Collection**: Gathers photos, health data, location, and Apple Pay transactions
- **AI-Powered Narratives**: Uses Anthropic Claude 4.5 to generate meaningful daily summaries
- **Background Processing**: Runs automatically at scheduled times
- **Privacy-First**: All data stored locally with explicit permission requests
- **SwiftUI Interface**: Modern iOS interface for viewing diary entries

## Framework Dependencies

The app integrates with the following iOS frameworks:

- **SwiftUI**: Modern declarative UI framework
- **Core Data**: Local data persistence
- **Photos**: Access to photo library for "photo of the day"
- **HealthKit**: Step count and activity data
- **Core Location**: Location history and significant locations
- **PassKit**: Apple Pay transaction history
- **User Notifications**: Daily entry completion notifications
- **Background Tasks**: Scheduled background processing

## Privacy & Permissions

The app requests the following permissions with clear usage descriptions:

- **Photo Library Access**: To include daily photos in journal entries
- **Health Data Access**: To include step count and activity information
- **Location Access**: To include places visited in daily summaries
- **Notification Permission**: To notify when daily entries are ready
- **Background App Refresh**: To generate entries automatically

## Development Status

This project structure has been set up with:
- ✅ iOS project configuration with SwiftUI and Core Data
- ✅ Required framework imports
- ✅ Info.plist with privacy usage descriptions
- ✅ Organized folder structure for Models, Services, Views, and Managers
- ✅ Core Data model with DairyEntry entity
- ✅ Basic app structure and persistence layer

## Next Steps

Follow the implementation plan in `.kiro/specs/dairy-ios-app/tasks.md` to continue development:

1. Implement Core Data stack and data models
2. Create data collection protocols and implementations
3. Integrate with iOS frameworks (Photos, HealthKit, etc.)
4. Implement Claude API integration
5. Build SwiftUI user interface
6. Add background processing and notifications

## Requirements

- iOS 17.0+
- Xcode 15.0+
- Swift 5.9+
- Valid Apple Developer account for device testing (due to HealthKit requirement)