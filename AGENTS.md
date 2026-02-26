# Agent Instructions: video-trimmer

Guidance for AI coding agents working on this macOS SwiftUI project.

## Project Context

- **Type**: macOS app (SwiftUI)
- **Primary goal**: Keep a very simple local video trimmer UX (single start/end range)
- **Xcode project**: `video-trimmer.xcodeproj`
- **Scheme**: `video-trimmer`
- **Source folder**: `video-trimmer/` (uses `PBXFileSystemSynchronizedRootGroup`; new Swift files are auto-included)
- **Product spec**: `docs/initial-spec.md`

## Build and Run

Run from project root (folder containing `video-trimmer.xcodeproj`):

```bash
xcodebuild -project "video-trimmer.xcodeproj" -scheme "video-trimmer" -configuration Debug -destination 'platform=macOS' build
```

If Xcode build database is locked, use a custom DerivedData path:

```bash
xcodebuild -project "video-trimmer.xcodeproj" -scheme "video-trimmer" -configuration Debug -destination 'platform=macOS' -derivedDataPath ".build/DerivedData" build
```

Build Release artifact:

```bash
xcodebuild -project "video-trimmer.xcodeproj" -scheme "video-trimmer" -configuration Release -destination 'platform=macOS' build
```

## Runtime Dependencies

- `ffmpeg` is required for export.
- Basic check:

```bash
ffmpeg -version
```

- If missing, app should show a clear error and point users to:
  - https://ffmpeg.org/download.html

## Coding Conventions

- Keep UI intentionally minimal and easy to understand.
- Prefer predictable behavior over complex smart logic.
- Keep FFmpeg process/execution code separate from SwiftUI view code.
- Surface actionable user-facing errors (do not fail silently).
- Keep the implementation aligned with `docs/initial-spec.md` unless user asks for changes.

## File Management

- Do not manually edit `project.pbxproj` to add or remove source files.
- New `.swift` files under `video-trimmer/` are included automatically.
- Edit `project.pbxproj` only when changing build settings, target config, or dependencies.
