# Architecture

YTNext inherits an arm64 Objective-C/Objective-C++ enhancement from YTKACE 1.2.0. `Entry.mm` is the constructor. It registers preferences, starts onboarding and installs feature groups. A shared settings model drives the in-app and native settings entries.

```mermaid
flowchart TD
    Entry["Entry constructor"] --> Prefs["Preferences and startup"]
    Entry --> Modules["Feature installers"]
    Entry --> Settings["Settings entries"]
    Modules --> Runtime["Runtime hooks"]
    Modules --> Media["Media and storage"]
    Modules --> Services["External service clients"]
    Settings --> Prefs
    Settings --> Resources["Localization and assets"]
    Runtime --> Host["Host and iOS interfaces"]
```

```mermaid
flowchart TD
    Build["Build targets"] --> Toolchain["Theos and Apple SDK"]
    Build --> Source["Objective-C and Objective-C++"]
    Build --> Vendored["DuoKit and FFmpeg"]
    Build --> Resources["Bundle and language tables"]
    Source --> Frameworks["Foundation, UIKit, AVFoundation and other Apple frameworks"]
    Source --> Vendored
    Resources --> EJS["EJS and dependencies"]
    Source --> Host["Private host interfaces"]
```

Dependencies between inherited groups are not uniformly explicit. Settings entry invokes top-navigation visibility and glass drawing helpers, download controls depend on request observation and local import, and caption export is used by AirPlay and the library. Process-wide hooks are not uninstalled while their callers could be active. See the [baseline inventory](docs/audit/baseline-inventory.json) for the dependency entry points and [ADR index](docs/adr/0001-foundation-boundaries.md) for the project boundary.

## Launch recovery

`Runtime/StartupRecovery.mm` writes a small protected local state record before the enhancement installs optional hooks. The checkpoint completes after the app becomes active or enters the background normally. Two consecutive incomplete startups latch safe mode. An interruption is a process that did not reach a checkpoint, which includes some intentional force-quits during launch. Safe mode keeps the guarded settings gear path and opens a small recovery screen. The earlier startup setting remains intact if a requested change cannot be written. Users can set the next launch behavior and share a redacted report.

This checkpoint is early. It does not detect a crash later in a session or establish last-known-good preference rollback. The two settings entry selectors get a narrow method signature check. Comprehensive compatibility and dependency resolution remain in the backlog.

If both guarded host settings launchers are unavailable in safe mode, a public UIKit application activation observer attempts to present recovery from the active window. A host that cannot reach an active UIKit window cannot show this recovery screen.
