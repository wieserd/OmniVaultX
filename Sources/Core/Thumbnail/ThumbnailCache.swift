import Foundation
import AppKit
import ImageIO
import UniformTypeIdentifiers

public extension Notification.Name {
    static let omniVaultXThumbnailsDidChange = Notification.Name("OmniVaultXThumbnailsDidChange")
}

public final class ThumbnailCache: @unchecked Sendable {
    public static let shared = ThumbnailCache()

    private let memoryCache = NSCache<NSString, NSImage>()
    private let cacheDirectory: URL
    private let diskQueue = DispatchQueue(label: "com.aicomic.omnivaultx.thumbdisk", qos: .utility)
    private let lock = NSLock()
    private var memoryKeysByBase: [String: Set<String>] = [:]

    public init(cacheDirectory: URL? = nil) {
        if let dir = cacheDirectory {
            self.cacheDirectory = dir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            let dir = appSupport
                .appendingPathComponent("OmniVaultX", isDirectory: true)
                .appendingPathComponent("Thumbnails", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.cacheDirectory = dir
        }
        memoryCache.countLimit = 600
    }

    public static func fileSignature(for url: URL) -> String {
        do {
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            let mtimeMs: Int64 = (attrs[.modificationDate] as? Date)
                .map { Int64(($0.timeIntervalSince1970 * 1000.0).rounded()) } ?? 0
            let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
            let dev = (attrs[.systemNumber] as? NSNumber)?.uint64Value ?? 0
            let ino = (attrs[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0
            return "\(mtimeMs)_\(size)_\(dev)_\(ino)"
        } catch {
            return "missing"
        }
    }

    public static func postChangeNotification(assetIds: Set<String>? = nil, filePaths: Set<String>? = nil) {
        var info: [AnyHashable: Any] = [:]
        if let assetIds { info["assetIds"] = assetIds }
        if let filePaths { info["filePaths"] = filePaths }
        let payload = info.isEmpty ? nil : info
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .omniVaultXThumbnailsDidChange, object: nil, userInfo: payload)
        }
    }

    public func cacheFileURL(forKey key: String) -> URL {
        let safeKey = key.replacingOccurrences(of: "/", with: "_")
        return cacheDirectory.appendingPathComponent("\(safeKey).jpg")
    }

    private func signatureFileURL(forKey key: String) -> URL {
        let safeKey = key.replacingOccurrences(of: "/", with: "_")
        return cacheDirectory.appendingPathComponent("\(safeKey).sig")
    }

    private func trackMemoryKey(_ memKey: String, forBaseKey baseKey: String) {
        lock.lock()
        var set = memoryKeysByBase[baseKey] ?? []
        set.insert(memKey)
        memoryKeysByBase[baseKey] = set
        lock.unlock()
    }

    public func cachedImage(forKey key: String) -> NSImage? {
        if let mem = memoryCache.object(forKey: key as NSString) {
            return mem
        }
        let diskURL = cacheFileURL(forKey: key)
        if FileManager.default.fileExists(atPath: diskURL.path),
           let diskImg = NSImage(contentsOf: diskURL) {
            memoryCache.setObject(diskImg, forKey: key as NSString)
            trackMemoryKey(key, forBaseKey: key)
            return diskImg
        }
        return nil
    }

    public func cachedImage(forKey key: String, fileURL: URL) -> NSImage? {
        let sig = Self.fileSignature(for: fileURL)
        guard sig != "missing" else { return nil }

        let memKey = "\(key)|\(sig)"
        if let mem = memoryCache.object(forKey: memKey as NSString) {
            return mem
        }

        let diskURL = cacheFileURL(forKey: key)
        let sigURL = signatureFileURL(forKey: key)
        if let savedSigData = try? Data(contentsOf: sigURL),
           let savedSig = String(data: savedSigData, encoding: .utf8),
           savedSig == sig,
           FileManager.default.fileExists(atPath: diskURL.path),
           let diskImg = NSImage(contentsOf: diskURL) {
            memoryCache.setObject(diskImg, forKey: memKey as NSString)
            trackMemoryKey(memKey, forBaseKey: key)
            return diskImg
        }
        return nil
    }

    public func thumbnail(forKey key: String, fileURL: URL, maxPixelSize: CGFloat = 480) async -> NSImage? {
        if let existing = cachedImage(forKey: key, fileURL: fileURL) {
            return existing
        }

        let diskURL = cacheFileURL(forKey: key)
        let sigURL = signatureFileURL(forKey: key)
        let result: (cgImage: CGImage, sig: String)? = await Task.detached(priority: .userInitiated) {
            let sig = Self.fileSignature(for: fileURL)
            guard sig != "missing",
                  let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else { return nil }
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            guard let cgThumb = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary) else {
                return nil
            }

            if let mutableData = CFDataCreateMutable(nil, 0),
               let dest = CGImageDestinationCreateWithData(mutableData, UTType.jpeg.identifier as CFString, 1, nil) {
                let destOpts: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.84]
                CGImageDestinationAddImage(dest, cgThumb, destOpts as CFDictionary)
                if CGImageDestinationFinalize(dest) {
                    let jpegData = mutableData as Data
                    let sigData = Data(sig.utf8)
                    self.diskQueue.async {
                        try? FileManager.default.createDirectory(at: diskURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try? jpegData.write(to: diskURL, options: .atomic)
                        try? sigData.write(to: sigURL, options: .atomic)
                    }
                }
            }
            return (cgThumb, sig)
        }.value

        if let result {
            let nsImage = NSImage(
                cgImage: result.cgImage,
                size: NSSize(width: result.cgImage.width, height: result.cgImage.height)
            )
            let memKey = "\(key)|\(result.sig)"
            memoryCache.setObject(nsImage, forKey: memKey as NSString)
            trackMemoryKey(memKey, forBaseKey: key)
            return nsImage
        }
        return nil
    }

    public func fullImage(fileURL: URL, maxPixelSize: CGFloat = 2200) async -> NSImage? {
        let cgImage: CGImage? = await Task.detached(priority: .userInitiated) {
            guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else {
                return nil
            }
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            if let cgImg = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary) {
                return cgImg
            }
            return CGImageSourceCreateImageAtIndex(source, 0, nil)
        }.value

        if let cgImage {
            return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        }
        return NSImage(contentsOf: fileURL)
    }

    public func invalidate(key: String) {
        lock.lock()
        let tracked = memoryKeysByBase.removeValue(forKey: key) ?? []
        lock.unlock()

        memoryCache.removeObject(forKey: key as NSString)
        for memKey in tracked {
            memoryCache.removeObject(forKey: memKey as NSString)
        }
        let diskURL = cacheFileURL(forKey: key)
        let sigURL = signatureFileURL(forKey: key)
        diskQueue.sync {
            try? FileManager.default.removeItem(at: diskURL)
            try? FileManager.default.removeItem(at: sigURL)
        }
    }

    public struct CacheStats: Equatable, Sendable {
        public let thumbnailCount: Int
        public let fileCount: Int
        public let totalBytes: Int64

        public init(thumbnailCount: Int, fileCount: Int, totalBytes: Int64) {
            self.thumbnailCount = thumbnailCount
            self.fileCount = fileCount
            self.totalBytes = totalBytes
        }
    }

    public var cacheDirectoryURL: URL {
        cacheDirectory
    }

    public func computeDiskStats() -> CacheStats {
        diskQueue.sync {
            Self.scanDiskStats(in: cacheDirectory)
        }
    }

    @discardableResult
    public func clearAll() -> CacheStats {
        let clearedStats = diskQueue.sync { () -> CacheStats in
            let stats = Self.scanDiskStats(in: cacheDirectory)
            let fm = FileManager.default
            if let items = try? fm.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) {
                for url in items {
                    try? fm.removeItem(at: url)
                }
            }
            try? fm.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
            return stats
        }

        lock.lock()
        memoryKeysByBase.removeAll()
        lock.unlock()
        memoryCache.removeAllObjects()
        Self.postChangeNotification()
        return clearedStats
    }

    private static func scanDiskStats(in directory: URL) -> CacheStats {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]
        ) else {
            return CacheStats(thumbnailCount: 0, fileCount: 0, totalBytes: 0)
        }

        var thumbCount = 0
        var totalFiles = 0
        var bytes: Int64 = 0
        for url in urls {
            guard let vals = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  vals.isRegularFile == true else { continue }
            totalFiles += 1
            if url.pathExtension.lowercased() == "jpg" {
                thumbCount += 1
            }
            if let sz = vals.fileSize {
                bytes += Int64(sz)
            }
        }
        return CacheStats(thumbnailCount: thumbCount, fileCount: totalFiles, totalBytes: bytes)
    }
}
