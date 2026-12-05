# Changelog

## Unreleased — 2.0 Ultimate Edition Preview

- Added a native Appearance Studio with light, dark and OLED themes, accent colors, density and navigation preferences, live preview and Files interchange.
- Added password protection to Library Backup, including the optional Saved Study payload, with bounded unlock and existing archive verification.
- Added offline caption evidence search across Saved Study and a confirmed Saved Study deletion action in Privacy Center. The library now sorts by name, file date, file size or watch progress and includes a recently modified media view.
- Added an Audio Studio with current output and the system AirPlay picker, plus confirmed import and export for Home rule files.

- Managed module capability diagnostics, restart-based recovery controls, startup work timing and revision attribution.
- Custom sleep countdowns, quiet completion and end-of-video identity checks.
- Nine viewing profile presets, editable custom copies, favorites, bounded import/export and reversible permanent and temporary preferences.
- Home filter preview decisions and temporary reveal.
- Local Study Excerpts from open captions, with timestamp navigation and explicit bookmark saving.
- Native Control Center with Essential, Advanced and Developer modes, product search and access to legacy settings.
- Editable local speed presets, item-aware precision scrubbing, A–B repeat, embedded local chapters, supported paused frame stepping and audio interruption handling.
- Verify live video and canonical channel identity before applying per-channel starting speeds.
- Search bookmarks, notes, media and settings destinations together. Organize library items with collections, tags and favorites, and resume local items from Continue Watching.
- Deterministic Study Cards and caption evidence search with source timestamps and note saving.
- Shared local sleep timer across audio and video views, including an end-of-chapter option for compatible media.
- Subtitle Studio for local sidecar captions, with preview, reset and bounded asynchronous loading.
- Local Gesture Studio with configurable double tap, triple tap, long press, seek intervals and swipe sensitivity.
- Minimum and maximum duration rules, opt-in rules for the active viewing profile, temporary topic muting and previews for supported Home items.
- Versioned Library Backup through Apple Files, with integrity checks, previews and selection of sections to merge.
- Search saved captions offline, read AI results separately from their timestamped source quotes, and copy text using the context menu or VoiceOver.
- Set an OpenAI request limit for the current app session and see the remaining count before approving a send.
- Validate Files backups and recovery journals against the open local file before reading, with size limits and symbolic-link rejection.
- Compare a phrase across two saved transcripts offline. View matching cue counts and each transcript's original quotes and timestamps.
- Assign or clear a collection for multiple bookmarks and local media items in one update while preserving their tags and favorites.
- Verify an approved rollback archive's checksum and compare its app and extension identities with the staged SideStore checkpoint before exporting.
- Retry an interrupted Library Backup restore from the backup screen.
- Show Intelligence cancellation immediately and announce completion with VoiceOver when the result screen is visible.
- Find bookmarks and local media with no assigned collection in the Unfiled smart view.
- Consolidated privacy controls and a source artifact check.

## Unreleased

- Add opt-in Home filters with channel IDs, title phrases, whole-word matching, a pause switch, and a last-update count.
- Add a bookmark manager with search, video grouping, note editing, and atomic JSON backup import and export.
- Mark duplicate bookmark positions, preserve current entries during import, and add Saved and Home and Content settings categories.

- Add opt-in timestamp bookmarks with notes, per-video browsing, deletion, and checked seeking.
- Build the settings search index lazily and reuse ranked results across the custom settings display.
- Validate host seek signatures for tap and chapter controls. Reuse speed button images and queue startup log cleanup.

- Share one background artwork load across Now Playing and both active local player views.
- Suspend the mini-player refresh timer in the background and skip layout writes when its frame is unchanged.
- Detach local playback time observers on stop and discard seek and repeat callbacks for replaced items.

- Refresh local media’s lock-screen duration when AVFoundation reports a change and discard updates from replaced items.

- Pin the source audit to upstream YTKACE v1.2.0 and establish YTNext engineering documentation.
- Record baseline source, issues, release history, security findings and verification gaps.
- Replace inherited distribution workflows on the development branch with portable checks and an Apple SDK compile-only job.
- Reject settings backups that contain keys outside the inherited enhancement namespace. Preserve existing media on individual file replacement and report restore failures.
- Add manual and automatic launch recovery with a local, redacted report, and stop first-launch Cast discovery.
- Apply YTNext branding to settings, onboarding and the enhancement tab while keeping legacy settings and paths compatible.
- Add vendored dependency locks, source SBOM, advisory and secret checks, static analysis, manifest checksums, and changelog tooling.
