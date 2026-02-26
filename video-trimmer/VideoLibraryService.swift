//
//  VideoLibraryService.swift
//  video-trimmer
//

import AVFoundation
import Foundation

final class VideoLibraryService {
    private let fileManager: FileManager
    private let thumbnailService: ThumbnailService
    private let supportedExtensions: Set<String> = [
        "mp4", "mov", "m4v", "mkv", "avi", "webm"
    ]

    init(fileManager: FileManager = .default, thumbnailService: ThumbnailService = ThumbnailService()) {
        self.fileManager = fileManager
        self.thumbnailService = thumbnailService
    }

    func scanFolder(_ folderURL: URL) async throws -> [VideoItem] {
        let resourceKeys: Set<URLResourceKey> = [.isRegularFileKey, .creationDateKey]
        let directoryContents = try fileManager.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsHiddenFiles]
        )

        var items: [VideoItem] = []
        for url in directoryContents {
            if let item = await makeVideoItemIfSupported(url: url) {
                items.append(item)
            }
        }
        return sortItems(items)
    }

    func loadItems(from urls: [URL]) async -> [VideoItem] {
        var items: [VideoItem] = []
        for url in urls {
            if let item = await makeVideoItemIfSupported(url: url) {
                items.append(item)
            }
        }
        return sortItems(items)
    }

    func isSupportedVideo(url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    private func makeVideoItemIfSupported(url: URL) async -> VideoItem? {
        guard isSupportedVideo(url: url) else {
            return nil
        }

        if let isRegularFile = try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile,
           isRegularFile == false {
            return nil
        }

        let creationDate = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate
        let duration = await durationInSeconds(for: url)
        let thumbnail = await thumbnailService.makeThumbnail(for: url)

        return VideoItem(
            url: url,
            title: url.deletingPathExtension().lastPathComponent,
            fileExtension: url.pathExtension.uppercased(),
            createdDate: creationDate ?? nil,
            duration: duration,
            thumbnail: thumbnail
        )
    }

    private func durationInSeconds(for url: URL) async -> Double {
        let asset = AVURLAsset(url: url)
        guard let duration = try? await asset.load(.duration) else {
            return 0
        }
        let seconds = CMTimeGetSeconds(duration)
        guard seconds.isFinite, seconds > 0 else {
            return 0
        }
        return seconds
    }

    private func sortItems(_ items: [VideoItem]) -> [VideoItem] {
        items.sorted { lhs, rhs in
            switch (lhs.createdDate, rhs.createdDate) {
            case let (.some(leftDate), .some(rightDate)):
                if leftDate != rightDate {
                    return leftDate > rightDate
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            case (.none, .none):
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        }
    }
}
