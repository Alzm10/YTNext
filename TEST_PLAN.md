# Test plan

## 2.0 preview additions

Use the [2.0 validation checklist](docs/YTNEXT_2_0_VALIDATION.md) for device runs. Fixtures cover alternate and incompatible selectors, dependencies and restart-only state, metadata and timing snapshots, strict timeline reads, legacy and current profile records, persisted activation and future-schema preservation, Home rule explanations and reveal state, and transcript excerpt source references and cancellation. Verify CI compiles each language with its proper standard before linking Foundation fixtures. For performance comparisons use [the baseline protocol](PERFORMANCE_BASELINE.md).

Record revision, environment, command, expected outcome and actual outcome. Use separate labels for source compilation, unit tests, integration tests, simulator execution and physical-device checks.

## Portable baseline

Run `python3 -m unittest discover -s Tests -v`, `python3 Tools/audit_provenance.py`, Bash syntax checks and `git diff --check`. The inherited synthetic tests exercise Mach-O parsing and property-list maintenance, with no host binary.

## Native fixture

Build source on an authorized Mac. Exercise preference migration and validation, startup interruption, recovery status, lifecycle and reset with an owned Foundation/UIKit test host. Verify unsupported signatures, unavailable selectors, duplicate initialization, foreground scene selection, iPad multitasking and repeated activation. Use generated local AV fixtures for audio, video, chapters, captions and seek positions.

## Physical device

Start with the owner's iPhone 17 Pro Max on iOS 27.2.1 or the current installed version. Record exact build, host version and installation method. With an authorized host, compare default features, startup, screen reader, maximum Dynamic Type, landscape, network permission denial, background and foreground transitions, screen lock, offline playback, settings recovery and update rollback. Use AirPods and an available receiver only for the route-specific items. Run iPad and lower OS checks before broad compatibility claims.

## Failure and performance fixtures

Include malformed plists and archives, absent files, disk quota, duplicate names, bad external JSON, timeout or cancellation, unsupported runtime interfaces and interrupted operations. Establish cold and warm launch, main-thread time, memory, scrolling, background wakeups, request counts, playback battery and indexing baselines using Instruments before setting regression thresholds.

The portable startup fixture tests ordinary completed launches, one interruption, two interruptions, the safe-mode latch, manual recovery and saturation. Source CI also includes an Apple Foundation fixture for foreign preference keys, empty and legacy backups and invalid shapes. On device, verify that Safe Mode opens the recovery screen from the gear, that the latch survives restarting, and that manual recovery returns to normal after restarting. Test both a supported private host selector and unavailable selectors.

For media restore, validate settings-only, download-only, and mixed archives. The Foundation fixtures cover foreign keys, duplicate paths, canonical Unicode matches, case aliases, traversal, symlink entries, malformed headers, payload checksum mismatches, staged write failures and storage limits. Transaction fixtures verify same-name conflicts, an incompatible file/folder layout, settings namespace preservation, existing media after a merge, and an interrupted directory exchange plus settings write. On iPhone, confirm the app stages the archive before requesting a restart, that the library stays usable before restart, and that the new library and preferences appear together on relaunch. Repeat with insufficient real storage, process termination during extraction and during commit, a backup with large owned media, and a second restore before relaunch. Verify recoverable failures preserve the existing library and explain the outcome.

Use an owned UIKit fixture without either private settings class to verify the public launch recovery fallback. Check foreground activation, no foreground window, and repeated activation without a duplicate recovery sheet.

The local content rule fixture exercises channel allowlist and blocklist precedence, exact title rules, keyword matches and unknown channel handling. The owned Foundation profile fixture covers deterministic JSON round trips, schema rejection, duplicate Unicode rules and preview decisions. Host feed integration is a separate check.

The bookmark fixture creates owned timestamp records, searches title and note text, edits and deletes by ID, and verifies that concurrent saves persist. It also checks a damaged store is preserved and redacted summary output contains only the schema and record count.

Verify settings organization with an isolated defaults domain. Test malformed lists, duplicate keys, ordering, capacity and no-op edits. On device, add and remove a favorite from an options or search result page by long press and with VoiceOver, reopen both settings entries, change an option, and check that its shortcut opens the original settings page.

The offline transcript fixture checks payload field minimization, empty and oversized selections, invalid endpoints, and consent rejection for a different request or provider, a changed endpoint and receipt reuse. Provider transport and Keychain access require separate owned-device tests.

Verify the OLED installer on an authorized host in normal and safe mode. On a supported host, switch OLED appearance in ordinary settings, then disable the OLED hook module for the next launch and confirm that its status and the saved appearance choice persist separately.

The Now Playing duration fixture checks that the observer attaches once, reports a delayed duration on the main queue, ignores an earlier item’s queued callback after a switch, and detaches when playback stops or the observer is released. On device, lock the screen while playing imported media with distinct A/B titles and artwork. Advance to B and verify the title, artwork, start time and scrubber. Repeat with rapid changes, pause before duration loads, and stop playback.

The playback artwork fixture counts reader calls across 100 refreshes of one URL. It checks a delayed switch, missing artwork, a reset and reload, and main-queue delivery. On device, switch quickly between imported tracks with embedded artwork, a sidecar image, and no artwork. Check both local player views and the lock screen. Stop or replace a track while seeking and while repeat is active. Background and foreground the app with the mini-player visible, then rotate, minimize, and enter or exit PiP.

Beta 4 adds owned timeline and search-session fixtures. Test Objective-C selector argument types, invalid playback times, stale video identity, ranking, accents, English fallback, and index invalidation. On iPhone, enable Timestamp Bookmarks in Player Studio, save two positions with notes on a known video, jump and delete, and verify a second video does not show the first video’s bookmarks. Check tap-to-seek, speed controls, any supported Duo chapter menu, Settings search from both paths, and VoiceOver.

Beta 5 adds an owned Home renderer fixture and bookmark backup merge cases. Verify exact channel IDs, Unicode word boundaries, substring mode, incompatible signatures, unknown surfaces, mixed sections, and counts without input mutation. Verify schema-1 imports, repeated merges, duplicate positions, symlink rejection, conflicting IDs, and file-byte preservation after a rejected import. Run the device cases from the Beta 5 acceptance record.
