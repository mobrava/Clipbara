import AppKit
import Foundation
import ImageIO

/// Card thumbnails, decoded at the size the card draws them.
///
/// The limit counts decoded bytes, which is what the cache holds. It used to
/// count PNG bytes, tens of KB per thumbnail against about 1 MB decoded, so
/// in practice only the 180-image count limit applied.
struct ThumbnailImageCache {
    private nonisolated(unsafe) static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 180
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()

    /// - Parameter maxPixelSize: The longest side the card can draw, in pixels.
    static func image(for item: ClipboardItem, maxPixelSize: Int) -> NSImage? {
        let cacheKey = "\(item.id.uuidString)-\(maxPixelSize)" as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }

        let data = item.thumbnailData ?? item.rawData
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let image = NSImage(cgImage: thumbnail, size: .zero)
        cache.setObject(image, forKey: cacheKey, cost: thumbnail.bytesPerRow * thumbnail.height)
        return image
    }
}
