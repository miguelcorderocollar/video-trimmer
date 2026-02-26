//
//  ContentView.swift
//  video-trimmer
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

private struct FocusSearchAction: FocusedValueKey {
    typealias Value = () -> Void
}

private struct ImportVideosAction: FocusedValueKey {
    typealias Value = () -> Void
}

private struct SetDefaultFolderAction: FocusedValueKey {
    typealias Value = () -> Void
}

private struct ReloadLibraryAction: FocusedValueKey {
    typealias Value = () -> Void
}

private struct ExportAction: FocusedValueKey {
    typealias Value = () -> Void
}

extension FocusedValues {
    var focusSearch: (() -> Void)? {
        get { self[FocusSearchAction.self] }
        set { self[FocusSearchAction.self] = newValue }
    }

    var importVideos: (() -> Void)? {
        get { self[ImportVideosAction.self] }
        set { self[ImportVideosAction.self] = newValue }
    }

    var setDefaultFolder: (() -> Void)? {
        get { self[SetDefaultFolderAction.self] }
        set { self[SetDefaultFolderAction.self] = newValue }
    }

    var reloadLibrary: (() -> Void)? {
        get { self[ReloadLibraryAction.self] }
        set { self[ReloadLibraryAction.self] = newValue }
    }

    var exportTrim: (() -> Void)? {
        get { self[ExportAction.self] }
        set { self[ExportAction.self] = newValue }
    }
}

struct ContentView: View {
    @StateObject private var viewModel = AppViewModel()
    @State private var isShowingFolderImporter = false
    @State private var isDropTargeted = false
    @State private var searchFocusTrigger = UUID()

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 16) {
                outputSettingsSection
                Divider()
                LibraryListView(
                    items: viewModel.videoItems,
                    selection: $viewModel.selectedVideoID,
                    defaultFolderPath: viewModel.defaultFolderPathText,
                    isLoading: viewModel.isLoadingLibrary,
                    searchFocusTrigger: searchFocusTrigger,
                    onSetDefaultFolder: { isShowingFolderImporter = true },
                    onSearchVideoWithFinder: openVideoPicker,
                    onReloadDefaultFolder: { Task { await viewModel.refreshDefaultFolderVideos() } },
                    onShowVideoInFinder: { viewModel.revealVideoInFinder($0) },
                    onDeleteVideo: { viewModel.deleteVideo($0) }
                )
            }
            .padding(16)
            .navigationSplitViewColumnWidth(min: 300, ideal: 440, max: 600)
        } detail: {
            TrimView(
                video: viewModel.selectedVideo,
                trimStart: startBinding,
                trimEnd: endBinding,
                selectedDuration: viewModel.selectedDuration,
                validationMessage: viewModel.trimValidationMessage,
                canExport: viewModel.canExport,
                isExporting: viewModel.isExporting,
                ffmpegAvailable: viewModel.ffmpegAvailable,
                infoMessage: viewModel.infoMessage,
                errorMessage: viewModel.errorMessage,
                lastExportedURL: viewModel.lastExportedURL,
                onExport: { Task { await viewModel.exportSelectedVideo() } },
                onRevealInFinder: { viewModel.revealExportInFinder() },
                onOpenExport: { viewModel.openExportedFile() }
            )
            .padding(16)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 1100, minHeight: 700)
        .focusedSceneValue(\.focusSearch) { [self] in searchFocusTrigger = UUID() }
        .focusedSceneValue(\.importVideos) { [self] in openVideoPicker() }
        .focusedSceneValue(\.setDefaultFolder) { [self] in isShowingFolderImporter = true }
        .focusedSceneValue(\.reloadLibrary) { [self] in
            Task { await viewModel.refreshDefaultFolderVideos() }
        }
        .focusedSceneValue(\.exportTrim) { [self] in
            Task { await viewModel.exportSelectedVideo() }
        }
        .fileImporter(
            isPresented: $isShowingFolderImporter,
            allowedContentTypes: [.folder]
        ) { result in
            viewModel.handleDefaultFolderSelection(result: result)
        }
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: $isDropTargeted, perform: handleDrop(providers:))
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 10)
                    .stroke(.tint, style: StrokeStyle(lineWidth: 2, dash: [8]))
                    .padding(8)
            }
        }
        .alert(
            "Target File Exists",
            isPresented: Binding(
                get: { viewModel.exportConflict != nil },
                set: { isPresented in
                    if !isPresented {
                        viewModel.cancelConflictResolution()
                    }
                }
            ),
            presenting: viewModel.exportConflict
        ) { _ in
            Button("Replace") {
                Task { await viewModel.resolveConflictWithReplace() }
            }
            Button("Keep Both") {
                Task { await viewModel.resolveConflictKeepBoth() }
            }
            Button("Cancel", role: .cancel) {
                viewModel.cancelConflictResolution()
            }
        } message: { conflict in
            Text("A file named \(conflict.proposedOutputURL.lastPathComponent) already exists. Choose how to continue.")
        }
    }

    private var outputSettingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Output Settings")
                .font(.headline)

            Toggle(
                "Override original video",
                isOn: Binding(
                    get: { viewModel.settings.overrideOriginal },
                    set: { viewModel.updateOverrideOriginal($0) }
                )
            )

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Output Name")
                        .frame(width: 90, alignment: .leading)
                    TextField(
                        "output filename",
                        text: Binding(
                            get: { viewModel.outputFileName },
                            set: { viewModel.updateOutputFileName($0) }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    Text(".\(viewModel.resolvedOutputExtension)")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }

                HStack {
                    Text("Format")
                        .frame(width: 90, alignment: .leading)
                    Picker("", selection: Binding(
                        get: { viewModel.settings.outputFormat },
                        set: { viewModel.updateOutputFormat($0) }
                    )) {
                        ForEach(OutputFormat.allCases) { format in
                            Text(format.rawValue).tag(format)
                        }
                    }
                    .labelsHidden()
                }

                HStack {
                    Text("Quality")
                        .frame(width: 90, alignment: .leading)
                    Picker("", selection: Binding(
                        get: { viewModel.settings.outputQuality },
                        set: { viewModel.updateOutputQuality($0) }
                    )) {
                        ForEach(OutputQuality.allCases) { quality in
                            Text(quality.rawValue).tag(quality)
                        }
                    }
                    .labelsHidden()
                }
            }
            .opacity(viewModel.settings.overrideOriginal ? 0.5 : 1)
            .disabled(viewModel.settings.overrideOriginal)
        }
    }

    private var startBinding: Binding<Double> {
        Binding(
            get: { viewModel.trimStart },
            set: { viewModel.updateTrimStart($0) }
        )
    }

    private var endBinding: Binding<Double> {
        Binding(
            get: { viewModel.trimEnd },
            set: { viewModel.updateTrimEnd($0) }
        )
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        let fileURLIdentifier = UTType.fileURL.identifier
        var handledAny = false

        for provider in providers where provider.hasItemConformingToTypeIdentifier(fileURLIdentifier) {
            handledAny = true
            provider.loadItem(forTypeIdentifier: fileURLIdentifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let droppedURL = item as? URL {
                    url = droppedURL
                } else if let droppedURL = item as? NSURL {
                    url = droppedURL as URL
                } else {
                    url = nil
                }

                guard let url else { return }
                Task { @MainActor in
                    await viewModel.importVideos([url])
                }
            }
        }

        return handledAny
    }

    private func openVideoPicker() {
        let panel = NSOpenPanel()
        panel.title = "Search Video with Finder"
        panel.message = "Select one or more videos to import."
        panel.prompt = "Import"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = true
        panel.allowedContentTypes = supportedVideoTypes()

        panel.begin { response in
            guard response == .OK else { return }
            Task { @MainActor in
                await viewModel.importVideos(panel.urls)
            }
        }
    }

    private func supportedVideoTypes() -> [UTType] {
        let extensions = ["mp4", "mov", "m4v", "mkv", "avi", "webm"]
        let extensionTypes = extensions.compactMap { UTType(filenameExtension: $0) }
        var types = [UTType.movie]
        types.append(contentsOf: extensionTypes)
        return Array(Set(types))
    }
}

#Preview {
    ContentView()
}
