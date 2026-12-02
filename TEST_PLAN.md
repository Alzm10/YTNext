# Test plan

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

For media restore, validate a settings-only export, an older download-only archive, a mixed archive with a foreign key, existing media with the same filename, directory conflicts, insufficient space, interrupted import and simultaneous exports. Confirm the mixed archive changes neither settings nor downloaded media. The Apple Foundation archive fixture exercises duplicate paths, canonical Unicode matches, case aliases, path traversal, symlink entries, malformed headers and storage-limit arithmetic. If a later file fails during a restore, already committed per-file replacements can remain. Whole-library rollback is pending.

Use an owned UIKit fixture without either private settings class to verify the public launch recovery fallback. Check foreground activation, no foreground window, and repeated activation without a duplicate recovery sheet.
