# Feature matrix

## YTNext 2.0 Ultimate Edition

The [detailed 2.0 matrix](docs/YTNEXT_2_0_FEATURE_MATRIX.md) tracks current implementation and verification. The inventory below it describes the inherited v1.2.0 baseline.

| Capability | Current scope | Status and verification remaining |
| --- | --- | --- |
| Module management | Recovery, OLED, haptics, transcript, timestamp bookmarks and sleep timer. Next-launch overrides for optional modules. | Host launch, Safe Mode, isolation and wider installer coverage. |
| Ultimate Player | Local A–B repeat, precision scrubbing, editable local speed presets, audio interruption handling, embedded chapter navigation, paused frame stepping and shared local sleep timers with supported chapter boundaries. Host Player Studio adds identity-checked channel starting speeds and custom sleep countdowns. | On-device position, chapter, frame, audio route and channel-switch tests. Cross-player coordination remains open. See Audio Studio for local processing. |
| Audio Studio | System route picker and optional local audio leveling, EQ, speech clarity, sample-peak protection and smooth starts. | Portable DSP fixtures passed. Native compile/link and audio output acceptance remain pending. |
| Appearance Studio | System, light, dark and OLED preferences with theme presets, accent, density, title style and versioned import/export. | Full visual acceptance and per-profile preferences remain open. |
| Local Gesture Studio | Double tap, triple tap, long press, presets for seek intervals, swipe sensitivity, reset and explicit tap precedence. | Device gesture conflicts and accessibility. Host gestures, pinch, edge and per-profile bindings remain open. |
| Subtitle Studio | Sidecar subtitle size, typeface, text color, background opacity and position with a preview and reset. Caption reads are bounded and item-verified. | Sidecar rendering, accessibility and active-item transitions on device. Host and embedded-caption styling remain open. |
| Smart Viewing Profiles | Nine presets, editable and duplicable custom profiles, favorites, import/export, temporary sessions, playback overrides and opt-in Home rules. | Device tests of caption, autoplay, speed and Shorts precedence. Scheduling and profile-specific gestures and appearance remain open. |
| Content Control | Verified standalone Home adapter with previews, duration rules, profile-specific rules, exceptions, temporary topic muting and reveal, and Home rule import/export with replacement preview. | On-device renderer behavior, expiry and Home refresh. Channel groups and additional surfaces remain open. |
| Intelligence | Extractive Study Excerpts and deterministic Study Cards, literal caption evidence search, validated timestamp navigation, explicit note saving, and model-powered generation across 11 tasks using an explicitly approved caption excerpt, with a configurable OpenAI session request limit. | Offline tools and the consent-gated OpenAI path are implemented and verified with owned response and transport fixtures. Live provider and transcript UI acceptance are pending. The Apple model bridge is under separate compile and signing qualification. |
| Personal Library | Unified browsing and search across bookmarks, notes, media filenames, saved transcripts, AI insights and product destinations. Collections, tags, favorites and local Continue Watching use existing stores. Assign or clear a collection for selected bookmarks and local media together. The Unfiled smart view shows assets and bookmarks without a collection. Recently Modified Media and local file sorting use file and resume metadata. The saved-study reader separates model text from timestamped evidence and supports offline cue search, copy and comparison across two saved transcripts. | Device organization, accessibility and resume tests. Opt-in history and retention remain open. |
| Control Center | Native dashboard with Essential, Advanced and Developer modes, product navigation, and access to legacy settings. | Host gear and Safe Mode routing, VoiceOver, large text and iPad layouts on device. |
| Privacy, recovery and backup | Service controls, verified-format Library Backup with coordinated bookmark, organization and optional saved-study restore, conflict previews, bounded Files reads and recovery journal, optional authenticated Library Backup encryption, confirmed Saved Study deletion, existing ZIP and bookmark exports, Safe Mode and redacted startup diagnostics. | Apple Files operations, low storage and physical rollback tests. A unified settings, Library Backup and media transaction remains open. |

See the [2.0 validation record](docs/YTNEXT_2_0_VALIDATION.md) for the exact evidence level.

## Inherited v1.2.0 baseline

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
