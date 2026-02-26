//
//  SettingsStore.swift
//  video-trimmer
//

import Foundation

final class SettingsStore {
    private enum Keys {
        static let defaultFolderBookmark = "defaultFolderBookmark"
        static let defaultFolderPath = "defaultFolderPath"
        static let outputSuffix = "outputSuffix"
        static let overrideOriginal = "overrideOriginal"
    }

    private let defaults: UserDefaults
    private let fileManager: FileManager

    init(defaults: UserDefaults = .standard, fileManager: FileManager = .default) {
        self.defaults = defaults
        self.fileManager = fileManager
    }

    func loadSettings() -> AppSettings {
        let storedSuffix = defaults.string(forKey: Keys.outputSuffix)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let outputSuffix = (storedSuffix?.isEmpty == false) ? storedSuffix! : AppSettings.defaultSuffix
        let overrideOriginal = defaults.bool(forKey: Keys.overrideOriginal)

        let defaultFolderURL = loadDefaultFolderURL() ?? defaultMoviesFolderURL()
        defaults.set(defaultFolderURL.path, forKey: Keys.defaultFolderPath)

        return AppSettings(
            defaultFolderURL: defaultFolderURL,
            outputSuffix: outputSuffix,
            overrideOriginal: overrideOriginal
        )
    }

    func saveOutputSuffix(_ suffix: String) {
        let sanitized = suffix.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(sanitized.isEmpty ? AppSettings.defaultSuffix : sanitized, forKey: Keys.outputSuffix)
    }

    func saveOverrideOriginal(_ overrideOriginal: Bool) {
        defaults.set(overrideOriginal, forKey: Keys.overrideOriginal)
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
