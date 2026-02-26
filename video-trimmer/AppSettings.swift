//
//  AppSettings.swift
//  video-trimmer
//

import Foundation

struct AppSettings {
    var defaultFolderURL: URL?
    var overrideOriginal: Bool
    var outputFormat: OutputFormat
    var outputQuality: OutputQuality

    static let defaultOutputNameSuffix = "_trimmed"
}

enum OutputFormat: String, CaseIterable, Identifiable {
    case same = "Same as Input"
    case mp4 = "MP4"
    case mov = "MOV"
    case mkv = "MKV"
    case avi = "AVI"
    case webm = "WebM"

    var id: String { rawValue }

    var fileExtension: String? {
        switch self {
        case .same: return nil
        case .mp4: return "mp4"
        case .mov: return "mov"
        case .mkv: return "mkv"
        case .avi: return "avi"
        case .webm: return "webm"
        }
    }
}

enum OutputQuality: String, CaseIterable, Identifiable {
    case original = "Original (no re-encode)"
    case high = "High"
    case medium = "Medium"
    case low = "Low"

    var id: String { rawValue }
}
