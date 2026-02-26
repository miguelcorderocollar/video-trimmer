# Simplest Video Trimmer

Minimal macOS app to trim local videos. One range, one export. Built with SwiftUI and FFmpeg.

## Features

**Library** -- Browse a default folder, import via Finder or drag-and-drop, filter by name, sort by date or name, delete to Trash.

**Trim** -- Visual range slider + numeric start/end fields with live preview scrubbing.

**Export** -- Custom output filename, format (MP4/MOV/MKV/AVI/WebM), quality (original copy or re-encode at high/medium/low), override original toggle, conflict handling. Show result in Finder or open directly.

**Shortcuts** -- `Cmd+K` filter, `Cmd+O` import, `Shift+Cmd+O` set folder, `Cmd+R` reload, `Cmd+Return` export, `Delete` trash video.

## Requirements

- macOS with Xcode 26.2+
- FFmpeg (`brew install ffmpeg` or [ffmpeg.org](https://ffmpeg.org/download.html))

## Quick Start

1. Open `video-trimmer.xcodeproj` in Xcode.
2. Run (`Cmd+R`), set a default folder, pick a video, trim, export.

## Build (CLI)

```bash
xcodebuild -project "video-trimmer.xcodeproj" -scheme "video-trimmer" -configuration Debug -destination 'platform=macOS' build
```

Use `-derivedDataPath ".build/DerivedData"` if the build database is locked. Swap `Debug` for `Release` for a release build.

## License

MIT. See `LICENSE`.
