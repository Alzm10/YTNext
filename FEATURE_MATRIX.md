# Feature matrix

## 2.0 preview

| Capability | Current scope | Verification remaining |
| --- | --- | --- |
| Module management | Recovery, OLED, haptics, transcript, timestamp bookmarks and sleep timer. Next-launch overrides for optional modules. | Host launch, Safe Mode, isolation and wider installer coverage. |
| Smart Viewing Profiles | Nine presets, editable custom profiles, import/export and playback-only overrides. | Device tests of caption, autoplay, speed and Shorts precedence. Scheduling and channel overrides are open. |
| Content Control | Existing Home rule engine with previews and temporary reveal. | Expiry, Home refresh and unsupported renderer behavior on device. |
| Study Excerpts | Bounded local caption selections, search, copy, verified seek and explicit timestamp-note saving. | Device transcript UI. Model integrations remain open. |
| Personal Library | A System Health destination for searchable bookmark notes and saved media filename search. | Unified indexing, collections and migration remain open. |
| Privacy and recovery | Service controls, existing ZIP and bookmark exports, Safe Mode, redacted startup timing and attribution. | Device recovery and backups. Selective unified restoration remains open. |

See the [2.0 validation record](docs/YTNEXT_2_0_VALIDATION.md) for the exact evidence level.

Statuses describe source at the YTKACE v1.2.0 baseline unless a YTNext milestone is named. “Implemented but unverified” means the code path exists and needs end-to-end verification. “Requires authorization or licensing review” takes precedence over implementation status. The [baseline inventory](docs/audit/baseline-inventory.json) lists the individual files and startup entries behind these groups.

| Area | Actual baseline behavior | Status |
| --- | --- | --- |
| Settings | Custom and host settings surfaces, settings search, tab and button layout editors, reset and legacy preference keys | Implemented but unverified |
| Global enable control | Startup sets master preference to true and the effective getter always returns true | Known defective |
| Interface | OLED, launch animation option, progress style, custom buttons, native share, link cleaning, haptics, navigation and comment controls | Implemented but unverified |
| Liquid Glass and Duo | Tab, top bar, player and sheets styling, fold-layout and status-bar controls, private runtime dependencies | Implemented but unverified |
| Playback preferences | Speed presets and gestures, loop, quality controls, sleep timer, end time and orientation | Implemented but unverified |
| Captions | Preferred language, caption export/cue parser and AirPlay-specific settings | Implemented but unverified |
| Background, queue, PiP | Includes features described upstream in a subscription context. Availability must be checked per path and approved host. | Requires authorization or licensing review |
| Ads, playback flags, alternate streaming | Ads and promos, age gate and playback flag overrides, inherited clients and stream processing | Requires authorization or licensing review |
| Local library | Files import, media players, queues, resume behavior, artwork, sorting and sharing | Implemented but unverified |
| Restore | Custom ZIP and plist paths, broad defaults writes and partial-failure exposure | Known defective |
| Media conversion | MP4 muxing and video conversion paths. No supported MP3 conversion. FFmpeg distribution requires review. | Partially implemented |
| Download acquisition | Host stream-resolution and direct requests, playlists and feed; local file import is a distinct path | Requires authorization or licensing review |
| SponsorBlock | Segment cache, categories, alerts and submission UI. Requests send full video IDs. | Requires authorization or licensing review |
| DeArrow, AiSList, Return Dislike | Replacement branding, shared channel lists and reporting, vote fetch and optional vote submission | Requires authorization or licensing review |
| Feed and Shorts | Visibility controls for classes of content, session limit, pause-card and startup controls. Arbitrary title and channel rules are absent. | Partially implemented |
| Casting and audio routes | Private Cast permission and route hooks, AirPlay caption variants, sideload entitlement dependencies | Requires authorization or licensing review |
| Safari extension | Can redirect YouTube page URLs to the host app if authorized and enabled by the user. No verification with Safari in this pass. | Implemented but unverified |
| Profiles, intelligence, accessibility dashboard | Profile-like legacy preference names are unrelated to viewing profiles. Transcript export exists. No AI Studio or recovery dashboard. | Missing |
| Tooling | Five baseline synthetic Python tests and source provenance check passed | Fully implemented |
| Older host references | Historical docs cite host 21.26.4. This version is not the release comparison baseline. | Deprecated |
| Cross-platform runtime | No Android target, and no full simulator host target | Unsupported |

On the YTNext development branch, safe mode and its recovery screen are implemented but unverified on iOS. The portable startup state transitions pass their fixture. Initial settings branding, onboarding, and tab presentation are implemented but unverified on iOS. Backup namespace validation and per-file replacement are implemented but unverified with an actual media library.
