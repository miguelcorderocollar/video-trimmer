//
//  SettingsStore.swift
//  video-trimmer
//

import Foundation

final class SettingsStore {
    private enum Keys {
        static let defaultFolderBookmark = "defaultFolderBookmark"
        static let defaultFolderPath = "defaultFolderPath"
        static let overrideOriginal = "overrideOriginal"
        static let outputFormat = "outputFormat"
        static let outputQuality = "outputQuality"
    }

    private let defaults: UserDefaults
    private let fileManager: FileManager

    init(defaults: UserDefaults = .standard, fileManager: FileManager = .default) {
        self.defaults = defaults
        self.fileManager = fileManager
    }

    func loadSettings() -> AppSettings {
        let overrideOriginal = defaults.bool(forKey: Keys.overrideOriginal)

        let outputFormat: OutputFormat
        if let formatRaw = defaults.string(forKey: Keys.outputFormat),
           let format = OutputFormat(rawValue: formatRaw) {
            outputFormat = format
        } else {
            outputFormat = .same
        }

        let outputQuality: OutputQuality
        if let qualityRaw = defaults.string(forKey: Keys.outputQuality),
           let quality = OutputQuality(rawValue: qualityRaw) {
            outputQuality = quality
        } else {
            outputQuality = .original
        }

        let defaultFolderURL = loadDefaultFolderURL() ?? defaultMoviesFolderURL()
        defaults.set(defaultFolderURL.path, forKey: Keys.defaultFolderPath)

        return AppSettings(
            defaultFolderURL: defaultFolderURL,
            overrideOriginal: overrideOriginal,
            outputFormat: outputFormat,
            outputQuality: outputQuality
        )
    }

    func saveOverrideOriginal(_ overrideOriginal: Bool) {
        defaults.set(overrideOriginal, forKey: Keys.overrideOriginal)
    }

    func saveOutputFormat(_ format: OutputFormat) {
        defaults.set(format.rawValue, forKey: Keys.outputFormat)
    }

    func saveOutputQuality(_ quality: OutputQuality) {
        defaults.set(quality.rawValue, forKey: Keys.outputQuality)
    }

    func saveDefaultFolder(_ url: URL) {
        if let bookmark = makeBookmarkData(for: url) {
            defaults.set(bookmark, forKey: Keys.defaultFolderBookmark)
        } else {
            defaults.removeObject(forKey: Keys.defaultFolderBookmark)
        }
        defaults.set(url.path, forKey: Keys.defaultFolderPath)
    }

    private func loadDefaultFolderURL() -> URL? {
        if let bookmarkData = defaults.data(forKey: Keys.defaultFolderBookmark) {
            if let resolvedURL = resolveBookmarkData(bookmarkData) {
                return resolvedURL
            }
        }

        if let path = defaults.string(forKey: Keys.defaultFolderPath), !path.isEmpty {
            return URL(fileURLWithPath: path, isDirectory: true)
        }

        return nil
    }

    private func defaultMoviesFolderURL() -> URL {
        fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Movies", isDirectory: true)
    }

    private func makeBookmarkData(for url: URL) -> Data? {
        let didStartAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        if let secureBookmark = try? url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            return secureBookmark
        }

        return try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    private func resolveBookmarkData(_ bookmarkData: Data) -> URL? {
        var isStale = false
        if let scopedURL = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) {
            if isStale {
                saveDefaultFolder(scopedURL)
            }
            return scopedURL
        }

        isStale = false
        if let plainURL = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) {
            if isStale {
                saveDefaultFolder(plainURL)
            }
            return plainURL
        }

        return nil
    }
}
