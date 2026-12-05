# YTNext 2.0 Ultimate Edition completion matrix

Scope comes from the owner's 2.0 completion specification and the [project ledger](YTNEXT_2_0_PROGRESS.md). The [legacy matrix](FEATURE_MATRIX.md) inventories inherited controls. It is separate evidence for the baseline and does not establish authorization, compatibility or release readiness.

**Source** means a matching source or owned-fixture result is recorded. **Device pending** means an implementation exists and still needs iPhone evidence. **Open** means implementation or qualification is incomplete. **Blocked** identifies a required external input. **Unsupported** identifies a capability unavailable in the current signing or host architecture. A source test alone does not qualify hardware, third-party behavior or an installable IPA.

## Intelligence

| Requirement | Supported implementation | Evidence | Remaining work or gate |
| --- | --- | --- | --- |
| Concise and detailed summaries, takeaways | OpenAI's bounded, selected excerpt operations | Mock transport and response validation | Device pending. Owned-caption live results and perceived latency |
| Transcript questions and answers, key moments, suggested chapters | OpenAI with structured evidence and original cues | Native request and cue-reference fixtures | Device pending. Confirm actual result quality and verified seeks on the pinned host |
| Study notes, flashcards and practice quizzes | OpenAI outputs. Offline copyable excerpts, fill-in-the-blank cards and bookmark notes | Study and provider fixtures | Device pending. Verify learn and save flows. Offline tools cover cards and excerpt retrieval |
| Action items and translation | OpenAI operations with original source evidence | Mock request and response fixtures | Device pending. Review action-item grounding and language handling on owned inputs |
| Cross-transcript analysis | Pairwise offline phrase comparison and corpus-wide literal search across saved transcripts and saved insight source cues | Pairwise and corpus search fixture cases | Open. Generated analysis across two or more transcript documents |
| Saved insights and knowledge collections | Saved Study persists model text with source cues. Bookmark notes support collections, tags and favorites | Saved Study and catalog fixtures | Open. Saved Study records cannot yet join the same collections as bookmarks |
| Task selection and transcript availability | Task picker from an open transcript and bounded excerpt navigation | Source and request fixtures | Device pending. Empty and inaccessible transcript states |
| Progress, cancellation, timeout and retry | Single active request, cancellable UI, deadline, 429 cooldown and VoiceOver status | Owned transport failure and concurrency fixtures | Device pending. Verify cancellation, announcements and foreground transitions |
| Request preview, consent, limits and cost disclosure | One-time consent, bounded payload and result, configurable per-process attempt budget, billing notice | Native mock validates consent enforcement and budget | Device pending. Review actual billing only with explicit authorization |
| Credential handling, injection resistance and references | Secure field, memory-only credential, ephemeral endpoint-only transport, no model tools, mapped evidence | Native mock and transport checks | Device pending. Semantic review on misleading owned transcripts. Deployed credential distribution remains an authorization review |
| Copy, save and verified timestamps | Result sections and original transcript rows are accessible to copy and save. Live seek requires matching player and media | Source and seek fixtures | Device pending. Rapid item changes, VoiceOver and missing player |
| Prefer Apple on-device model and show availability | Isolated public Foundation Models bridge. Full local integration preserved at `ba2dc40` | Isolated bridge compiled and linked | Blocked. Prior review rejected changed files with inherited controls. Full native integration and compatible Apple Intelligence hardware/model state required |
| Additional providers | OpenAI is the enabled remote provider | Existing production path exercised via mock | Open. Gemini and Anthropic require complete privacy, credentials, limits, grounding and mock parity. No provider controls are exposed |

## Player, Audio, Gesture and Subtitle Studios

| Requirement | Supported implementation | Evidence | Remaining work or gate |
| --- | --- | --- | --- |
| Shared playback and audio/video/mini-player consistency | Local audio and video use one AVPlayer session plus local mini-player | Native local fixture, source validation | Device pending. Open for a shared coordinator across host and local sessions |
| Host playback capability checks | Typed selector and item identity guards for supported speed, captions, seek and timeline operations | Owned runtime fixtures | Device pending. Host interfaces require target inspection before extending |
| Remote commands, Now Playing and stale callbacks | Item/session validation for seeks and skips, per-item duration observer, artwork caching | Portable and native owned fixtures | Device pending. Lock Screen and Control Center during item switches, audio and video routing |
| Per-channel playback preferences | Verified host channel starting speed. Explicit Shorts speed, channel, profile, global precedence | Owned channel and timeline fixtures | Open. Channel caption, autoplay and other per-channel overrides |
| Resume position, Continue Watching | Local resume records and catalog scope. Audio and video share resume behavior | Catalog and source fixtures | Device pending. Open for host resume and finished-item handling beyond current scope |
| Playback layouts | Existing overlay controls and local audio/video players | Historical source validation | Open. New configurable local layout and adaptive full/mini arrangement |
| Precision scrubbing and chapter controls | Item-aware scrubbing, local A–B, chapter metadata/picker, compatible paused stepping | Native local loop and chapter fixtures | Device pending. Short clips, alternate tracks, changed item and rotated layout |
| Sleep timer | Shared local countdown and end-of-track or chapter modes. Compatible host countdown/end of video | Native and portable fixtures | Device pending. Background suspend, interruptions, chapter boundaries and cancellation |
| Interruptions, route changes and recovery | Local interruption handling, item-aware session, route display and pause on output loss | Baseline qualification and source review of revised handling | Device pending. Output unplug/disconnect, recovery, Bluetooth, AirPlay and coexistence with host |
| Dedicated Audio Studio | Native current output status, system AirPlay picker, library link, processing controls and reset | Route UI passed baseline qualification. DSP passed owned portable fixtures. | Apple compile/link and device acceptance pending for the processing controls and routes |
| Normalization, equivalent gain, EQ and speech enhancement | Opt-in AVPlayer tap for supported local single-track files. Bounded adaptive RMS gain, five EQ presets, three editable bands, speech EQ, linked sample-peak protection, bypass and reset | Owned tone and impulse fixtures, ordinary and sanitized | Apple compile/link and device playback, stability and energy pending. ReplayGain tags, album normalization, true-peak limiting and remote playback processing are outside this implementation |
| Audio transitions | Optional 12 ms fade-in from decoded audio stream start. Existing queue and player | Owned fade and reset fixture | Apple compile/link and device acceptance pending. Crossfade requires simultaneous decoded items and is unsupported by the current single-item player |
| Gesture tap, hold, seek and swipe sensitivity | Local double and optional triple tap, long press, directional seek, sensitivity and reset | Native settings fixture | Device pending. Local recognizer correction `7d96e76` remains blocked by prior review of the changed player file |
| Pinch, edge and gesture conflicts | Legacy host controls exist. Local triple tap takes precedence over double tap | Source and local preference fixture | Open. Unified conflict detection, preview, per-profile bindings and qualified pinch/edge support |
| Accessible gesture alternatives | Standard playback controls provide direct actions | Source | Device pending. Confirm alternatives for every supported assignment and VoiceOver focus |
| Subtitle fonts, size, foreground, background opacity and position | Live preview and local SRT/VTT sidecar settings | Owned parser and style fixtures | Device pending. Cover portrait, landscape, mini-player and Dynamic Type |
| Subtitle background colors, presets and profile overrides | Existing global sidecar style | Native baseline fixture | Open. Separate background color, named presets and profile-specific style |
| Embedded and host captions | Supported host track/language controls and local sidecar presentation | Source and capabilities fixtures | Open. Equivalent styling for embedded and host captions requires a qualified render path |

## Profiles and Content Control

| Requirement | Supported implementation | Evidence | Remaining work or gate |
| --- | --- | --- | --- |
| Nine profiles, creation, duplication, edits and favorites | Built-in and custom profiles with editable playback and content fields | Native serialization and store fixtures | Device pending. Editing and favorites across restart |
| Temporary activation and transactional restoration | Time-limited selection restores the previous global choice through the existing profile state | Owned profile fixtures | Device pending. Expiry, restart, profile removal and concurrent switching |
| Playback, captions and content precedence | Profile speed, caption choice, autoplay and opt-in Home rules resolve through existing use sites | Owned profile, Home renderer and channel fixtures | Device pending. Broader gestures, appearance, channel and sleep override precedence is open |
| Profile import, export and preview | Versioned JSON for profiles. Built-ins may be duplicated | Serialization and store fixtures | Device pending. Files permissions, duplicate identity and rejected input |
| Session limits, scheduling and reset | Temporary activation and built-in defaults | Native fixtures for temporary activation | Open. Scheduled profiles, independent session limits, per-profile sleep preferences and bulk reset |
| Channel inclusion/exclusion and exceptions | Global block and exceptions plus custom-profile allow and block lists | Owned Home and profile fixtures | Device pending. Unknown channel passes exclusive allowlist enforcement |
| Keyword, duration and profile rules | Case-insensitive and optional whole-word title phrases, range rules and opt-in profile rules | Owned policy and renderer fixtures | Device pending. Confirm recognized cards and unsupported mixed sections |
| Rule priority, explanation, reveal and statistics | Fixed precedence, sample-item previews, process-local reveal/mute, and last hidden count | Owned policy fixtures | Device pending. Open for editable priorities and longer-term local counts |
| Rule import and export | Versioned global rule file, bounded reader and confirmed replacement. Preserves activation, profile choice and temporary state | Owned archive and validation cases | Device pending. Valid files, malformed files and stale replacement confirmation |
| Channel groups and additional surfaces | Profile allowlists provide a restricted grouped experience. Adapter targets verified standalone Home cards | Owned renderer fixture | Open. Named reusable groups and broader surfaces need separate compatibility checks. Server-side recommendations are outside the architecture |

## Personal Library and backup

| Requirement | Supported implementation | Evidence | Remaining work or gate |
| --- | --- | --- | --- |
| Bookmarks, notes, collections, tags and favorites | Existing bookmark and catalog stores with bulk collection assignment | Native storage and catalog tests | Device pending. Upgrade preservation, edit and export |
| Smart collections, recent items and sorting | Favorites, Continue Watching, saved-media and Unfiled scopes. Recently Modified Media uses local file dates. Library sort supports title, modification date, size and watch progress. Saved Study type filter | Catalog and library fixtures | Open. User-defined smart rules and recent viewing activity |
| History, retention, clear history and favorite channels | Continue Watching uses local resume records | Existing resume fixtures | Open. Opt-in viewing-event store, expiry and clear controls, favorite-channel catalog |
| Universal search and cross-transcript evidence | Library, settings, study and caption search. Grouped literal matches keep original text and timestamp | Owned library, search and evidence fixtures | Device pending. Verify cancellation, grouping, copy and accessibility |
| Metadata editing, duplicate handling and identity | Note and Saved Study title editing, bounded catalog IDs and deduplication during saves and restore | Native catalog and restore tests | Open. Broader media identity, file rename and orphan reconciliation. `38a222f` remains blocked by prior review |
| Storage management and database strategy | Local data stores and cached media controls. No database migration | Repeated 10,000-record equivalence/rollback experiment | Open. Per-store budget and orphan handling. Indexed prototype showed slower warm p95 in the owned workload |
| Data export and deletion | Bookmark JSON, Library Backup, media/settings ZIP and local Saved Study deletion | Native store and recovery fixtures | Device pending. Broader unified deletion, exports and verification across stores |
| Backup data coverage | Selective bookmarks, notes, organization and optional Saved Study. Separate legacy settings/media ZIP | Backup fixtures | Open. One manifest and restore transaction across settings, profiles, appearance, gestures, rules, history, metadata and optional media |
| Integrity, preview, conflict policy and selective restore | Versioned Library Backup, checksum verification, count/duplicate preview and local-record precedence | Native archive and stale-preview fixtures | Device pending. Low storage, remote Files failures and multiple backup versions |
| Transaction and interrupted recovery | Recoverable Library Backup journal and retry. Separate settings/media exchange | Native owned injected-failure and restart-path fixtures | Device pending. Real termination and storage pressure. Cross-store unification remains open |
| Authenticated backup encryption | Optional protected Library Backup via Apple APIs and RFC 7518. Bounded file, password and KDF. Existing plain archive remains supported | Owned reference vector, randomization, wrong password, tamper and size cases | Device pending. Files handoff, restore, VoiceOver and cryptography release review. Legacy settings/media ZIP remains separate |
| Exclusion of credentials, tokens and signing data | Library archive contains explicit store payloads and the enhancement preference namespace remains the legacy settings boundary | Source, supply-chain and backup fixtures | Device pending. Re-audit the final unified manifest after implementing it |

## Interface, System Health, privacy and Apple integrations

| Requirement | Supported implementation | Evidence | Remaining work or gate |
| --- | --- | --- | --- |
| Onboarding, Control Center and product navigation | Existing native onboarding and Control Center. Grouped Watch, Library, personalization and support routes | Apple SDK and navigation source checks | Device pending. One-handed use, onboarding, search, large text and narrow layout |
| Player, Audio, Gesture and Subtitle Studios | Player routes to dedicated studios. Audio uses native output picker. Gesture and Subtitle have existing local controls | Apple SDK and owned preference fixtures | Device pending. Continue applying shared visual components across inherited player surfaces |
| Intelligence, Saved Study, Personal Library and Bookmark Manager | Native grouped lists and evidence readers with copy accessibility actions | Owned fixtures and source | Device pending. Focus, retry, loading and empty states. Bookmark Manager still uses existing presentation |
| Viewing Profiles, Content Control and Backup/Restore | Existing native lists with matching file workflows and limited shared UI styling | Native data and source checks | Device pending. Large text, Files handoff and preview. Full cross-screen polish remains open |
| Privacy Center, System Health, Performance, Search, What’s New and About | Native routes, disclosure, redacted report, inline settings search and startup timing | Source and owned registry/search fixtures | Device pending. Full visual pass on legacy paths, search, report and support pages |
| Appearance Studio | System, light, dark and OLED settings styles. Three presets, four accents, density, title style, native preview and versioned theme Files interchange | Theme round-trip and reject-invalid fixture | Device pending. Profile-specific appearance and new player-control customization remain open |
| Native Liquid Glass and older OS | Availability-guarded UIKit material in theme preview. Native grouped UI and Reduce Transparency fallback | Apple SDK/Theos | Device pending. iOS 17 and target iOS 27, dark/light, accessibility and large text |
| Essential, Advanced and Developer organization | Control Center mode controls route visibility, all modes searchable | Source and settings search fixtures | Open. Applying mode organization consistently to inherited pages |
| System diagnostics | Explicit managed module status, startup/module timings, capacity, privacy state and redacted export | Native runtime, startup and source fixtures | Device pending. Module coverage and use-time capability tests. Detailed cache/store sizing and backup integrity status remain open |
| Recovery tools | Safe Mode, selected restart-based module toggles, cache cleanup and Library Backup retry | Owned recovery and compatibility fixtures | Device pending. Expanded configuration recovery and user-visible storage integrity tools remain open |
| Privacy controls | Enhancement disclosures, existing external integration toggles, OpenAI consent/credential scope, Library Backup access, and Saved Study deletion | Owned study, consent and backup fixtures | Open. Dedicated history/retention and comprehensive data export/delete controls across stores |
| Apple Files and native sharing | Import/export pickers and system share sheets for existing supported records and media | Owned input fixtures | Device pending. Local and remote Files providers on iPhone |
| AirPlay, Bluetooth and Apple Watch controls | Native picker, audio route display and system Now Playing/remote commands | Apple SDK and source | Device pending. Actual output routes, paired Watch media controls and compatibility |
| iPad multitasking | Uses native containers with inherited host scene setup | Apple SDK | Device pending. Split View and resizing depend on the installed host and iPad |
| App Intents, Shortcuts and Siri | Host-signed app integration is missing its own registered intent metadata/targets | Reviewed Apple's integration requirements | Unsupported in current enhancement-only packaging. Use existing in-app and Files actions |
| Widgets and Live Activities | Signing and extension allowlist preserve the approved host's existing identities | Owned packaging and Apple API review | Unsupported in current packaging. Requires reviewed WidgetKit extension, app metadata and signed extension identity |
| iCloud synchronization | User can explicitly put exported files in iCloud Drive through Apple Files | Files pipeline | Unsupported for automatic sync. Requires approved iCloud capability and container entitlement for the actual signed App ID |

## Engineering, authorization and release

| Requirement | Current implementation or evidence | Remaining work or gate |
| --- | --- | --- |
| Startup, main-thread work, layouts and observer lifecycles | Startup signposts and managed timing. Offline caption search, bounded reads and archive crypto on worker queues. Audio route observation limited to its screen | Compare pinned RC1 and integrated 2.0 on device. Measure actual startup, layout, observer leaks and frame times |
| Timers, background activity, artwork and cache budgets | Shared local sleep scheduling, artwork-cache hard limits and item-scoped duration observer. Retained source fixtures | Measure steady-state CPU/wakeups and repeated track switching |
| Library search, memory, preferences and files | Bounded reads, cancellable searches, versioned stores and repeated owned dataset comparison | Ensure representative cold and warm on-device latency and memory. No storage migration warranted by current evidence |
| Duplicate network requests and audio CPU | OpenAI single-flight plus cooldown. Added Audio Studio uses system routes without DSP | Measure all service and audio processing overhead in the authorized build |
| Local checkpoint preservation | `ba2dc40`, `7d96e76`, `38a222f` and `d39e3d8` remain on named local refs. `568e594` pinned separately | First three remain unmerged following prior review. Later published documentation supersedes the ledger draft |
| Engineering audit and validation | Focused review of changed paths, new regression fixtures, portable/native source workflows and build manifests | Complete release-wide audit once remaining functionality is integrated. Device, signing and rights remain separate |
| Reproducible build, dependencies and SBOM | Pinned Xcode, SDK, Theos and FFmpeg 8.1.4 qualification, vendored dependency locks and source SBOM generator | An artifact using rebuilt 8.1.4 must carry its matching build inventory and corresponding source. Source inventory records tracked 8.1.2 |
| Final revision, installable RC1, checksum and rollback | Independent qualified checkpoint and verified private 1.0 rollback are available. [Reproducible build and device gates](YTNEXT_2_0_CHECKPOINT.md) | Final integration, exact final five-job run, written authorization for exact host, vetted inherited modules, compatible Mac signing and SideStore identity. No 2.0 candidate device evidence |
| Final acceptance and release designation | [Checklist](YTNEXT_2_0_VALIDATION.md) and [upgrade/rollback test procedure](YTNEXT_2_0_CHECKPOINT.md) | All target-device outcomes are pending. RC1 promotion requires passing mandatory tests on the exact IPA |
