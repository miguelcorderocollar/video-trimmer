//
//  FFmpegService.swift
//  video-trimmer
//

import Foundation

enum FFmpegServiceError: LocalizedError {
    case notInstalled
    case invalidTrimRange
    case processFailed(String)

    var errorDescription: String? {
        switch self {
        case .notInstalled:
            return "FFmpeg is not installed. Install FFmpeg to export trimmed videos."
        case .invalidTrimRange:
            return "Start and end times are invalid."
        case let .processFailed(message):
            return message
        }
    }
}

final class FFmpegService {
    private struct CommandResult {
        let status: Int32
        let stderr: String
    }

    private let fileManager: FileManager
    private var cachedExecutablePath: String?

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func checkAvailability() async -> Bool {
        guard let executablePath = resolveExecutablePath() else {
            return false
        }

        do {
            let result = try await runProcess(executablePath: executablePath, arguments: ["-version"])
            return result.status == 0
        } catch {
            return false
        }
    }

    func trim(
        inputURL: URL,
        start: Double,
        end: Double,
        outputURL: URL,
        quality: OutputQuality = .original
    ) async throws {
        guard start >= 0, end > start else {
            throw FFmpegServiceError.invalidTrimRange
        }
        guard let executablePath = resolveExecutablePath() else {
            throw FFmpegServiceError.notInstalled
        }

        var arguments = [
            "-hide_banner",
            "-loglevel", "error",
            "-ss", timestamp(start),
            "-to", timestamp(end),
            "-i", inputURL.path,
        ]

        arguments.append(contentsOf: codecArguments(
            for: quality,
            inputExtension: inputURL.pathExtension,
            outputExtension: outputURL.pathExtension
        ))
        arguments.append(contentsOf: ["-y", outputURL.path])

        let result = try await runProcess(executablePath: executablePath, arguments: arguments)
        guard result.status == 0 else {
            let message = result.stderr.isEmpty ? "FFmpeg failed with exit code \(result.status)." : result.stderr
            throw FFmpegServiceError.processFailed(message)
        }
    }

    private func codecArguments(
        for quality: OutputQuality,
        inputExtension: String,
        outputExtension: String
    ) -> [String] {
        let normalizedInputExtension = inputExtension.lowercased()
        let normalizedOutputExtension = outputExtension.lowercased()
        let didChangeContainer = normalizedInputExtension != normalizedOutputExtension

        // "Original" means stream copy only when the container is unchanged.
        let effectiveQuality: OutputQuality = quality == .original && didChangeContainer ? .high : quality

        if normalizedOutputExtension == "webm" {
            return webmCodecArguments(for: effectiveQuality)
        }
        return h264CodecArguments(for: effectiveQuality)
    }

    private func h264CodecArguments(for quality: OutputQuality) -> [String] {
        switch quality {
        case .original:
            return ["-c", "copy"]
        case .high:
            return ["-c:v", "libx264", "-crf", "18", "-preset", "medium", "-c:a", "aac", "-b:a", "192k"]
        case .medium:
            return ["-c:v", "libx264", "-crf", "23", "-preset", "medium", "-c:a", "aac", "-b:a", "128k"]
        case .low:
            return ["-c:v", "libx264", "-crf", "28", "-preset", "fast", "-c:a", "aac", "-b:a", "96k"]
        }
    }

    private func webmCodecArguments(for quality: OutputQuality) -> [String] {
        switch quality {
        case .original:
            return ["-c", "copy"]
        case .high:
            return ["-c:v", "libvpx-vp9", "-crf", "20", "-b:v", "0", "-c:a", "libopus", "-b:a", "128k"]
        case .medium:
            return ["-c:v", "libvpx-vp9", "-crf", "30", "-b:v", "0", "-c:a", "libopus", "-b:a", "96k"]
        case .low:
            return ["-c:v", "libvpx-vp9", "-crf", "40", "-b:v", "0", "-c:a", "libopus", "-b:a", "64k"]
        }
    }

    private func runProcess(executablePath: String, arguments: [String]) async throws -> CommandResult {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let stdout = Pipe()
            let stderr = Pipe()

            process.executableURL = URL(fileURLWithPath: executablePath)
            process.arguments = arguments
            process.environment = resolvedEnvironment()
            process.standardOutput = stdout
            process.standardError = stderr

            process.terminationHandler = { proc in
                let stderrData = stderr.fileHandleForReading.readDataToEndOfFile()
                let stderrString = String(data: stderrData, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                continuation.resume(returning: CommandResult(status: proc.terminationStatus, stderr: stderrString))
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: FFmpegServiceError.notInstalled)
            }
        }
    }

    private func resolveExecutablePath() -> String? {
        if let cachedExecutablePath, fileManager.isExecutableFile(atPath: cachedExecutablePath) {
            return cachedExecutablePath
        }

        for candidate in ffmpegPathCandidates() where fileManager.isExecutableFile(atPath: candidate) {
            cachedExecutablePath = candidate
            return candidate
        }

        if let whichPath = findExecutableUsingWhich(), fileManager.isExecutableFile(atPath: whichPath) {
            cachedExecutablePath = whichPath
            return whichPath
        }

        return nil
    }

    private func ffmpegPathCandidates() -> [String] {
        var candidates: [String] = []

        if let explicitPath = ProcessInfo.processInfo.environment["FFMPEG_PATH"], !explicitPath.isEmpty {
            candidates.append(explicitPath)
        }

        if let path = ProcessInfo.processInfo.environment["PATH"] {
            let directories = path
                .split(separator: ":")
                .map(String.init)
                .filter { !$0.isEmpty }
            candidates.append(contentsOf: directories.map { "\($0)/ffmpeg" })
        }

        candidates.append(contentsOf: [
            "/opt/homebrew/bin/ffmpeg",
            "/usr/local/bin/ffmpeg",
            "/usr/bin/ffmpeg"
        ])

        var uniqueCandidates: [String] = []
        var seen: Set<String> = []
        for candidate in candidates where seen.insert(candidate).inserted {
            uniqueCandidates.append(candidate)
        }
        return uniqueCandidates
    }

    private func findExecutableUsingWhich() -> String? {
        let process = Process()
        let stdout = Pipe()
        let stderr = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
        process.arguments = ["ffmpeg"]
        process.environment = resolvedEnvironment()
        process.standardOutput = stdout
        process.standardError = stderr

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }

        guard process.terminationStatus == 0 else {
            return nil
        }

        let outputData = stdout.fileHandleForReading.readDataToEndOfFile()
        let path = String(data: outputData, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let path, !path.isEmpty else {
            return nil
        }

        return path
    }

    private func timestamp(_ value: Double) -> String {
        String(format: "%.3f", value)
    }

    private func resolvedEnvironment() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let extraPaths = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        if let existingPath = environment["PATH"], !existingPath.isEmpty {
            environment["PATH"] = "\(existingPath):\(extraPaths)"
        } else {
            environment["PATH"] = extraPaths
        }
        return environment
    }
}
