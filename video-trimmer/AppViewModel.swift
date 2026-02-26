//
//  AppViewModel.swift
//  video-trimmer
//

import AppKit
import Foundation
import Combine
import SwiftUI

struct ExportConflict: Identifiable {
    let id = UUID()
    let inputURL: URL
    let proposedOutputURL: URL
    let start: Double
    let end: Double
}

@MainActor
final class AppViewModel: ObservableObject {
    @Published var settings: AppSettings
    @Published private(set) var videoItems: [VideoItem] = []
    @Published var selectedVideoID: URL? {
        didSet {
            guard selectedVideoID != oldValue else { return }
            Task { @MainActor [weak self] in
                self?.resetTrimRangeForCurrentSelection()
                self?.resetOutputFileName()
            }
        }
    }

    @Published var trimStart: Double = 0
    @Published var trimEnd: Double = 0

    @Published var outputFileName: String = ""
    private var outputFileNameIsCustom = false

    @Published private(set) var ffmpegAvailable = false
    @Published private(set) var isLoadingLibrary = false
    @Published private(set) var isExporting = false

    @Published var infoMessage: String?
    @Published var errorMessage: String?
    @Published var exportConflict: ExportConflict?
    @Published var lastExportedURL: URL?

    private var defaultFolderItems: [VideoItem] = []
    private var importedItems: [VideoItem] = []

    private let settingsStore: SettingsStore
    private let libraryService: VideoLibraryService
    private let ffmpegService: FFmpegService
    private let fileManager: FileManager

    init() {
        self.settingsStore = SettingsStore()
        self.libraryService = VideoLibraryService()
        self.ffmpegService = FFmpegService()
        self.fileManager = .default
        self.settings = self.settingsStore.loadSettings()

        Task {
            await refreshFFmpegAvailability()
            await refreshDefaultFolderVideos()
        }
    }

    var selectedVideo: VideoItem? {
        guard let selectedVideoID else { return nil }
        return videoItems.first(where: { $0.id == selectedVideoID })
    }

    var selectedDuration: Double {
        selectedVideo?.duration ?? 0
    }

    var canExport: Bool {
        selectedVideo != nil && isTrimRangeValid && ffmpegAvailable && !isExporting
    }

    var trimValidationMessage: String? {
        guard let selectedVideo else {
            return "Select a video to trim."
        }
        if trimStart < 0 {
            return "Start must be greater than or equal to 0."
        }
        if trimEnd > selectedVideo.duration {
            return "End must be less than or equal to the video duration."
        }
        if trimStart >= trimEnd {
            return "Start must be earlier than end."
        }
        return nil
    }

    var isTrimRangeValid: Bool {
        trimValidationMessage == nil
    }

    var hasVideos: Bool {
        !videoItems.isEmpty
    }

    var defaultFolderPathText: String {
        settings.defaultFolderURL?.path ?? "Not set"
    }

    var ffmpegMissingMessage: String {
        "FFmpeg is not installed. Install FFmpeg to export trimmed videos."
    }

    var resolvedOutputExtension: String {
        if let ext = settings.outputFormat.fileExtension {
            return ext
        }
        return selectedVideo?.fileExtension.lowercased() ?? "mp4"
    }

    func updateTrimStart(_ value: Double) {
        let duration = selectedDuration
        guard duration > 0 else {
            trimStart = 0
            trimEnd = 0
            return
        }

        let clamped = max(0, min(value, duration))
        trimStart = min(clamped, max(0, trimEnd - 0.01))
    }

    func updateTrimEnd(_ value: Double) {
        let duration = selectedDuration
        guard duration > 0 else {
            trimStart = 0
            trimEnd = 0
            return
        }

        let clamped = max(0, min(value, duration))
        trimEnd = max(clamped, min(duration, trimStart + 0.01))
    }

    func updateOutputFileName(_ name: String) {
        outputFileName = name
        outputFileNameIsCustom = true
    }

    func updateOutputFormat(_ format: OutputFormat) {
        settings.outputFormat = format
        settingsStore.saveOutputFormat(format)
    }

    func updateOutputQuality(_ quality: OutputQuality) {
        settings.outputQuality = quality
        settingsStore.saveOutputQuality(quality)
    }

    func updateOverrideOriginal(_ newValue: Bool) {
        settings.overrideOriginal = newValue
        settingsStore.saveOverrideOriginal(newValue)
    }

    func handleDefaultFolderSelection(result: Result<URL, Error>) {
        switch result {
        case let .success(url):
            setDefaultFolder(url)
        case let .failure(error):
            errorMessage = "Unable to set default folder: \(error.localizedDescription)"
        }
    }

    func handleVideoFileSelection(result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            Task {
                await importVideos(urls)
            }
        case let .failure(error):
            errorMessage = "Unable to import selected files: \(error.localizedDescription)"
        }
    }

    func importVideos(_ urls: [URL]) async {
        let supported = urls.filter { libraryService.isSupportedVideo(url: $0) }
        guard !supported.isEmpty else {
            return
        }

        let newItems = await withScopedAccess(urls: supported) {
            await libraryService.loadItems(from: supported)
        }
        importedItems = mergeVideoItems(lhs: importedItems, rhs: newItems)
        rebuildVisibleItems()

        if selectedVideoID == nil {
            selectedVideoID = videoItems.first?.id
        }
    }

    func refreshDefaultFolderVideos() async {
        guard let defaultFolderURL = settings.defaultFolderURL else {
            defaultFolderItems = []
            rebuildVisibleItems()
            return
        }

        isLoadingLibrary = true
        defer { isLoadingLibrary = false }

        do {
            let loadedItems = try await withScopedAccess(url: defaultFolderURL) {
                try await libraryService.scanFolder(defaultFolderURL)
            }
            defaultFolderItems = loadedItems
            errorMessage = nil
        } catch {
            defaultFolderItems = []
            errorMessage = "Unable to read default folder. Use Set Default Folder to re-authorize access."
        }

        rebuildVisibleItems()
        if selectedVideoID == nil {
            selectedVideoID = videoItems.first?.id
        }
    }

    func refreshFFmpegAvailability() async {
        ffmpegAvailable = await ffmpegService.checkAvailability()
    }

    func exportSelectedVideo() async {
        errorMessage = nil
        infoMessage = nil
        lastExportedURL = nil

        guard let selectedVideo else {
            errorMessage = "Select a video first."
            return
        }

        await refreshFFmpegAvailability()
        guard ffmpegAvailable else {
            errorMessage = ffmpegMissingMessage
            return
        }

        guard isTrimRangeValid else {
            errorMessage = trimValidationMessage
            return
        }

        if settings.overrideOriginal {
            await exportReplacingOriginal(video: selectedVideo)
            return
        }

        let outputURL = buildOutputURL(for: selectedVideo.url)
        if fileManager.fileExists(atPath: outputURL.path) {
            exportConflict = ExportConflict(
                inputURL: selectedVideo.url,
                proposedOutputURL: outputURL,
                start: trimStart,
                end: trimEnd
            )
            return
        }

        await runExport(inputURL: selectedVideo.url, start: trimStart, end: trimEnd, outputURL: outputURL)
    }

    func resolveConflictWithReplace() async {
        guard let conflict = exportConflict else { return }
        exportConflict = nil
        await runExport(
            inputURL: conflict.inputURL,
            start: conflict.start,
            end: conflict.end,
            outputURL: conflict.proposedOutputURL
        )
    }

    func resolveConflictKeepBoth() async {
        guard let conflict = exportConflict else { return }
        exportConflict = nil
        let incrementedURL = nextAvailableURL(from: conflict.proposedOutputURL)
        await runExport(
            inputURL: conflict.inputURL,
            start: conflict.start,
            end: conflict.end,
            outputURL: incrementedURL
        )
    }

    func cancelConflictResolution() {
        exportConflict = nil
    }

    func deleteVideo(_ video: VideoItem) {
        do {
            try fileManager.trashItem(at: video.url, resultingItemURL: nil)
            defaultFolderItems.removeAll { $0.url == video.url }
            importedItems.removeAll { $0.url == video.url }
            rebuildVisibleItems()
        } catch {
            errorMessage = "Unable to delete: \(error.localizedDescription)"
        }
    }

    func revealVideoInFinder(_ video: VideoItem) {
        NSWorkspace.shared.activateFileViewerSelecting([video.url])
    }

    func revealExportInFinder() {
        guard let url = lastExportedURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func openExportedFile() {
        guard let url = lastExportedURL else { return }
        NSWorkspace.shared.open(url)
    }

    private func setDefaultFolder(_ url: URL) {
        settingsStore.saveDefaultFolder(url)
        settings.defaultFolderURL = url
        errorMessage = nil
        Task {
            await refreshDefaultFolderVideos()
        }
    }

    private func exportReplacingOriginal(video: VideoItem) async {
        let tempOutputURL = temporaryExportURL(forOriginal: video.url)

        isExporting = true
        infoMessage = "Exporting..."
        defer { isExporting = false }

        do {
            try await ffmpegService.trim(
                inputURL: video.url,
                start: trimStart,
                end: trimEnd,
                outputURL: tempOutputURL,
                quality: settings.outputQuality
            )
            try replaceOriginalFile(originalURL: video.url, temporaryURL: tempOutputURL)
            lastExportedURL = video.url
            infoMessage = "Export complete. Original file replaced."
            await refreshDefaultFolderVideos()
        } catch {
            try? fileManager.removeItem(at: tempOutputURL)
            errorMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    private func runExport(inputURL: URL, start: Double, end: Double, outputURL: URL) async {
        isExporting = true
        infoMessage = "Exporting..."
        defer { isExporting = false }

        do {
            try await ffmpegService.trim(
                inputURL: inputURL,
                start: start,
                end: end,
                outputURL: outputURL,
                quality: settings.outputQuality
            )
            lastExportedURL = outputURL
            infoMessage = "Export complete: \(outputURL.lastPathComponent)"
            await refreshDefaultFolderVideos()
        } catch {
            errorMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    private func replaceOriginalFile(originalURL: URL, temporaryURL: URL) throws {
        do {
            _ = try fileManager.replaceItemAt(originalURL, withItemAt: temporaryURL)
        } catch {
            if fileManager.fileExists(atPath: originalURL.path) {
                try fileManager.removeItem(at: originalURL)
            }
            try fileManager.moveItem(at: temporaryURL, to: originalURL)
        }
    }

    private func buildOutputURL(for inputURL: URL) -> URL {
        let name = outputFileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseName = name.isEmpty ? defaultOutputBaseName(for: inputURL) : name
        let ext = resolvedOutputExtension
        let outputFileName = "\(baseName).\(ext)"
        return inputURL.deletingLastPathComponent().appendingPathComponent(outputFileName)
    }

    private func defaultOutputBaseName(for inputURL: URL) -> String {
        let videoBaseName = inputURL.deletingPathExtension().lastPathComponent
        return "\(videoBaseName)\(AppSettings.defaultOutputNameSuffix)"
    }

    private func resetOutputFileName() {
        outputFileNameIsCustom = false
        if let video = selectedVideo {
            outputFileName = defaultOutputBaseName(for: video.url)
        } else {
            outputFileName = ""
        }
    }

    private func temporaryExportURL(forOriginal originalURL: URL) -> URL {
        let baseName = originalURL.deletingPathExtension().lastPathComponent
        let fileExtension = originalURL.pathExtension
        let temporaryName = ".\(baseName)-trim-\(UUID().uuidString)"
        if fileExtension.isEmpty {
            return originalURL.deletingLastPathComponent().appendingPathComponent(temporaryName)
        }
        return originalURL.deletingLastPathComponent().appendingPathComponent("\(temporaryName).\(fileExtension)")
    }

    private func nextAvailableURL(from existingURL: URL) -> URL {
        let directoryURL = existingURL.deletingLastPathComponent()
        let fileExtension = existingURL.pathExtension
        let baseName = existingURL.deletingPathExtension().lastPathComponent

        for index in 2...10_000 {
            let candidateBase = "\(baseName)_\(index)"
            let candidateName = fileExtension.isEmpty ? candidateBase : "\(candidateBase).\(fileExtension)"
            let candidateURL = directoryURL.appendingPathComponent(candidateName)
            if !fileManager.fileExists(atPath: candidateURL.path) {
                return candidateURL
            }
        }

        let fallbackName: String
        if fileExtension.isEmpty {
            fallbackName = "\(baseName)_\(UUID().uuidString)"
        } else {
            fallbackName = "\(baseName)_\(UUID().uuidString).\(fileExtension)"
        }
        return directoryURL.appendingPathComponent(fallbackName)
    }

    private func resetTrimRangeForCurrentSelection() {
        guard let selectedVideo else {
            trimStart = 0
            trimEnd = 0
            return
        }

        trimStart = 0
        trimEnd = max(0, selectedVideo.duration)
    }

    private func rebuildVisibleItems() {
        let merged = mergeVideoItems(lhs: defaultFolderItems, rhs: importedItems)
        videoItems = merged

        if let selectedVideoID, !videoItems.contains(where: { $0.id == selectedVideoID }) {
            self.selectedVideoID = videoItems.first?.id
        }
    }

    private func mergeVideoItems(lhs: [VideoItem], rhs: [VideoItem]) -> [VideoItem] {
        var map: [URL: VideoItem] = [:]

        for item in lhs + rhs {
            map[item.url] = item
        }

        return map.values.sorted { left, right in
            switch (left.createdDate, right.createdDate) {
            case let (.some(leftDate), .some(rightDate)):
                if leftDate != rightDate {
                    return leftDate > rightDate
                }
                return left.title.localizedCaseInsensitiveCompare(right.title) == .orderedAscending
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            case (.none, .none):
                return left.title.localizedCaseInsensitiveCompare(right.title) == .orderedAscending
            }
        }
    }

    private func withScopedAccess<T>(url: URL, perform: () async throws -> T) async rethrows -> T {
        let didStartAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try await perform()
    }

    private func withScopedAccess<T>(urls: [URL], perform: () async -> T) async -> T {
        let accessStates = urls.map { ($0, $0.startAccessingSecurityScopedResource()) }
        defer {
            for (url, didStartAccess) in accessStates where didStartAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return await perform()
    }
}
