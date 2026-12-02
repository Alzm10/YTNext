# Implementation backlog

| ID | Priority | Scope | Dependencies | Acceptance and test |
| --- | --- | --- | --- | --- |
| F-01 | P0 | Pin and audit the baseline | Upstream source | Inventory matches commit; named issues mapped and testing gaps recorded |
| F-02 | P0 | Source-only verification and workflow retirement | F-01, Apple SDK runner for native jobs | Intel baseline and candidate compilation and strict Apple SDK linking passed. Pinned Theos build passed on Intel. Verify the Apple Silicon runner. CI publishes source check results only |
| F-03 | P0 | Validate restored settings; make media restore transactional | Existing restore and import path | ZIP metadata fixture passed. Native ZIP and transaction fixtures passed. Run owned payload CRC corruption and failed-write fixtures. Verify actual low storage and process termination on device |
| F-04 | P0 | Clear upstream license, source/relinking and host authorization | Owner and component evidence | 8.1.4 release signature verified and isolated build qualification scheduled. Verify exact FFmpeg fixes and complete static relinking, host and artwork rights before release |
| F-05 | P1 | Minimal startup recovery and local diagnostics | F-01, native fixture required for completion | Portable launch-state fixture passed. System Health, redacted export and recovery controls are wired. Verify on device |
| F-06 | P1 | Branding and preference continuity | F-01 | Original settings artwork, version, onboarding and About implemented. Validate existing preference continuity, translations, search and VoiceOver on device |
| F-07 | P1 | Hook compatibility registry | F-02 | Registry and ABI probes implemented for recovery settings and haptics. Owned fixtures passed. System Health displays managed results and a haptics control. Add broader authorized coverage |
| F-08 | P1 | Defer external activity and redact diagnostics | F-01, service-specific review | No onboarding discovery without a user action; review every raw export and consent path |
| F-09 | P1 | Complete source supply chain checks | F-02, F-04 | Authoritative dependency advisory databases, FFmpeg relink materials, SBOM validation, independent hash verification, changelog and provenance |
| F-10 | P1 | Device validation and launch performance | F-02, F-04, F-05 | Owner checklist is ready. Record approval, cold/warm launch, accessibility, restore interruption and supported device results. |
| F-11 | P2 | Foundation settings and compatible iPad experience | F-07, F-10 | Shared dashboard and multiword page search implemented. Verify discoverability, accessibility and iPad presentation. Add profile, filter and AI routes after product integration |
| P-01 | P2 | Implement and verify player backlog | F-10 | Confirm upstream report before change; reproduce on authorized playback and owned media |
| P-02 | P2 | Build profiles, filters, library and intelligence milestones | F-10, P-01 | Viewing profile and filter model implemented. Portable rule fixture passed. Foundation JSON fixtures passed. Keep host wiring gated by compatibility. Bookmark notes, search and atomic storage implemented with owned fixtures. Favorites and recent-change shortcuts are implemented. Verify their navigation, limit handling and VoiceOver on device. Continue intelligence work |
