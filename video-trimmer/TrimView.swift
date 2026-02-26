//
//  TrimView.swift
//  video-trimmer
//

import AVKit
import AVFoundation
import Foundation
import SwiftUI

struct TrimView: View {
    let video: VideoItem?
    @Binding var trimStart: Double
    @Binding var trimEnd: Double
    let selectedDuration: Double
    let validationMessage: String?
    let canExport: Bool
    let isExporting: Bool
    let ffmpegAvailable: Bool
    let infoMessage: String?
    let errorMessage: String?
    let lastExportedURL: URL?
    let onExport: () -> Void
    let onRevealInFinder: () -> Void
    let onOpenExport: () -> Void

    @State private var player: AVPlayer?
    @State private var isRangeScrubbing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let video {
                VideoPlayer(player: player)
                    .frame(minHeight: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 12) {
                    Text(video.url.lastPathComponent)
                        .font(.headline)
                        .lineLimit(1)
                    Text("Duration: \(formatTime(selectedDuration))")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Range")
                        TrimRangeSlider(
                            start: $trimStart,
                            end: $trimEnd,
                            bounds: 0...max(0, selectedDuration),
                            onPreviewTimeChanged: previewScrubTimeChanged
                        )

                        HStack {
                            Text("Start: \(formatTime(trimStart))")
                            Spacer()
                            Text("End: \(formatTime(trimEnd))")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Start (seconds)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField("Start", value: $trimStart, format: .number.precision(.fractionLength(2)))
                                    .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("End (seconds)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField("End", value: $trimEnd, format: .number.precision(.fractionLength(2)))
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                    }
                }

                if let validationMessage {
                    Text(validationMessage)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Select a video to start trimming.")
                        .foregroundStyle(.secondary)
                    Text("You can also drag and drop videos into the window.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            if !ffmpegAvailable {
                HStack(spacing: 8) {
                    Text("FFmpeg is not installed. Install FFmpeg to export trimmed videos.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Link("Install FFmpeg", destination: URL(string: "https://ffmpeg.org/download.html")!)
                        .font(.caption)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            } else if let infoMessage {
                HStack(spacing: 8) {
                    Text(infoMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if lastExportedURL != nil {
                        Button("Show in Finder", action: onRevealInFinder)
                            .font(.caption)
                            .buttonStyle(.link)
                        Button("Open", action: onOpenExport)
                            .font(.caption)
                            .buttonStyle(.link)
                    }
                }
            }

            HStack {
                KeyboardShortcutsButton()
                Spacer()
                Button(isExporting ? "Exporting..." : "Export", action: onExport)
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(!canExport)
            }
        }
        .onAppear {
            updatePlayer(for: video?.url)
        }
        .onChange(of: video?.id) { _, _ in
            updatePlayer(for: video?.url)
        }
        .onChange(of: trimStart) { _, newValue in
            if !isRangeScrubbing {
                seekPlayer(to: newValue)
            }
        }
        .onChange(of: trimEnd) { _, newValue in
            if !isRangeScrubbing {
                seekPlayer(to: newValue)
            }
        }
    }

    private func updatePlayer(for url: URL?) {
        guard let url else {
            player?.pause()
            player = nil
            return
        }

        player = AVPlayer(url: url)
        seekPlayer(to: trimStart)
    }

    private func seekPlayer(to timeInSeconds: Double) {
        guard let player else {
            return
        }

        let clampedTime = max(0, min(timeInSeconds, selectedDuration))
        let time = CMTime(seconds: clampedTime, preferredTimescale: 600)
        player.pause()
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func previewScrubTimeChanged(_ timeInSeconds: Double?) {
        guard let timeInSeconds else {
            isRangeScrubbing = false
            return
        }

        isRangeScrubbing = true
        seekPlayer(to: timeInSeconds)
    }

    private func formatTime(_ value: Double) -> String {
        guard value.isFinite, value >= 0 else {
            return "0:00.00"
        }

        let totalSeconds = Int(value)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        let hundredths = Int((value - floor(value)) * 100)
        return String(format: "%d:%02d.%02d", minutes, seconds, hundredths)
    }
}

private struct TrimRangeSlider: View {
    enum Handle {
        case start
        case end
    }

    @Binding var start: Double
    @Binding var end: Double
    let bounds: ClosedRange<Double>
    let onPreviewTimeChanged: (Double?) -> Void

    @State private var activeHandle: Handle?

    private let trackHeight: CGFloat = 6
    private let thumbDiameter: CGFloat = 16

    var body: some View {
        GeometryReader { geometry in
            let usableWidth = max(1, geometry.size.width - thumbDiameter)
            let startX = xPosition(for: start, usableWidth: usableWidth)
            let endX = xPosition(for: end, usableWidth: usableWidth)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.quaternary)
                    .frame(height: trackHeight)
                    .offset(x: thumbDiameter / 2)

                Capsule()
                    .fill(.tint)
                    .frame(width: max(0, endX - startX), height: trackHeight)
                    .offset(x: startX + thumbDiameter / 2)

                Circle()
                    .fill(.white)
                    .overlay(Circle().stroke(.tint, lineWidth: 2))
                    .frame(width: thumbDiameter, height: thumbDiameter)
                    .offset(x: startX)
                    .shadow(radius: 1)

                Circle()
                    .fill(.white)
                    .overlay(Circle().stroke(.tint, lineWidth: 2))
                    .frame(width: thumbDiameter, height: thumbDiameter)
                    .offset(x: endX)
                    .shadow(radius: 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let clampedX = max(0, min(usableWidth, value.location.x - thumbDiameter / 2))
                        let scrubTime = valueAtPosition(clampedX, usableWidth: usableWidth)

                        if activeHandle == nil {
                            let startDistance = abs(startX - clampedX)
                            let endDistance = abs(endX - clampedX)
                            activeHandle = startDistance <= endDistance ? .start : .end
                        }

                        switch activeHandle {
                        case .start:
                            start = clampedStart(scrubTime)
                            onPreviewTimeChanged(start)
                        case .end:
                            end = clampedEnd(scrubTime)
                            onPreviewTimeChanged(end)
                        case .none:
                            break
                        }
                    }
                    .onEnded { _ in
                        activeHandle = nil
                        onPreviewTimeChanged(nil)
                    }
            )
        }
        .frame(height: 28)
    }

    private func xPosition(for value: Double, usableWidth: CGFloat) -> CGFloat {
        let lower = bounds.lowerBound
        let upper = bounds.upperBound
        let span = max(upper - lower, .leastNonzeroMagnitude)
        let progress = (value - lower) / span
        return CGFloat(progress) * usableWidth
    }

    private func valueAtPosition(_ x: CGFloat, usableWidth: CGFloat) -> Double {
        let lower = bounds.lowerBound
        let upper = bounds.upperBound
        let span = upper - lower
        guard span > 0 else {
            return lower
        }

        let progress = Double(x / usableWidth)
        return lower + (span * progress)
    }

    private func clampedStart(_ value: Double) -> Double {
        let minimumGap = min(0.01, max(0, bounds.upperBound - bounds.lowerBound))
        let maxStart = max(bounds.lowerBound, end - minimumGap)
        return min(max(value, bounds.lowerBound), maxStart)
    }

    private func clampedEnd(_ value: Double) -> Double {
        let minimumGap = min(0.01, max(0, bounds.upperBound - bounds.lowerBound))
        let minEnd = min(bounds.upperBound, start + minimumGap)
        return max(min(value, bounds.upperBound), minEnd)
    }
}

private struct KeyboardShortcutsButton: View {
    @State private var isShowingPopover = false

    private static let shortcuts: [(key: String, label: String)] = [
        ("\u{2318}K", "Filter library"),
        ("\u{2318}O", "Import videos"),
        ("\u{21E7}\u{2318}O", "Set default folder"),
        ("\u{2318}R", "Reload library"),
        ("\u{2318}\u{21A9}", "Export"),
        ("\u{232B}", "Delete selected video"),
    ]

    var body: some View {
        Button {
            isShowingPopover.toggle()
        } label: {
            Image(systemName: "keyboard")
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help("Keyboard Shortcuts")
        .popover(isPresented: $isShowingPopover, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Keyboard Shortcuts")
                    .font(.headline)
                    .padding(.bottom, 10)

                ForEach(Self.shortcuts, id: \.key) { shortcut in
                    HStack(spacing: 0) {
                        Text(shortcut.key)
                            .font(.system(.body, design: .monospaced))
                            .frame(width: 64, alignment: .trailing)
                        Text(shortcut.label)
                            .padding(.leading, 12)
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(16)
            .frame(width: 280)
        }
    }
}
