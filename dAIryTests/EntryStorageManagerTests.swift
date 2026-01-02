import XCTest
import CoreData
@testable import dAIry

final class EntryStorageManagerTests: XCTestCase {
    
    var storageManager: EntryStorageManager!
    var testPersistenceController: PersistenceController!
    
    // Instance counter to ensure unique dates within each test
    private var testDateCounter: TimeInterval = 0
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        
        // Reset the test counter for each test
        testDateCounter = 0
        
        // Create a completely fresh in-memory Core Data stack for each test
        testPersistenceController = PersistenceController(inMemory: true)
        storageManager = EntryStorageManager(persistenceController: testPersistenceController)
        
        // Ensure the context is clean
        let context = testPersistenceController.container.viewContext
        context.reset()
        
        // Clear any existing data
        clearAllEntries()
    }
    

    
    private func clearAllEntries() {
        let context = testPersistenceController.container.viewContext
        
        // Use simple fetch and delete approach for in-memory stores
        do {
            let fetchRequest: NSFetchRequest<DairyEntry> = NSFetchRequest<DairyEntry>(entityName: "DairyEntry")
            let entries = try context.fetch(fetchRequest)
            for entry in entries {
                context.delete(entry)
            }
            if context.hasChanges {
                try context.save()
            }
            
            // Also clear any background contexts
            let backgroundContext = testPersistenceController.newBackgroundContext()
            let backgroundFetchRequest: NSFetchRequest<DairyEntry> = NSFetchRequest<DairyEntry>(entityName: "DairyEntry")
            let backgroundEntries = try backgroundContext.fetch(backgroundFetchRequest)
            for entry in backgroundEntries {
                backgroundContext.delete(entry)
            }
            if backgroundContext.hasChanges {
                try backgroundContext.save()
            }
        } catch {
            print("Failed to clear entries: \(error)")
        }
    }
    
    private func uniqueDate() -> Date {
        // Use an instance counter to ensure unique dates within each test
        testDateCounter += 1
        // Use a base date far in the past and add the counter plus a random component
        let baseTimestamp: TimeInterval = 946684800 // Jan 1, 2000
        let randomOffset = TimeInterval(arc4random_uniform(1000000)) // Add random component
        return Date(timeIntervalSince1970: baseTimestamp + testDateCounter + randomOffset)
    }
    
    override func tearDownWithError() throws {
        // Clear data after each test
        clearAllEntries()
        
        // Reset all contexts to ensure clean state
        testPersistenceController?.container.viewContext.reset()
        
        // Nil out references to ensure proper cleanup
        storageManager = nil
        testPersistenceController = nil
        
        try super.tearDownWithError()
    }
    
    // MARK: - Save Entry Tests
    
    func testSaveEntry_Success() async throws {
        // Given
        let context = testPersistenceController.container.viewContext
        let entry = DairyEntry(context: context)
        entry.date = uniqueDate()
        entry.narrative = "Test narrative"
        entry.stepCount = 5000
        entry.createdAt = Date()
        
        // When
        try await storageManager.saveEntry(entry)
        
        // Then
        let fetchedEntries = try await storageManager.fetchEntries()
        XCTAssertEqual(fetchedEntries.count, 1)
        XCTAssertEqual(fetchedEntries.first?.narrative, "Test narrative")
        XCTAssertEqual(fetchedEntries.first?.stepCount, 5000)
    }
    
    func testSaveEntry_DuplicateDate_ThrowsError() async throws {
        // Given
        let context = testPersistenceController.container.viewContext
        let date = uniqueDate()
        
        // Create first entry
        let entry1 = DairyEntry(context: context)
        entry1.date = date
        entry1.narrative = "First entry"
        entry1.stepCount = 5000
        entry1.createdAt = Date()
        
        try await storageManager.saveEntry(entry1)
        
        // Create second entry with same date
        let entry2 = DairyEntry(context: context)
        entry2.date = date
        entry2.narrative = "Second entry"
        entry2.stepCount = 6000
        entry2.createdAt = Date()
        
        // When & Then
        do {
            try await storageManager.saveEntry(entry2)
            XCTFail("Expected EntryStorageError.duplicateEntry to be thrown")
        } catch let error as EntryStorageError {
            if case .duplicateEntry(let duplicateDate) = error {
                XCTAssertEqual(Calendar.current.startOfDay(for: duplicateDate), 
                              Calendar.current.startOfDay(for: date))
            } else {
                XCTFail("Expected duplicateEntry error, got \(error)")
            }
        }
    }
    
    // MARK: - Fetch Entries Tests
    
    func testFetchEntries_EmptyDatabase_ReturnsEmptyArray() async throws {
        // When
        let entries = try await storageManager.fetchEntries()
        
        // Then
        XCTAssertTrue(entries.isEmpty)
    }
    
    func testFetchEntries_MultipleEntries_ReturnsSortedByDateDescending() async throws {
        // Given
        let context = testPersistenceController.container.viewContext
        let baseDate = uniqueDate()
        let today = baseDate
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: baseDate)!
        let twoDaysAgo = Calendar.current.date(byAdding: .day, value: -2, to: baseDate)!
        
        // Create entries in random order
        let entry2 = DairyEntry(context: context)
        entry2.date = yesterday
        entry2.narrative = "Yesterday's entry"
        entry2.stepCount = 4000
        entry2.createdAt = Date()
        
        let entry3 = DairyEntry(context: context)
        entry3.date = twoDaysAgo
        entry3.narrative = "Two days ago entry"
        entry3.stepCount = 3000
        entry3.createdAt = Date()
        
        let entry1 = DairyEntry(context: context)
        entry1.date = today
        entry1.narrative = "Today's entry"
        entry1.stepCount = 5000
        entry1.createdAt = Date()
        
        try await storageManager.saveEntry(entry2)
        try await storageManager.saveEntry(entry3)
        try await storageManager.saveEntry(entry1)
        
        // When
        let fetchedEntries = try await storageManager.fetchEntries()
        
        // Then
        XCTAssertEqual(fetchedEntries.count, 3)
        XCTAssertEqual(fetchedEntries[0].narrative, "Today's entry")
        XCTAssertEqual(fetchedEntries[1].narrative, "Yesterday's entry")
        XCTAssertEqual(fetchedEntries[2].narrative, "Two days ago entry")
    }
    
    // MARK: - Fetch Entry by Date Tests
    
    func testFetchEntry_ExistingDate_ReturnsEntry() async throws {
        // Given
        let context = testPersistenceController.container.viewContext
        let targetDate = uniqueDate()
        
        let entry = DairyEntry(context: context)
        entry.date = targetDate
        entry.narrative = "Target entry"
        entry.stepCount = 7500
        entry.createdAt = Date()
        
        try await storageManager.saveEntry(entry)
        
        // When
        let fetchedEntry = try await storageManager.fetchEntry(for: targetDate)
        
        // Then
        XCTAssertNotNil(fetchedEntry)
        XCTAssertEqual(fetchedEntry?.narrative, "Target entry")
        XCTAssertEqual(fetchedEntry?.stepCount, 7500)
    }
    
    func testFetchEntry_NonExistingDate_ReturnsNil() async throws {
        // Given
        let baseDate = uniqueDate()
        let targetDate = baseDate
        let differentDate = Calendar.current.date(byAdding: .day, value: -5, to: baseDate)!
        
        let context = testPersistenceController.container.viewContext
        let entry = DairyEntry(context: context)
        entry.date = differentDate
        entry.narrative = "Different date entry"
        entry.stepCount = 2000
        entry.createdAt = Date()
        
        try await storageManager.saveEntry(entry)
        
        // When
        let fetchedEntry = try await storageManager.fetchEntry(for: targetDate)
        
        // Then
        XCTAssertNil(fetchedEntry)
    }
    
    func testFetchEntry_SameDayDifferentTime_ReturnsEntry() async throws {
        // Given
        let context = testPersistenceController.container.viewContext
        let calendar = Calendar.current
        let baseDate = uniqueDate()
        
        // Create entry at morning time
        let morningComponents = calendar.dateComponents([.year, .month, .day], from: baseDate)
        var morningTime = calendar.dateComponents([.hour, .minute], from: baseDate)
        morningTime.hour = 9
        morningTime.minute = 30
        
        let morningDate = calendar.date(from: morningComponents)!
        let morningDateTime = calendar.date(byAdding: .hour, value: morningTime.hour!, to: morningDate)!
        
        let entry = DairyEntry(context: context)
        entry.date = morningDateTime
        entry.narrative = "Morning entry"
        entry.stepCount = 1000
        entry.createdAt = Date()
        
        try await storageManager.saveEntry(entry)
        
        // Search for entry using evening time of same day
        let eveningDateTime = calendar.date(byAdding: .hour, value: 20, to: morningDate)!
        
        // When
        let fetchedEntry = try await storageManager.fetchEntry(for: eveningDateTime)
        
        // Then
        XCTAssertNotNil(fetchedEntry)
        XCTAssertEqual(fetchedEntry?.narrative, "Morning entry")
    }
    
    // MARK: - Delete Entry Tests
    
    func testDeleteEntry_ExistingEntry_Success() async throws {
        // Given
        let context = testPersistenceController.container.viewContext
        let entry = DairyEntry(context: context)
        entry.date = uniqueDate()
        entry.narrative = "Entry to delete"
        entry.stepCount = 3000
        entry.createdAt = Date()
        
        try await storageManager.saveEntry(entry)
        
        // Verify entry exists
        let entriesBeforeDelete = try await storageManager.fetchEntries()
        XCTAssertEqual(entriesBeforeDelete.count, 1)
        
        // When
        try await storageManager.deleteEntry(entry)
        
        // Then
        let entriesAfterDelete = try await storageManager.fetchEntries()
        XCTAssertTrue(entriesAfterDelete.isEmpty)
    }
    
    func testDeleteEntry_EntryWithoutContext_ThrowsError() async throws {
        // Given
        // Create an entry first, then simulate losing its context
        let context = testPersistenceController.container.viewContext
        let entry = DairyEntry(context: context)
        entry.date = uniqueDate()
        entry.narrative = "Entry without context"
        entry.stepCount = 3000
        entry.createdAt = Date()
        
        try await storageManager.saveEntry(entry)
        
        // Now delete the entry from the context to simulate it being without context
        context.delete(entry)
        try context.save()
        
        // When & Then
        do {
            try await storageManager.deleteEntry(entry)
            XCTFail("Expected EntryStorageError.contextNotAvailable to be thrown")
        } catch let error as EntryStorageError {
            if case .contextNotAvailable = error {
                // Expected error
            } else {
                XCTFail("Expected contextNotAvailable error, got \(error)")
            }
        }
    }
    
    func testDeleteEntryByDate_ExistingDate_ReturnsTrue() async throws {
        // Given
        let context = testPersistenceController.container.viewContext
        let targetDate = uniqueDate()
        
        let entry = DairyEntry(context: context)
        entry.date = targetDate
        entry.narrative = "Entry to delete by date"
        entry.stepCount = 4500
        entry.createdAt = Date()
        
        try await storageManager.saveEntry(entry)
        
        // When
        let wasDeleted = try await storageManager.deleteEntry(for: targetDate)
        
        // Then
        XCTAssertTrue(wasDeleted)
        let remainingEntries = try await storageManager.fetchEntries()
        XCTAssertTrue(remainingEntries.isEmpty)
    }
    
    func testDeleteEntryByDate_NonExistingDate_ReturnsFalse() async throws {
        // Given
        let targetDate = uniqueDate()
        
        // When
        let wasDeleted = try await storageManager.deleteEntry(for: targetDate)
        
        // Then
        XCTAssertFalse(wasDeleted)
    }
    
    // MARK: - Entry Exists Tests
    
    func testEntryExists_ExistingEntry_ReturnsTrue() async throws {
        // Given
        let context = testPersistenceController.container.viewContext
        let targetDate = uniqueDate()
        
        let entry = DairyEntry(context: context)
        entry.date = targetDate
        entry.narrative = "Existing entry"
        entry.stepCount = 6000
        entry.createdAt = Date()
        
        try await storageManager.saveEntry(entry)
        
        // When
        let exists = try await storageManager.entryExists(for: targetDate)
        
        // Then
        XCTAssertTrue(exists)
    }
    
    func testEntryExists_NonExistingEntry_ReturnsFalse() async throws {
        // Given
        let targetDate = uniqueDate()
        
        // When
        let exists = try await storageManager.entryExists(for: targetDate)
        
        // Then
        XCTAssertFalse(exists)
    }
    
    // MARK: - Background Context Tests
    
    func testCreateEntry_BackgroundContext_Success() async throws {
        // Given
        let date = uniqueDate()
        let narrative = "Background created entry"
        let stepCount: Int32 = 8000
        let photoAssetID = "test-photo-id"
        
        // When
        let createdEntry = try await storageManager.createEntry(
            date: date,
            narrative: narrative,
            stepCount: stepCount,
            photoAssetID: photoAssetID
        )
        
        // Then
        XCTAssertEqual(createdEntry.narrative, narrative)
        XCTAssertEqual(createdEntry.stepCount, stepCount)
        XCTAssertEqual(createdEntry.photoAssetID, photoAssetID)
        
        // Verify entry is accessible from main context
        let fetchedEntry = try await storageManager.fetchEntry(for: date)
        XCTAssertNotNil(fetchedEntry)
        XCTAssertEqual(fetchedEntry?.narrative, narrative)
    }
    
    func testCreateEntry_DuplicateDate_ThrowsError() async throws {
        // Given
        let date = uniqueDate()
        
        // Create first entry
        _ = try await storageManager.createEntry(
            date: date,
            narrative: "First entry",
            stepCount: 5000
        )
        
        // When & Then
        do {
            _ = try await storageManager.createEntry(
                date: date,
                narrative: "Duplicate entry",
                stepCount: 6000
            )
            XCTFail("Expected EntryStorageError.duplicateEntry to be thrown")
        } catch let error as EntryStorageError {
            if case .duplicateEntry = error {
                // Expected error
            } else {
                XCTFail("Expected duplicateEntry error, got \(error)")
            }
        }
    }
    
    func testUpdateEntry_ExistingEntry_Success() async throws {
        // Given
        let date = uniqueDate()
        let originalNarrative = "Original narrative"
        let updatedNarrative = "Updated narrative"
        let originalStepCount: Int32 = 5000
        let updatedStepCount: Int32 = 7500
        
        // Create entry
        _ = try await storageManager.createEntry(
            date: date,
            narrative: originalNarrative,
            stepCount: originalStepCount
        )
        
        // When
        let updatedEntry = try await storageManager.updateEntry(
            for: date,
            narrative: updatedNarrative,
            stepCount: updatedStepCount,
            photoAssetID: "updated-photo-id"
        )
        
        // Then
        XCTAssertNotNil(updatedEntry)
        XCTAssertEqual(updatedEntry?.narrative, updatedNarrative)
        XCTAssertEqual(updatedEntry?.stepCount, updatedStepCount)
        XCTAssertEqual(updatedEntry?.photoAssetID, "updated-photo-id")
        
        // Verify changes are persisted
        let fetchedEntry = try await storageManager.fetchEntry(for: date)
        XCTAssertEqual(fetchedEntry?.narrative, updatedNarrative)
        XCTAssertEqual(fetchedEntry?.stepCount, updatedStepCount)
    }
    
    func testUpdateEntry_NonExistingEntry_ReturnsNil() async throws {
        // Given
        let date = uniqueDate()
        
        // When
        let updatedEntry = try await storageManager.updateEntry(
            for: date,
            narrative: "Updated narrative"
        )
        
        // Then
        XCTAssertNil(updatedEntry)
    }
    
    func testUpdateEntry_PartialUpdate_OnlyUpdatesProvidedFields() async throws {
        // Given
        let date = uniqueDate()
        let originalNarrative = "Original narrative"
        let originalStepCount: Int32 = 5000
        let originalPhotoID = "original-photo"
        
        // Create entry
        _ = try await storageManager.createEntry(
            date: date,
            narrative: originalNarrative,
            stepCount: originalStepCount,
            photoAssetID: originalPhotoID
        )
        
        // When - only update narrative
        let updatedEntry = try await storageManager.updateEntry(
            for: date,
            narrative: "Updated narrative only"
        )
        
        // Then
        XCTAssertNotNil(updatedEntry)
        XCTAssertEqual(updatedEntry?.narrative, "Updated narrative only")
        XCTAssertEqual(updatedEntry?.stepCount, originalStepCount) // Should remain unchanged
        XCTAssertEqual(updatedEntry?.photoAssetID, originalPhotoID) // Should remain unchanged
    }
    
    // MARK: - Error Handling Tests
    
    func testErrorHandling_StorageErrors_HaveCorrectDescriptions() {
        // Test error descriptions
        let contextError = EntryStorageError.contextNotAvailable
        XCTAssertEqual(contextError.errorDescription, "Core Data context is not available")
        
        let notFoundError = EntryStorageError.entryNotFound
        XCTAssertEqual(notFoundError.errorDescription, "Diary entry not found")
        
        let duplicateError = EntryStorageError.duplicateEntry(Date())
        XCTAssertTrue(duplicateError.errorDescription?.contains("already exists") == true)
        
        let validationError = EntryStorageError.validationFailed("Test validation message")
        XCTAssertEqual(validationError.errorDescription, "Validation failed: Test validation message")
        
        let saveError = EntryStorageError.saveFailed(NSError(domain: "TestDomain", code: 1, userInfo: nil))
        XCTAssertTrue(saveError.errorDescription?.contains("Failed to save") == true)
        
        let fetchError = EntryStorageError.fetchFailed(NSError(domain: "TestDomain", code: 2, userInfo: nil))
        XCTAssertTrue(fetchError.errorDescription?.contains("Failed to fetch") == true)
        
        let deleteError = EntryStorageError.deleteFailed(NSError(domain: "TestDomain", code: 3, userInfo: nil))
        XCTAssertTrue(deleteError.errorDescription?.contains("Failed to delete") == true)
    }
}