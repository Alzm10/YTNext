# Implementation backlog

| ID | Priority | Scope | Dependencies | Acceptance and test |
| --- | --- | --- | --- | --- |
| F-01 | P0 | Pin and audit the baseline | Upstream source | Inventory matches commit; named issues mapped and testing gaps recorded |
| F-02 | P0 | Source-only verification and workflow retirement | F-01, Apple SDK runner for native jobs | Intel baseline and candidate compilation passed. Verify strict Apple SDK linking and the Theos build. CI publishes source check results only |
| F-03 | P0 | Validate restored settings; make media restore transactional | Existing restore and import path | Stored ZIP preflight and bounded staging implemented. Complete whole-library swap, durable settings journal and interrupted recovery. Verify malformed archives, disk exhaustion and failed operations |
| F-04 | P0 | Clear upstream license, source/relinking and host authorization | Owner and component evidence | Per-component disposition and distribution evidence, then decide allowed package contents |
| F-05 | P1 | Minimal startup recovery and local diagnostics | F-01, native fixture required for completion | Two interrupted startups select safe mode; recovery controls stay reachable and ordinary exits stay ambiguous |
| F-06 | P1 | Branding and preference continuity | F-01 | Visible settings and identity update; old keys and library paths remain usable; test localization/search and VoiceOver |
| F-07 | P1 | Hook compatibility registry | F-02 | Validate ABI, dependencies, conflicts and idempotence using owned Objective-C fixtures |
| F-08 | P1 | Defer external activity and redact diagnostics | F-01, service-specific review | No onboarding discovery without a user action; review every raw export and consent path |
| F-09 | P1 | Complete source supply chain checks | F-02, F-04 | Authoritative dependency advisory databases, FFmpeg relink materials, SBOM validation, independent hash verification, changelog and provenance |
| F-10 | P1 | Device validation and launch performance | F-02, F-04, F-05 | Owner's device and approved host pass the checklist with recorded cold/warm launch and accessibility results |
| F-11 | P2 | Foundation settings and compatible iPad experience | F-07, F-10 | Diagnostics, privacy and recovery discoverable in both settings entry points |
| P-01 | P2 | Implement and verify player backlog | F-10 | Confirm upstream report before change; reproduce on authorized playback and owned media |
| P-02 | P2 | Build profiles, filters, library and intelligence milestones | F-10, P-01 | Implement and test against [ROADMAP.md](../ROADMAP.md) in focused changes |
