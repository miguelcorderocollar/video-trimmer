# video-trimmer

Simple macOS app to trim local videos with one start/end range.

## Current Features

- Default folder shown on launch.
- Video library list with thumbnail, title, format, and created date.
- Import videos from Finder picker.
- Drag and drop video files into the app window.
- Trim a single range with start/end controls and preview.
- Export options:
  - Suffix naming (default `_trimmed`)
  - Override original file (default off)
- Export conflict handling (`Replace`, `Keep Both`, `Cancel`).
- FFmpeg availability checks with actionable install guidance.

## Requirements

- macOS with Xcode 26.2+.
- FFmpeg installed and available in `PATH`.

Check FFmpeg:

```bash
ffmpeg -version
```

Install FFmpeg from:

- https://ffmpeg.org/download.html
- Homebrew (macOS): `brew install ffmpeg`

## Quick Start

1. Open `video-trimmer.xcodeproj` in Xcode.
2. Run the app (`Cmd+R`).
3. Set your default video folder.
4. Select or import a video.
5. Set start/end and export.

## Build (CLI)

Run from project root:

```bash
xcodebuild -project "video-trimmer.xcodeproj" -scheme "video-trimmer" -configuration Debug -destination 'platform=macOS' build
```

If the build database is locked:

```bash
xcodebuild -project "video-trimmer.xcodeproj" -scheme "video-trimmer" -configuration Debug -destination 'platform=macOS' -derivedDataPath ".build/DerivedData" build
```

Build Release:

```bash
xcodebuild -project "video-trimmer.xcodeproj" -scheme "video-trimmer" -configuration Release -destination 'platform=macOS' build
```

## Manual Test Checklist

- Launch with no default folder and verify empty state.
- Set default folder and verify list population.
- Confirm row metadata and thumbnails render.
- Import from Finder picker.
- Drag/drop one or more videos.
- Trim and export using default suffix behavior.
- Enable override and confirm safe replacement flow.
- Trigger missing FFmpeg case and verify error/link.

## Development Notes

- Product spec: `docs/initial-spec.md`.
- Source code lives in `video-trimmer/`.
- `ffmpeg` is required only for export; browsing/import remains available without it.
- Scope intentionally stays minimal: one trim range per export.

## Roadmap

- Multiple trim points.
- Batch export.
- Export presets (codec/quality).

## License

MIT. See `LICENSE`.
