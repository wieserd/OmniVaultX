import SwiftUI
import AppKit

public struct AsyncThumbnailView: View {
    let cacheKey: String
    let fileURL: URL
    var maxPixelSize: CGFloat = 420
    var contentMode: ContentMode = .fill

    @State private var image: NSImage? = nil
    @State private var reloadToken: Int = 0
    @State private var loadedKey: String = ""

    public init(cacheKey: String, fileURL: URL, maxPixelSize: CGFloat = 420, contentMode: ContentMode = .fill) {
        self.cacheKey = cacheKey
        self.fileURL = fileURL
        self.maxPixelSize = maxPixelSize
        self.contentMode = contentMode
    }

    public var body: some View {
        Group {
            if let img = image {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ZStack {
                    OmniTheme.bgDeep.opacity(0.65)
                    Image(systemName: "photo")
                        .font(.system(size: 18, weight: .light))
                        .foregroundColor(OmniTheme.textMuted.opacity(0.5))
                }
            }
        }
        .task(id: "\(cacheKey)-\(fileURL.path)-\(reloadToken)") {
            let targetKey = "\(cacheKey)-\(fileURL.path)"
            if loadedKey != targetKey {
                self.image = nil
                loadedKey = targetKey
            }
            if let cached = ThumbnailCache.shared.cachedImage(forKey: cacheKey, fileURL: fileURL) {
                self.image = cached
                return
            }
            let loaded = await ThumbnailCache.shared.thumbnail(
                forKey: cacheKey,
                fileURL: fileURL,
                maxPixelSize: maxPixelSize
            )
            if !Task.isCancelled {
                self.image = loaded
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .omniVaultXThumbnailsDidChange)) { notification in
            let assetIds = notification.userInfo?["assetIds"] as? Set<String>
            let filePaths = notification.userInfo?["filePaths"] as? Set<String>
            if assetIds == nil && filePaths == nil {
                reloadToken &+= 1
            } else if (assetIds?.contains(cacheKey) == true) || (filePaths?.contains(fileURL.path) == true) {
                reloadToken &+= 1
            }
        }
    }
}

public struct AsyncFullImageView: View {
    let fileURL: URL
    var maxPixelSize: CGFloat = 2000

    @State private var image: NSImage? = nil
    @State private var reloadToken: Int = 0
    @State private var loadedPath: String = ""

    public init(fileURL: URL, maxPixelSize: CGFloat = 2000) {
        self.fileURL = fileURL
        self.maxPixelSize = maxPixelSize
    }

    public var body: some View {
        Group {
            if let img = image {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
            } else {
                ProgressView()
                    .controlSize(.regular)
                    .tint(OmniTheme.highlight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: "\(fileURL.path)-\(reloadToken)") {
            if loadedPath != fileURL.path {
                self.image = nil
                loadedPath = fileURL.path
            }
            let loaded = await ThumbnailCache.shared.fullImage(fileURL: fileURL, maxPixelSize: maxPixelSize)
            if !Task.isCancelled {
                self.image = loaded
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .omniVaultXThumbnailsDidChange)) { notification in
            let assetIds = notification.userInfo?["assetIds"] as? Set<String>
            let filePaths = notification.userInfo?["filePaths"] as? Set<String>
            if (assetIds == nil && filePaths == nil) || (filePaths?.contains(fileURL.path) == true) {
                reloadToken &+= 1
            }
        }
    }
}

public struct ComicPageThumbnailView: View {
    let cacheKey: String
    let fileURL: URL
    var maxPixelSize: CGFloat = 600
    var cornerRadius: CGFloat = 10
    var aspectRatio: CGFloat = 2.0 / 3.0

    public init(
        cacheKey: String,
        fileURL: URL,
        maxPixelSize: CGFloat = 600,
        cornerRadius: CGFloat = 10,
        aspectRatio: CGFloat = 2.0 / 3.0
    ) {
        self.cacheKey = cacheKey
        self.fileURL = fileURL
        self.maxPixelSize = maxPixelSize
        self.cornerRadius = cornerRadius
        self.aspectRatio = aspectRatio
    }

    public var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay {
                ZStack {
                    OmniTheme.bgDeep.opacity(0.9)
                    AsyncThumbnailView(
                        cacheKey: cacheKey,
                        fileURL: fileURL,
                        maxPixelSize: maxPixelSize,
                        contentMode: .fit
                    )
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
