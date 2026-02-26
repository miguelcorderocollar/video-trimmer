//
//  LibraryListView.swift
//  video-trimmer
//

import SwiftUI

enum LibrarySortOption: String, CaseIterable, Identifiable {
    case dateNewest = "Date (Newest)"
    case dateOldest = "Date (Oldest)"
    case nameAZ = "Name (A\u{2013}Z)"
    case nameZA = "Name (Z\u{2013}A)"

    var id: String { rawValue }
}

struct LibraryListView: View {
    let items: [VideoItem]
    @Binding var selection: URL?
    let defaultFolderPath: String
    let isLoading: Bool
    let searchFocusTrigger: UUID
    let onSetDefaultFolder: () -> Void
    let onSearchVideoWithFinder: () -> Void
    let onReloadDefaultFolder: () -> Void
    let onShowVideoInFinder: (VideoItem) -> Void
    let onDeleteVideo: (VideoItem) -> Void

    @State private var searchText = ""
    @State private var sortOption: LibrarySortOption = .dateNewest
    @State private var videoToDelete: VideoItem?
    @FocusState private var isSearchFieldFocused: Bool

    private var filteredAndSortedItems: [VideoItem] {
        let filtered: [VideoItem]
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            filtered = items
        } else {
            let query = searchText.lowercased()
            filtered = items.filter { $0.title.lowercased().contains(query) }
        }

        return filtered.sorted { left, right in
            switch sortOption {
            case .dateNewest:
                if let result = compareDates(left.createdDate, right.createdDate, ascending: false) {
                    return result
                }
                return left.title.localizedCaseInsensitiveCompare(right.title) == .orderedAscending
            case .dateOldest:
                if let result = compareDates(left.createdDate, right.createdDate, ascending: true) {
                    return result
                }
                return left.title.localizedCaseInsensitiveCompare(right.title) == .orderedAscending
            case .nameAZ:
                return left.title.localizedCaseInsensitiveCompare(right.title) == .orderedAscending
            case .nameZA:
                return left.title.localizedCaseInsensitiveCompare(right.title) == .orderedDescending
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Library")
                    .font(.title3.weight(.semibold))
                Text(defaultFolderPath)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            HStack {
                Button("Set Default Folder", action: onSetDefaultFolder)
                Button("Search Video with Finder", action: onSearchVideoWithFinder)
                Spacer()
                Button("Reload", action: onReloadDefaultFolder)
                    .disabled(isLoading)
            }

            HStack(spacing: 8) {
                TextField("Filter by name\u{2026}", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .focused($isSearchFieldFocused)

                Picker("Sort", selection: $sortOption) {
                    ForEach(LibrarySortOption.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .fixedSize()
            }

            if isLoading {
                ProgressView("Loading videos...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else if items.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("No videos available")
                        .font(.headline)
                    Text("Set a default folder, search with Finder, or drag and drop videos into the app.")
                        .foregroundStyle(.secondary)
                    HStack {
                        Button("Set Default Folder", action: onSetDefaultFolder)
                        Button("Search Video with Finder", action: onSearchVideoWithFinder)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.top, 16)
            } else if filteredAndSortedItems.isEmpty {
                Text("No matches for \"\(searchText)\"")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.top, 16)
            } else {
                List(selection: $selection) {
                    ForEach(filteredAndSortedItems) { item in
                        VideoRow(item: item)
                            .tag(item.id)
                            .contextMenu {
                                Button {
                                    onShowVideoInFinder(item)
                                } label: {
                                    Label("Show in Finder", systemImage: "folder")
                                }

                                Divider()

                                Button(role: .destructive) {
                                    videoToDelete = item
                                } label: {
                                    Label("Move to Trash", systemImage: "trash")
                                }
                            }
                    }
                }
                .onDeleteCommand {
                    if let selectedURL = selection,
                       let video = items.first(where: { $0.id == selectedURL }) {
                        videoToDelete = video
                    }
                }
            }
        }
        .onChange(of: searchFocusTrigger) { _, _ in
            isSearchFieldFocused = true
        }
        .alert(
            "Move to Trash",
            isPresented: Binding(
                get: { videoToDelete != nil },
                set: { if !$0 { videoToDelete = nil } }
            )
        ) {
            Button("Move to Trash", role: .destructive) {
                if let video = videoToDelete {
                    onDeleteVideo(video)
                    videoToDelete = nil
                }
            }
            Button("Cancel", role: .cancel) {
                videoToDelete = nil
            }
        } message: {
            if let video = videoToDelete {
                Text("Are you sure you want to move \"\(video.title)\" to the Trash?")
            }
        }
    }

    private func compareDates(_ lhs: Date?, _ rhs: Date?, ascending: Bool) -> Bool? {
        switch (lhs, rhs) {
        case let (.some(l), .some(r)):
            if l == r { return nil }
            return ascending ? l < r : l > r
        case (.some, .none):
            return true
        case (.none, .some):
            return false
        case (.none, .none):
            return nil
        }
    }
}

private struct VideoRow: View {
    let item: VideoItem

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let thumbnail = item.thumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Rectangle().fill(.quaternary)
                        Image(systemName: "video")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 72, height: 46)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(item.fileExtension)
                    if let createdDate = item.createdDate {
                        Text("\u{2022}")
                        Text(Self.dateFormatter.string(from: createdDate))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
