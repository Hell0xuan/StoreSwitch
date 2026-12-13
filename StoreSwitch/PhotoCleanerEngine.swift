import Foundation
import SwiftUI
import Photos
import UIKit
import Vision

struct LargeVideoItem: Identifiable {
    var id: String { asset.localIdentifier }
    let asset: PHAsset
    let fileSizeBytes: Int64
    let duration: TimeInterval
    let resolutionText: String
    let thumbnail: UIImage?

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }

    var formattedDuration: String {
        let total = Int(duration.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct SimilarPhotoGroup: Identifiable {
    let id = UUID()
    let assets: [PHAsset]
    let thumbnails: [String: UIImage]
}

/// 相似照片 & 大视频清理引擎（本地 Vision 特征指纹对比 + 系统安全删除确认）。
@MainActor
final class PhotoCleanerEngine: ObservableObject {
    @Published private(set) var authorizationStatus: PHAuthorizationStatus = .notDetermined
    @Published private(set) var largeVideos: [LargeVideoItem] = []
    @Published private(set) var similarGroups: [SimilarPhotoGroup] = []
    @Published private(set) var isScanningVideos = false
    @Published private(set) var isScanningPhotos = false
    @Published private(set) var photoScanProgress: Double = 0
    @Published var statusNotice: String?
    @Published var errorMessage: String?

    var hasPhotoPermission: Bool {
        authorizationStatus == .authorized || authorizationStatus == .limited
    }

    func requestPermissionAndScanVideos() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        authorizationStatus = status
        guard hasPhotoPermission else { return }
        if largeVideos.isEmpty {
            await scanLargeVideos()
        }
    }

    func scanLargeVideos() async {
        guard hasPhotoPermission, !isScanningVideos else { return }
        isScanningVideos = true
        errorMessage = nil
        defer { isScanningVideos = false }

        let items: [LargeVideoItem] = await Task.detached(priority: .userInitiated) {
            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            let fetched = PHAsset.fetchAssets(with: .video, options: options)

            var candidates: [(asset: PHAsset, size: Int64)] = []
            fetched.enumerateObjects { asset, _, _ in
                let resources = PHAssetResource.assetResources(for: asset)
                let size = resources.first.flatMap { $0.value(forKey: "fileSize") as? Int64 } ?? 0
                if size > 0 {
                    candidates.append((asset, size))
                }
            }
            candidates.sort { $0.size > $1.size }
            let top = Array(candidates.prefix(50))

            return top.map { entry in
                let thumb = Self.loadThumbnail(for: entry.asset, size: CGSize(width: 240, height: 240))
                let res = "\(entry.asset.pixelWidth)×\(entry.asset.pixelHeight)"
                return LargeVideoItem(
                    asset: entry.asset,
                    fileSizeBytes: entry.size,
                    duration: entry.asset.duration,
                    resolutionText: res,
                    thumbnail: thumb
                )
            }
        }.value

        largeVideos = items
    }

    func scanSimilarPhotos(limit: Int = 180) async {
        guard hasPhotoPermission, !isScanningPhotos else { return }
        isScanningPhotos = true
        photoScanProgress = 0
        errorMessage = nil
        defer { isScanningPhotos = false }

        let groups: [SimilarPhotoGroup] = await Task.detached(priority: .userInitiated) {
            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            options.fetchLimit = limit
            let fetched = PHAsset.fetchAssets(with: .image, options: options)

            var assets: [PHAsset] = []
            fetched.enumerateObjects { asset, _, _ in
                assets.append(asset)
            }
            guard assets.count >= 2 else { return [] }

            var fingerprints: [(asset: PHAsset, thumb: UIImage, feature: VNFeaturePrintObservation)] = []
            for (idx, asset) in assets.enumerated() {
                if let thumb = Self.loadThumbnail(for: asset, size: CGSize(width: 256, height: 256)),
                   let cgImage = thumb.cgImage {
                    let req = VNGenerateImageFeaturePrintRequest()
                    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                    try? handler.perform([req])
                    if let obs = req.results?.first as? VNFeaturePrintObservation {
                        fingerprints.append((asset, thumb, obs))
                    }
                }
                if idx % 8 == 0 || idx == assets.count - 1 {
                    let progress = Double(idx + 1) / Double(assets.count)
                    await MainActor.run {
                        self.photoScanProgress = progress
                    }
                }
            }

            // 相邻滑窗比对（连拍/多拍相似照片通常在时间上相邻）
            var used = Set<String>()
            var result: [SimilarPhotoGroup] = []
            let count = fingerprints.count

            for i in 0..<count {
                let anchor = fingerprints[i]
                if used.contains(anchor.asset.localIdentifier) { continue }

                var groupAssets: [PHAsset] = [anchor.asset]
                var thumbs: [String: UIImage] = [anchor.asset.localIdentifier: anchor.thumb]

                let upper = min(count, i + 10)
                for j in (i + 1)..<upper {
                    let candidate = fingerprints[j]
                    if used.contains(candidate.asset.localIdentifier) { continue }
                    var distance: Float = 999
                    try? anchor.feature.computeDistance(&distance, to: candidate.feature)
                    if distance < 0.48 {
                        groupAssets.append(candidate.asset)
                        thumbs[candidate.asset.localIdentifier] = candidate.thumb
                    }
                }

                if groupAssets.count >= 2 {
                    for a in groupAssets { used.insert(a.localIdentifier) }
                    result.append(SimilarPhotoGroup(assets: groupAssets, thumbnails: thumbs))
                }
            }
            return result
        }.value

        similarGroups = groups
    }

    func deleteAssets(_ assets: [PHAsset]) async -> Bool {
        guard !assets.isEmpty else { return false }
        errorMessage = nil
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }
            let deletedIDs = Set(assets.map(\.localIdentifier))
            largeVideos.removeAll { deletedIDs.contains($0.id) }
            similarGroups = similarGroups.compactMap { group in
                let remaining = group.assets.filter { !deletedIDs.contains($0.localIdentifier) }
                guard remaining.count >= 2 else { return nil }
                return SimilarPhotoGroup(assets: remaining, thumbnails: group.thumbnails)
            }
            withAnimation(OrbitMotion.morph) {
                statusNotice = "已将 \(assets.count) 项移至系统「最近删除」"
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
                withAnimation(OrbitMotion.exit) {
                    self?.statusNotice = nil
                }
            }
            return true
        } catch {
            errorMessage = "未完成删除：\(error.localizedDescription)"
            return false
        }
    }

    private nonisolated static func loadThumbnail(for asset: PHAsset, size: CGSize) -> UIImage? {
        let opts = PHImageRequestOptions()
        opts.isSynchronous = true
        opts.deliveryMode = .highQualityFormat
        opts.resizeMode = .fast
        opts.isNetworkAccessAllowed = false

        var result: UIImage?
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: size,
            contentMode: .aspectFill,
            options: opts
        ) { image, _ in
            result = image
        }
        return result
    }
}
