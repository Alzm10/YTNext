# Security

Report issues privately to the repository owner, preferably via GitHub's private vulnerability reporting when enabled. Include the affected source revision and impact. Use synthetic inputs and omit media identifiers, signed URLs, account data, signing material, and raw logs.

## Threat model

Untrusted inputs include imported media and backup files, host renderer objects, external JSON, DNS and service replies, and build dependencies. YTNext-specific trust boundaries include the host runtime, app-owned defaults and files, Apple permission prompts, external APIs and GitHub Actions. Private host interfaces are not stable contracts. Validate data and types before using them and gate optional integration failures independently from settings access.

The launch state and source-only tools contain no credentials. Review dependency provenance before restoring artifact distribution. Treat media parsers, arbitrary preference writes, incomplete restores, stale hook signatures and mutable CI code as high-risk areas.

See [the audit](CODE_AUDIT.md), [the privacy inventory](PRIVACY.md) and [release gates](RELEASE_PROCESS.md).

The 8.1.2 archive review identifies linked, potentially reachable local media components and disabled components. The [FFmpeg applicability review](docs/FFMPEG_REVIEW.md) records the evidence and open patch checks. Treat the linked media parser as an unresolved release blocker.

## 2.0 trust boundaries

- A profile import is treated as a bounded JSON record. Playback fields permit only speed, captions and autoplay with typed values. Imports allocate a new ID and require an explicit selection before use. An unsupported saved profile schema is preserved and playback falls back to the global preferences.
- Study excerpts are verbatim strings chosen from the selected caption track. Their original times must pass numeric and range checks. The text can be displayed or saved locally by user action. It receives no credentials or authority to invoke application behavior.
- The source workflow checks tracked paths and Mach-O headers for private packages, signing files and unexpected binaries. Four FFmpeg archives are permitted and covered by the component lock. The existing tracked-source secret and advisory checks continue.
- Storage and compatibility gates still include hardware playback and FFmpeg applicability, in-place SideStore identity and rollback, entitlement limits, and interrupted restore under low storage.


The OpenAI transport uses a fixed HTTPS endpoint, explicit consent bound to the request, size and time limits, zero redirect following and allowlisted structured result fields. Caption text is untrusted. Generated output has no tools or app privileges, and every displayed citation must map to an original cue. The owner-controlled development integration uses transient restricted credentials. [Processing and consent](docs/TRANSCRIPT_PROCESSING.md)

Joint library restore keeps a pre-write snapshot of the bookmark, organization and included Saved Study records. It verifies those snapshots before interrupted-operation rollback and gates new mutations while recovery is pending. Plain Library Backup archives use SHA-256 to detect corruption. Optional password-protected Library Backup authenticates and encrypts the existing archive with public Apple APIs. The versioned envelope, password cost, integrity checks and native vectors are documented in the [2.0 validation record](docs/YTNEXT_2_0_VALIDATION.md#password-protected-library-backup).
