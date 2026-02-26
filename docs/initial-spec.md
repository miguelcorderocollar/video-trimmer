# Initial Spec: Video Trimmer (v1)

## Product Goal

Build a super simple macOS app to trim local videos with a single start/end range and export quickly.

## Scope (v1)

- Show videos from a configurable default folder on app launch.
- Display a simple video list with:
  - Thumbnail
  - Title (file name)
  - File format (extension)
  - Created date
- Let users open videos from other folders via a Finder picker.
- Let users drag and drop video files into the app window.
- Let users select one video, choose start and end, then export.
- Support output naming settings:
  - Suffix (default: `_trimmed`)
  - Override original file toggle (default: off)

## Out of Scope (for now)

- Multiple trim points (cutting in the middle / segment editing)
- Batch export
- Video effects, filters, transitions, captions
- Cloud storage integrations

## Primary User Stories

- As a user, I can choose a default folder so the app always opens to my main video library.
- As a user, I can quickly scan a list of videos with key metadata.
- As a user, I can find videos outside the default folder via Finder search/open.
- As a user, I can drag video files into the app without navigating folders.
- As a user, I can trim one video by setting start and end times.
- As a user, I can export with a suffix or overwrite the original video.

## UX Flows

### 1) Launch and Library View

- On launch, app reads the saved default folder setting.
- If folder exists and is accessible, load and show videos.
- If no folder is set (or folder is unavailable), show an empty state with:
  - `Set Default Folder` action
  - `Search Video with Finder` action
- Main list supports single selection only.

### 2) Finding Videos Outside Default Folder

- `Search Video with Finder` opens native macOS file picker.
- User can select one or more supported video files.
- Drag and drop onto main window also imports files for listing/trimming.

### 3) Trim Screen

- Opens when a video is selected.
- Shows video preview/player.
- Shows start and end controls (slider and/or time fields).
- Validation:
  - `start >= 0`
  - `end <= duration`
  - `start < end`
- `Export` button confirms and starts trimming.

### 4) Export Behavior

- Default behavior: write a new file in the same folder with suffix before extension.
  - Example: `clip.mp4` -> `clip_trimmed.mp4`
- If `Override original` is ON:
  - Export should replace the original file safely.
  - Recommended implementation: export temp file, then atomic replace.
- If target file already exists and override is OFF:
  - Show conflict prompt (`Replace`, `Keep Both` with incremented name, or `Cancel`).

## Settings

- **Default Folder**
  - Folder path used on launch.
- **Output Suffix**
  - Text value, default `_trimmed`.
  - Used only when override is OFF.
- **Override Original Video**
  - Boolean toggle, default OFF.
  - When ON, suffix field is disabled/ignored.

Persist settings in `UserDefaults`.

## FFmpeg Dependency

### Requirement

`ffmpeg` must be installed and available on PATH.

### Detection

- Check at app startup and before export.
- Suggested check command:
  - `ffmpeg -version`

### Error Handling When Missing

- Show clear, actionable error:
  - "FFmpeg is not installed. Install FFmpeg to export trimmed videos."
- Provide link/button to official site:
  - https://ffmpeg.org/download.html
- Keep app usable for browsing, but disable export actions.

## Technical Notes (Implementation Direction)

- **UI**: SwiftUI + AVKit video preview.
- **File scanning**: FileManager + metadata extraction.
- **Thumbnail generation**: AVAssetImageGenerator.
- **Trimming engine**: execute FFmpeg via `Process`.
- **Data model**: lightweight `VideoItem` model with id, URL, title, extension, createdDate, thumbnail.

## Acceptance Criteria (v1)

- User can set/change default folder.
- App opens and lists videos from default folder.
- List rows show thumbnail, title, format, and created date.
- User can add videos from Finder picker and drag/drop.
- User can set start/end and export one trimmed file.
- Default export suffix is `_trimmed`.
- Override original toggle defaults to OFF and works correctly when enabled.
- Missing FFmpeg surfaces a clear error + official install link.

## Future Enhancements

- Multiple trim points (remove one or many middle segments)
- Batch trimming
- Export presets (codec/quality)
- Recent exports history
