import Foundation
@preconcurrency import Photos
import StillroomCore

struct Album: Identifiable, Hashable {
    let id: String
    let title: String
}

enum PhotosError: LocalizedError {
    case permission, albumMissing, unavailable
    var errorDescription: String? {
        switch self {
        case .permission: "Photo access is unavailable. Allow Stillroom in System Settings → Privacy & Security → Photos, then reconnect."
        case .albumMissing: "The selected album is no longer available. Choose an approved album again."
        case .unavailable: "The photo could not be loaded. Download its original in Photos, or enable iCloud downloads in Connections."
        }
    }
}

@MainActor enum PhotosService {
    static func connect() async throws -> [Album] {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard status == .authorized || status == .limited else { throw PhotosError.permission }
        let result = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
        var albums: [Album] = []
        result.enumerateObjects { collection, _, _ in
            albums.append(Album(id: collection.localIdentifier, title: collection.localizedTitle ?? "Untitled album"))
        }
        return albums.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }
    static func assets(albumID: String) throws -> [PHAsset] {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else { throw PhotosError.permission }
        guard !albumID.isEmpty,
              let album = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [albumID], options: nil).firstObject else { throw PhotosError.albumMissing }
        let options = PHFetchOptions()
        options.includeHiddenAssets = false
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let result = PHAsset.fetchAssets(in: album, options: options)
        var assets: [PHAsset] = []
        result.enumerateObjects { asset, _, _ in assets.append(asset) }
        return assets
    }
    static func item(_ asset: PHAsset, index: Int) -> MediaItem {
        let revision = "\(asset.modificationDate?.timeIntervalSince1970 ?? 0)|\(asset.pixelWidth)|\(asset.pixelHeight)"
        return MediaItem(id: asset.localIdentifier, revision: revision, title: "Moment \(index + 1)")
    }
    static func snapshot(albumID: String) throws -> [MediaItem] {
        try assets(albumID: albumID).filter { $0.mediaType == .image }.enumerated().map { item($0.element, index: $0.offset) }
    }
    static func imageData(item: MediaItem, albumID: String, allowNetwork: Bool, maximumDimension: Int = 4096) async throws -> Data {
        guard let asset = try assets(albumID: albumID).first(where: { $0.localIdentifier == item.id }),
              self.item(asset, index: 0).revision == item.revision else { throw WorkflowError.mediaChanged }
        let options = PHImageRequestOptions()
        options.version = .current
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = allowNetwork
        let raw: Data = try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, info in
                if let data { continuation.resume(returning: data) }
                else if let error = info?[PHImageErrorKey] as? Error { continuation.resume(throwing: error) }
                else { continuation.resume(throwing: PhotosError.unavailable) }
            }
        }
        try Task.checkCancellation()
        guard try snapshot(albumID: albumID).contains(where: { $0.id == item.id && $0.revision == item.revision }) else { throw WorkflowError.mediaChanged }
        return try await Task.detached(priority: .userInitiated) { try PrivateJPEG.make(from: raw, maximumDimension: maximumDimension) }.value
    }
}
