//
//  LibraryListView.swift
//  video-trimmer
//

import SwiftUI

struct LibraryListView: View {
    let items: [VideoItem]
    @Binding var selection: URL?
    let defaultFolderPath: String
    let isLoading: Bool
    let onSetDefaultFolder: () -> Void
    let onSearchVideoWithFinder: () -> Void
    let onReloadDefaultFolder: () -> Void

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
            } else {
                List(selection: $selection) {
                    ForEach(items) { item in
                        VideoRow(item: item)
                            .tag(item.id)
                    }
                }
            }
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
                        Text("•")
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
