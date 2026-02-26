//
//  VideoItem.swift
//  video-trimmer
//

import AppKit
import Foundation

struct VideoItem: Identifiable {
    var id: URL { url }
    let url: URL
    let title: String
    let fileExtension: String
    let createdDate: Date?
    let duration: Double
    let thumbnail: NSImage?
}
