import CoreData
import os.log

struct PersistenceController {
    static let shared = PersistenceController()
    
    private static let logger = Logger(subsystem: "com.dairy.app", category: "CoreData")

    static var preview: PersistenceController = {
        let result = PersistenceController(inMemory: true)
        let viewContext = result.container.viewContext
        
        // Add sample data for previews
        let sampleEntry = DairyEntry(context: viewContext)
        sampleEntry.date = Date()
        sampleEntry.narrative = "Today was a wonderful day filled with new experiences and meaningful connections. I walked through the park, grabbed coffee with a friend, and spent some time reading a great book."
        sampleEntry.stepCount = 8500
        sampleEntry.photoAssetID = "sample-photo-id"
        sampleEntry.createdAt = Date()
        
        let yesterdayEntry = DairyEntry(context: viewContext)
        yesterdayEntry.date = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        yesterdayEntry.narrative = "Yesterday was productive and fulfilling. I completed several important tasks and enjoyed a peaceful evening at home."
        yesterdayEntry.stepCount = 6200
        yesterdayEntry.createdAt = Date()
        
        do {
            try viewContext.save()
        } catch {
            logger.error("Failed to save preview data: \(error.localizedDescription)")
        }
        return result
    }()

    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "DataModel")
        
        if inMemory {
            // Use in-memory store for testing
            let storeDescription = NSPersistentStoreDescription()
            storeDescription.type = NSInMemoryStoreType
            storeDescription.shouldAddStoreAsynchronously = false
            container.persistentStoreDescriptions = [storeDescription]
        } else {
            // Configure persistent store for production
            let storeDescription = container.persistentStoreDescriptions.first
            storeDescription?.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            storeDescription?.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
        }
        
        container.loadPersistentStores { storeDescription, error in
            if let error = error as NSError? {
                Self.logger.error("Core Data failed to load store: \(error.localizedDescription)")
                
                // In production, you might want to handle this more gracefully
                // For now, we'll crash to ensure data integrity issues are caught during development
                fatalError("Unresolved Core Data error \(error), \(error.userInfo)")
            } else {
                Self.logger.info("Core Data store loaded successfully: \(storeDescription.url?.absoluteString ?? "unknown")")
            }
        }
        
        // Configure the view context
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        
        // Set up background context configuration
        container.viewContext.undoManager = nil
        container.viewContext.shouldDeleteInaccessibleFaults = true
    }
    
    // MARK: - Background Context
    
    func newBackgroundContext() -> NSManagedObjectContext {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        context.undoManager = nil
        return context
    }
    
    // MARK: - Save Context
    
    func save() {
        let context = container.viewContext
        
        if context.hasChanges {
            do {
                try context.save()
                Self.logger.info("Main context saved successfully")
            } catch {
                Self.logger.error("Failed to save main context: \(error.localizedDescription)")
                // Handle the error appropriately for your app
            }
        }
    }
    
    func saveContext(_ context: NSManagedObjectContext) {
        if context.hasChanges {
            do {
                try context.save()
                Self.logger.info("Background context saved successfully")
            } catch {
                Self.logger.error("Failed to save background context: \(error.localizedDescription)")
                // Handle the error appropriately for your app
            }
        }
    }
}