//
//  AppSettings.swift
//  video-trimmer
//

import Foundation

struct AppSettings {
    var defaultFolderURL: URL?
    var outputSuffix: String
    var overrideOriginal: Bool

    static let defaultSuffix = "_trimmed"
}
