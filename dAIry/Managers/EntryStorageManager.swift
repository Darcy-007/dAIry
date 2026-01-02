import Foundation
import CoreData
import Combine
import os.log

// MARK: - Protocol Definition

protocol EntryStorageManagerProtocol {
    func saveEntry(_ entry: DairyEntry) async throws
    func fetchEntries() async throws -> [DairyEntry]
    func fetchEntry(for date: Date) async throws -> DairyEntry?
    func deleteEntry(_ entry: DairyEntry) async throws
    func deleteEntry(for date: Date) async throws -> Bool
    func entryExists(for date: Date) async throws -> Bool
}

// MARK: - Storage Errors

enum EntryStorageError: LocalizedError {
    case contextNotAvailable
    case entryNotFound
    case saveFailed(Error)
    case fetchFailed(Error)
    case deleteFailed(Error)
    case duplicateEntry(Date)
    case validationFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .contextNotAvailable:
            return "Core Data context is not available"
        case .entryNotFound:
            return "Diary entry not found"
        case .saveFailed(let error):
            return "Failed to save diary entry: \(error.localizedDescription)"
        case .fetchFailed(let error):
            return "Failed to fetch diary entries: \(error.localizedDescription)"
        case .deleteFailed(let error):
            return "Failed to delete diary entry: \(error.localizedDescription)"
        case .duplicateEntry(let date):
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            return "A diary entry for \(formatter.string(from: date)) already exists"
        case .validationFailed(let message):
            return "Validation failed: \(message)"
        }
    }
}

// MARK: - Implementation

class EntryStorageManager: EntryStorageManagerProtocol, ObservableObject {
    
    private let persistenceController: PersistenceController
    private let logger = Logger(subsystem: "com.dairy.app", category: "EntryStorageManager")
    
    init(persistenceController: PersistenceController = .shared) {
        self.persistenceController = persistenceController
    }
    
    // MARK: - Save Operations
    
    func saveEntry(_ entry: DairyEntry) async throws {
        let context = entry.managedObjectContext ?? persistenceController.container.viewContext
        
        try await context.perform {
            do {
                // Check for duplicate entries on the same date
                guard let entryDate = entry.date else {
                    throw EntryStorageError.validationFailed("Entry date is required")
                }
                if try self.syncEntryExists(for: entryDate, in: context, excluding: entry) {
                    throw EntryStorageError.duplicateEntry(entryDate)
                }
                
                try context.save()
                self.logger.info("Successfully saved diary entry for date: \(entryDate)")
            } catch {
                self.logger.error("Failed to save diary entry: \(error.localizedDescription)")
                throw EntryStorageError.saveFailed(error)
            }
        }
    }
    
    // MARK: - Fetch Operations
    
    func fetchEntries() async throws -> [DairyEntry] {
        let context = persistenceController.container.viewContext
        
        return try await context.perform {
            let request: NSFetchRequest<DairyEntry> = NSFetchRequest<DairyEntry>(entityName: "DairyEntry")
            
            // Sort by date descending (most recent first)
            request.sortDescriptors = [
                NSSortDescriptor(keyPath: \DairyEntry.date, ascending: false)
            ]
            
            do {
                let entries = try context.fetch(request)
                self.logger.info("Successfully fetched \(entries.count) diary entries")
                return entries
            } catch {
                self.logger.error("Failed to fetch diary entries: \(error.localizedDescription)")
                throw EntryStorageError.fetchFailed(error)
            }
        }
    }
    
    func fetchEntry(for date: Date) async throws -> DairyEntry? {
        let context = persistenceController.container.viewContext
        
        return try await context.perform {
            let request: NSFetchRequest<DairyEntry> = NSFetchRequest<DairyEntry>(entityName: "DairyEntry")
            
            // Create date range for the entire day
            let calendar = Calendar.current
            let startOfDay = calendar.startOfDay(for: date)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
            
            request.predicate = NSPredicate(
                format: "date >= %@ AND date < %@",
                startOfDay as NSDate,
                endOfDay as NSDate
            )
            request.fetchLimit = 1
            
            do {
                let entries = try context.fetch(request)
                let entry = entries.first
                
                if let entry = entry {
                    self.logger.info("Successfully fetched diary entry for date: \(date)")
                } else {
                    self.logger.info("No diary entry found for date: \(date)")
                }
                
                return entry
            } catch {
                self.logger.error("Failed to fetch diary entry for date \(date): \(error.localizedDescription)")
                throw EntryStorageError.fetchFailed(error)
            }
        }
    }
    
    // MARK: - Delete Operations
    
    func deleteEntry(_ entry: DairyEntry) async throws {
        guard let context = entry.managedObjectContext else {
            throw EntryStorageError.contextNotAvailable
        }
        
        try await context.perform {
            do {
                context.delete(entry)
                try context.save()
                if let entryDate = entry.date {
                    self.logger.info("Successfully deleted diary entry for date: \(entryDate)")
                } else {
                    self.logger.info("Successfully deleted diary entry")
                }
            } catch {
                self.logger.error("Failed to delete diary entry: \(error.localizedDescription)")
                throw EntryStorageError.deleteFailed(error)
            }
        }
    }
    
    func deleteEntry(for date: Date) async throws -> Bool {
        guard let entry = try await fetchEntry(for: date) else {
            logger.info("No diary entry found to delete for date: \(date)")
            return false
        }
        
        try await deleteEntry(entry)
        return true
    }
    
    // MARK: - Utility Operations
    
    func entryExists(for date: Date) async throws -> Bool {
        let entry = try await fetchEntry(for: date)
        return entry != nil
    }
    
    // MARK: - Private Helper Methods
    
    private func syncEntryExists(for date: Date, in context: NSManagedObjectContext, excluding entry: DairyEntry? = nil) throws -> Bool {
        let request: NSFetchRequest<DairyEntry> = NSFetchRequest<DairyEntry>(entityName: "DairyEntry")
        
        // Create date range for the entire day
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        var predicates = [NSPredicate(
            format: "date >= %@ AND date < %@",
            startOfDay as NSDate,
            endOfDay as NSDate
        )]
        
        // Exclude the current entry if provided
        if let entry = entry, !entry.objectID.isTemporaryID {
            predicates.append(NSPredicate(format: "SELF != %@", entry))
        }
        
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.fetchLimit = 1
        
        let count = try context.count(for: request)
        return count > 0
    }
}

// MARK: - Background Context Support

extension EntryStorageManager {
    
    /// Creates a new diary entry in a background context
    func createEntry(date: Date, narrative: String, stepCount: Int32, photoAssetID: String? = nil) async throws -> DairyEntry {
        let backgroundContext = persistenceController.newBackgroundContext()
        
        let objectID = try await backgroundContext.perform {
            // Check for existing entry
            if try self.syncEntryExists(for: date, in: backgroundContext) {
                throw EntryStorageError.duplicateEntry(date)
            }
            
            let entry = DairyEntry(context: backgroundContext)
            entry.date = date
            entry.narrative = narrative
            entry.stepCount = stepCount
            entry.photoAssetID = photoAssetID
            entry.createdAt = Date()
            
            do {
                try backgroundContext.save()
                self.logger.info("Successfully created diary entry in background context for date: \(date)")
                return entry.objectID
            } catch {
                self.logger.error("Failed to create diary entry in background context: \(error.localizedDescription)")
                throw EntryStorageError.saveFailed(error)
            }
        }
        
        // Return the entry from the main context
        let mainContext = persistenceController.container.viewContext
        return try await mainContext.perform {
            guard let entry = try? mainContext.existingObject(with: objectID) as? DairyEntry else {
                throw EntryStorageError.entryNotFound
            }
            return entry
        }
    }
    
    /// Updates an existing diary entry in a background context
    func updateEntry(for date: Date, narrative: String? = nil, stepCount: Int32? = nil, photoAssetID: String? = nil) async throws -> DairyEntry? {
        let backgroundContext = persistenceController.newBackgroundContext()
        
        let objectID: NSManagedObjectID? = try await backgroundContext.perform {
            let request: NSFetchRequest<DairyEntry> = NSFetchRequest<DairyEntry>(entityName: "DairyEntry")
            
            // Create date range for the entire day
            let calendar = Calendar.current
            let startOfDay = calendar.startOfDay(for: date)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
            
            request.predicate = NSPredicate(
                format: "date >= %@ AND date < %@",
                startOfDay as NSDate,
                endOfDay as NSDate
            )
            request.fetchLimit = 1
            
            do {
                let entries = try backgroundContext.fetch(request)
                guard let entry = entries.first else {
                    self.logger.info("No diary entry found to update for date: \(date)")
                    return nil
                }
                
                // Update provided fields
                if let narrative = narrative {
                    entry.narrative = narrative
                }
                if let stepCount = stepCount {
                    entry.stepCount = stepCount
                }
                if let photoAssetID = photoAssetID {
                    entry.photoAssetID = photoAssetID
                }
                
                try backgroundContext.save()
                self.logger.info("Successfully updated diary entry for date: \(date)")
                return entry.objectID
            } catch {
                self.logger.error("Failed to update diary entry: \(error.localizedDescription)")
                throw EntryStorageError.saveFailed(error)
            }
        }
        
        // Return the entry from the main context if we have an objectID
        guard let objectID = objectID else {
            return nil
        }
        
        let mainContext = persistenceController.container.viewContext
        return try await mainContext.perform {
            guard let entry = try? mainContext.existingObject(with: objectID) as? DairyEntry else {
                throw EntryStorageError.entryNotFound
            }
            return entry
        }
    }
}