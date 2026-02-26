//
//  ContentView.swift
//  video-trimmer
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var viewModel = AppViewModel()
    @State private var isShowingFolderImporter = false
    @State private var isDropTargeted = false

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
                    onSetDefaultFolder: { isShowingFolderImporter = true },
                    onSearchVideoWithFinder: openVideoPicker,
                    onReloadDefaultFolder: { Task { await viewModel.refreshDefaultFolderVideos() } }
                )
            }
            .padding(16)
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
                onExport: { Task { await viewModel.exportSelectedVideo() } }
            )
            .padding(16)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 1100, minHeight: 700)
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

            HStack {
                Text("Suffix")
                TextField(
                    "_trimmed",
                    text: Binding(
                        get: { viewModel.settings.outputSuffix },
                        set: { viewModel.updateOutputSuffix($0) }
                    )
                )
                .disabled(viewModel.settings.overrideOriginal)
            }
            .opacity(viewModel.settings.overrideOriginal ? 0.5 : 1)
            .help("Used when override original is off.")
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
