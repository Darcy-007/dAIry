import Foundation
import Photos
import UIKit
import Combine

/// Implementation of PhotosDataCollectorProtocol for accessing user's photo library
class PhotosDataCollector: PhotosDataCollectorProtocol, ObservableObject {
    
    // MARK: - Private Properties
    
    private let photoLibrary = PHPhotoLibrary.shared()
    
    // MARK: - Public Methods
    
    /// Retrieves the photo of the day for a specific date
    /// - Parameter date: The date to search for photos
    /// - Returns: PHAsset representing the photo of the day, or nil if no photo found
    func getPhotoOfTheDay(for date: Date) async throws -> PHAsset? {
        // Check authorization status first
        let status = getPhotosAuthorizationStatus()
        guard status == .authorized || status == .limited else {
            throw DataCollectionError.permissionDenied(source: .photos)
        }
        
        // Create date range for the entire day
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        
        // Create fetch options to get photos from the specified date
        let fetchOptions = PHFetchOptions()
        fetchOptions.predicate = NSPredicate(
            format: "creationDate >= %@ AND creationDate < %@",
            startOfDay as NSDate,
            endOfDay as NSDate
        )
        
        // Sort by creation date descending to get the most recent photo first
        fetchOptions.sortDescriptors = [
            NSSortDescriptor(key: "creationDate", ascending: false)
        ]
        
        // Only fetch images (not videos)
        fetchOptions.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            fetchOptions.predicate!,
            NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        ])
        
        // Limit to 1 result since we only want the photo of the day
        fetchOptions.fetchLimit = 1
        
        // Fetch the assets
        let assets = PHAsset.fetchAssets(with: .image, options: fetchOptions)
        
        // Return the first (most recent) photo if available
        return assets.firstObject
    }
    
    /// Requests permission to access the user's photo library
    /// - Returns: The authorization status after the request
    func requestPhotosPermission() async -> PHAuthorizationStatus {
        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: status)
            }
        }
    }
    
    /// Gets the current authorization status for photos
    /// - Returns: Current PHAuthorizationStatus
    func getPhotosAuthorizationStatus() -> PHAuthorizationStatus {
        return PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }
}

// MARK: - Private Extensions

private extension PhotosDataCollector {
    
    /// Helper method to get multiple photos from a date range if needed for future enhancements
    /// - Parameters:
    ///   - startDate: Start date for photo search
    ///   - endDate: End date for photo search
    ///   - limit: Maximum number of photos to return
    /// - Returns: Array of PHAsset objects
    func getPhotos(from startDate: Date, to endDate: Date, limit: Int = 10) async throws -> [PHAsset] {
        let status = getPhotosAuthorizationStatus()
        guard status == .authorized || status == .limited else {
            throw DataCollectionError.permissionDenied(source: .photos)
        }
        
        let fetchOptions = PHFetchOptions()
        fetchOptions.predicate = NSPredicate(
            format: "creationDate >= %@ AND creationDate <= %@",
            startDate as NSDate,
            endDate as NSDate
        )
        fetchOptions.sortDescriptors = [
            NSSortDescriptor(key: "creationDate", ascending: false)
        ]
        fetchOptions.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            fetchOptions.predicate!,
            NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        ])
        fetchOptions.fetchLimit = limit
        
        let assets = PHAsset.fetchAssets(with: .image, options: fetchOptions)
        var photoAssets: [PHAsset] = []
        
        assets.enumerateObjects { asset, _, _ in
            photoAssets.append(asset)
        }
        
        return photoAssets
    }
}