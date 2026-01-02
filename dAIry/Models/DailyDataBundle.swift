import Foundation
import Photos
import HealthKit
import CoreLocation
import PassKit

// MARK: - Daily Data Bundle

/// A comprehensive data structure that holds all collected daily data from various sources
struct DailyDataBundle {
    let date: Date
    let photoOfTheDay: PHAsset?
    let stepCount: Int
    let activitySummary: HKActivitySummary?
    let locations: [CLLocation]
    let transactions: [PKPayment]
    
    // MARK: - Initialization
    
    init(
        date: Date,
        photoOfTheDay: PHAsset? = nil,
        stepCount: Int = 0,
        activitySummary: HKActivitySummary? = nil,
        locations: [CLLocation] = [],
        transactions: [PKPayment] = []
    ) {
        self.date = date
        self.photoOfTheDay = photoOfTheDay
        self.stepCount = stepCount
        self.activitySummary = activitySummary
        self.locations = locations
        self.transactions = transactions
    }
}

// MARK: - Validation Methods

extension DailyDataBundle {
    /// Validates if the data bundle contains sufficient data for processing
    /// - Returns: True if the bundle has meaningful data, false otherwise
    func isValid() -> Bool {
        return hasAnyData() && isDateValid()
    }
    
    /// Checks if the bundle contains any data from any source
    /// - Returns: True if at least one data source has content
    func hasAnyData() -> Bool {
        return photoOfTheDay != nil ||
               stepCount > 0 ||
               activitySummary != nil ||
               !locations.isEmpty ||
               !transactions.isEmpty
    }
    
    /// Validates that the date is reasonable (not in the future, not too old)
    /// - Returns: True if the date is valid for processing
    func isDateValid() -> Bool {
        let now = Date()
        let calendar = Calendar.current
        
        // Date should not be in the future
        guard date <= now else { return false }
        
        // Date should not be more than 1 year old
        guard let oneYearAgo = calendar.date(byAdding: .year, value: -1, to: now),
              date >= oneYearAgo else { return false }
        
        return true
    }
    
    /// Gets the count of available data sources
    /// - Returns: Number of data sources that have content
    func availableDataSourcesCount() -> Int {
        var count = 0
        if photoOfTheDay != nil { count += 1 }
        if stepCount > 0 { count += 1 }
        if activitySummary != nil { count += 1 }
        if !locations.isEmpty { count += 1 }
        if !transactions.isEmpty { count += 1 }
        return count
    }
}

// MARK: - Formatting Methods

extension DailyDataBundle {
    /// Formats the date for display purposes
    /// - Returns: Formatted date string
    func formattedDate() -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
    
    /// Creates a summary description of available data
    /// - Returns: Human-readable summary of the data bundle contents
    func dataSummary() -> String {
        var components: [String] = []
        
        if photoOfTheDay != nil {
            components.append("Photo")
        }
        
        if stepCount > 0 {
            components.append("\(stepCount) steps")
        }
        
        if activitySummary != nil {
            components.append("Activity data")
        }
        
        if !locations.isEmpty {
            components.append("\(locations.count) location\(locations.count == 1 ? "" : "s")")
        }
        
        if !transactions.isEmpty {
            components.append("\(transactions.count) transaction\(transactions.count == 1 ? "" : "s")")
        }
        
        if components.isEmpty {
            return "No data available"
        }
        
        return components.joined(separator: ", ")
    }
    
    /// Formats step count with proper formatting
    /// - Returns: Formatted step count string
    func formattedStepCount() -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: stepCount)) ?? "0"
    }
    
    /// Gets the total transaction amount if available
    /// - Returns: Total amount spent in transactions, or nil if no transactions
    func totalTransactionAmount() -> Decimal? {
        guard !transactions.isEmpty else { return nil }
        
        // Note: PKPayment doesn't directly expose transaction amounts
        // This would need to be implemented based on actual transaction data structure
        // For now, return nil to indicate amount is not available
        return nil
    }
    
    /// Formats the total transaction amount for display
    /// - Returns: Formatted currency string or nil if no transactions
    func formattedTransactionAmount() -> String? {
        guard let total = totalTransactionAmount() else { return nil }
        
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: total as NSDecimalNumber)
    }
}

// MARK: - Data Quality Assessment

extension DailyDataBundle {
    /// Assesses the quality of the data bundle for AI processing
    /// - Returns: DataQuality enum indicating the richness of available data
    func assessDataQuality() -> DataQuality {
        let sourceCount = availableDataSourcesCount()
        
        switch sourceCount {
        case 0:
            return .noData
        case 1:
            return .minimal
        case 2:
            return .moderate
        case 3:
            return .good
        case 4...5:
            return .excellent
        default:
            return .excellent
        }
    }
    
    /// Gets missing data sources for user feedback
    /// - Returns: Array of DataSource enums that have no data
    func getMissingDataSources() -> [DataSource] {
        var missing: [DataSource] = []
        
        if photoOfTheDay == nil {
            missing.append(.photos)
        }
        
        if stepCount == 0 && activitySummary == nil {
            missing.append(.health)
        }
        
        if locations.isEmpty {
            missing.append(.location)
        }
        
        if transactions.isEmpty {
            missing.append(.wallet)
        }
        
        return missing
    }
}

// MARK: - Data Quality Enumeration

enum DataQuality: String, CaseIterable {
    case noData = "No Data"
    case minimal = "Minimal"
    case moderate = "Moderate"
    case good = "Good"
    case excellent = "Excellent"
    
    var description: String {
        switch self {
        case .noData:
            return "No data available for processing"
        case .minimal:
            return "Limited data available - basic entry possible"
        case .moderate:
            return "Moderate data available - good entry possible"
        case .good:
            return "Rich data available - detailed entry possible"
        case .excellent:
            return "Comprehensive data available - excellent entry possible"
        }
    }
    
    var canGenerateEntry: Bool {
        return self != .noData
    }
}

// MARK: - Codable Support

extension DailyDataBundle: Codable {
    enum CodingKeys: String, CodingKey {
        case date
        case stepCount
        case locationsData
        case hasPhoto
        case hasActivitySummary
        case transactionCount
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        date = try container.decode(Date.self, forKey: .date)
        stepCount = try container.decode(Int.self, forKey: .stepCount)
        
        // Note: PHAsset, HKActivitySummary, CLLocation, and PKPayment
        // are not directly Codable, so we store minimal representations
        photoOfTheDay = nil // Will need special handling if persistence is required
        activitySummary = nil // Will need special handling if persistence is required
        locations = [] // Will need special handling if persistence is required
        transactions = [] // Will need special handling if persistence is required
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(date, forKey: .date)
        try container.encode(stepCount, forKey: .stepCount)
        try container.encode(photoOfTheDay != nil, forKey: .hasPhoto)
        try container.encode(activitySummary != nil, forKey: .hasActivitySummary)
        try container.encode(transactions.count, forKey: .transactionCount)
        
        // Encode location data as coordinate pairs
        let locationData = locations.map { ["lat": $0.coordinate.latitude, "lng": $0.coordinate.longitude] }
        try container.encode(locationData, forKey: .locationsData)
    }
}