# Changelog

## Unreleased — 2.0 Ultimate Edition Preview

- Managed module capability diagnostics, restart-based recovery controls, startup work timing and revision attribution.
- Custom sleep countdowns, quiet completion and end-of-video identity checks.
- Nine viewing profile presets, editable custom copies, bounded import/export and reversible permanent and temporary preferences.
- Home filter preview decisions and temporary reveal.
- Local Study Excerpts from open captions, with timestamp navigation and explicit bookmark saving.
- Personal Library links, local media filename search, consolidated privacy controls and a source artifact check.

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
