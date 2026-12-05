# Development status

## YTNext 2.0 preview

Active development is on `feature/ytnext-2.0`, starting at `c526367` from `develop`. The checksum-matched private RC1 artifact and the known-good Beta 5 evidence remain the starting point. See the [2.0 completion matrix](docs/YTNEXT_2_0_FEATURE_MATRIX.md), [integration audit](docs/YTNEXT_2_0_INTEGRATION_AUDIT.md), [2.0 progress ledger](docs/YTNEXT_2_0_PROGRESS.md), [validation record](docs/YTNEXT_2_0_VALIDATION.md), and [performance baseline](PERFORMANCE_BASELINE.md). The continuation adds native Control Center navigation, unified library search and organization, selective Library Backup, channel starting rates, local playback controls and sleep timers, sidecar Subtitle Studio, Study Cards, caption evidence search and opt-in profile Home rules. The development branch still requires on-device acceptance against the pinned RC1 host. The sections below preserve 1.0 history.

Last reviewed December 2, 2026. Current foundation work starts from `2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4`. The fork's default branch matched upstream `v1.2.0` at intake. The first private device beta passed the owner’s initial acceptance checks. Public release approval remains open.

| Evidence | Result |
| --- | --- |
| Baseline source tree and issue metadata | Indexed. See [CODE_AUDIT.md](CODE_AUDIT.md). |
| Baseline Python tests | Five passed |
| Baseline source provenance and shell syntax | Passed |
| Native source and links | [Run 46999072746](https://github.com/Alzm10/YTNext/actions/runs/46999072746) passed on candidate `e0719b0`. Pinned Xcode 26.5 compiled 109 baseline and 113 candidate units, linked the arm64 dylib and Safari extension, and passed the candidate Theos check and seven native fixture groups on Intel. Theos emits an obsolete linker flag warning. |
| Beta 1 physical device | Owner-reported 9/9 passed on iPhone 17 Pro Max with iOS 27.2.1. See the [exact artifact and build record](docs/BETA_1_VALIDATION.md). |
| Broader device coverage, simulator and performance measurements | Pending |

The [backlog](docs/BACKLOG.md) identifies acceptance criteria and dependencies. The active risks are authorization and licensing for inherited features, reliable native validation, privacy on startup, and file and settings restore safety.

Launch recovery, initial interface branding and backup namespace checks are implemented on `develop`. The portable startup-state fixture passes. The Apple Foundation backup-settings fixture passed on the Intel runner. Recovery has a UIKit fallback when both settings hooks are unavailable. The first device pass covers the checks recorded in the Beta 1 validation record. Stored ZIP and ZIP64 preflight, bounded extraction and CRC verification are implemented. The expanded archive metadata fixture passed on macOS. Restart-based whole-library exchange and journaled settings recovery passed the owned macOS transaction fixtures in [run 46984543648](https://github.com/Alzm10/YTNext/actions/runs/46984543648). Device verification remains open.

The source-only workflow now includes deterministic component hashes, a source SBOM, checksums, a changelog helper, a redacted secret scan, an FFmpeg advisory query and scoped Apple Clang analysis. A version-level advisory match is a review candidate. Binary dependency release approval and source/relink requirements remain open.

GitHub's portable and supply-chain jobs completed successfully on the supply-chain revision. That run executed the tracked-source secret scan and FFmpeg advisory query. The Intel runner completed source compilation where earlier Apple Silicon runs remained unassigned. Both revisions compiled and linked under Xcode 26.5 on Intel in [run 46982353073](https://github.com/Alzm10/YTNext/actions/runs/46982353073). The initial transaction fixture exposed a macOS temporary-directory path alias. The corrected fixture passed on Intel. An isolated Theos Makefile check pins Theos and its recursive submodules, uses the native SDK and inspects the output. The pinned Theos check passed on Intel in [run 46984815268](https://github.com/Alzm10/YTNext/actions/runs/46984815268). The [initial Apple Silicon run](https://github.com/Alzm10/YTNext/actions/runs/46986028912) passed direct Xcode compilation and linking and surfaced the same diagnostics format error in Theos. The [post-fix Apple Silicon candidate retry](https://github.com/Alzm10/YTNext/actions/runs/46987441658/job/143881684731) compiled and linked 113 units and passed the pinned Theos build on arm64 macOS. The baseline had passed direct Apple SDK linking in the earlier Apple Silicon run. Its latest retry is still queued. Simulator and physical-device verification remain open.

The runtime registry manages the settings recovery entry, haptics and OLED appearance hooks. It records safe-mode, preference, dependency, conflict, compatibility and initialization results. The owned Objective-C ABI and dependency fixtures passed on Intel. Other inherited startup installers keep their existing paths and are outside this registry's coverage.

The linked FFmpeg archive inventory now identifies in-scope MOV/codec advisories and disabled components. The signed 8.1.4 candidate rebuilt with matching configure scope and linked in [run 46998413852](https://github.com/Alzm10/YTNext/actions/runs/46998413852). The release tag contains two in-scope backports. The vendored archives are still 8.1.2. Remaining advisory and media evidence is tracked in the [FFmpeg review](docs/FFMPEG_REVIEW.md). Corresponding source, static relinking and host/asset rights remain release gates.

System Health is accessible from both settings entry points and the safe-mode fallback. The screen displays versions, startup state, managed module statuses, storage and privacy choices. Redacted export and a restart-based haptics module switch are implemented. Theos caught a missing startup report format argument. The argument is corrected, and direct Apple SDK checks now treat format warnings as errors.

The [owner device checklist](docs/DEVICE_TESTING.md) is ready for an approved candidate and host.

The backup checksum helper now verifies the bytes copied during both export and restore. Owned fixtures for damaged payload bytes and write errors passed in run 46988098785.

The first independent product model provides versioned viewing profiles and a deterministic local filter preview. Portable C++ tests pass for channel and title decisions. The Apple Foundation serialization and preview fixture also passed in run 46988098785. Host feed integration is gated by compatibility testing.

YTNext has an original settings mark, a consistent development version, UIKit onboarding, and a shared About and Updates page with upstream credit and links. The implementation passed native source validation. Device appearance and accessibility checks are pending.

Both settings paths share the dashboard routes for Player Studio, appearance, navigation, privacy, backup and the media library. Search includes page names and multiword queries. Device UI verification remains open.

A local timestamp bookmark store supports notes, search, atomic updates and a metadata-free summary. Its Foundation fixture passed concurrent saves, edits, and preservation of a damaged store in run 46988098785. The model has no host UI route while host compatibility is pending.

The latest portable and supply-chain checks passed, including five Python cases, the C startup and C++ rules fixtures, the 16 localization tables, the 22 required English strings, three vendored dependency locks and the tracked-source secret scan. Physical-device acceptance, host verification of the named upstream issues, broader registry coverage, and AI provider and consent wiring remain open. Settings favorites and recent-change shortcuts are implemented. The [settings organization Foundation fixture and native build](https://github.com/Alzm10/YTNext/actions/runs/46998204444) passed. Device validation remains open.

The independent transcript-processing model prepares a bounded selected-text payload and binds remote access to a single-use consent receipt for that request and provider endpoint. The native owned fixture passed in [run 46998692798](https://github.com/Alzm10/YTNext/actions/runs/46998692798). The [Keychain design](docs/TRANSCRIPT_PROCESSING.md) is in place. App UI, providers and device validation remain open.

OLED now registers as an optional startup module. Its installer checks each hook signature and reports the result in System Health. The individual OLED appearance choice retains its existing preference key. The Intel native build passed in run 46999072746. Verify host appearance and safe-mode behavior on device.

Beta 2 development follows the successful Beta 1 smoke test. Signed FFmpeg 8.1.4 includes the HEIF dimension fix, with the same backport present in the 8.1.2 upstream tag. The generated Linux media fixtures passed across MP4 import and remux, JPEG artwork, Matroska captions and AVIF demux. The expanded source-only qualification also requests a Theos build with the candidate archives. The checked-in dependency remains 8.1.2 pending device compatibility and rights review.

The [local beta packaging workflow](docs/LOCAL_BETA.md) validates an already integrated, Apple development-signed host and creates a private IPA. Synthetic metadata and provisioning tests passed on Linux. The macOS fixture passed on the corrected packager. The original SponsorBlock settings image with unclear provenance has been replaced by a system symbol. The owner has since installed the private Beta 1 IPA through SideStore.

The FFmpeg 8.1.4 corresponding-source generator passed archive and checksum inspection. The updated native qualification rebuilds and links from the unpacked source kit. Host-side relinking and development signing remain specific to the authorized host. The local IPA preflight checks the leaf signing certificate against the development profile.

[Run 47002852655](https://github.com/Alzm10/YTNext/actions/runs/47002852655) passed the generated media, pinned Xcode link and candidate Theos tests with 8.1.4. All seven existing native regression fixture groups passed. The new packaging fixture failed because codesign emitted a human-readable entitlement representation. The packager now requests the documented XML format. The [corrected source run](https://github.com/Alzm10/YTNext/actions/runs/47003710979) passed Xcode and Theos compilation and linking, the macOS packaging fixture and all seven existing native regression fixture groups. The [separate relink source job](https://github.com/Alzm10/YTNext/actions/runs/47003275046/job/143901438650) rebuilt FFmpeg 8.1.4 from the source archive, matched the compile options, compiled and linked 113 iOS translation units and passed Theos.

The first private host target is [YouTube for iOS 21.47.6](docs/LOCAL_BETA.md), as recorded in the YTKACE 1.2.0 baseline. The preflight verifies the original host marketing version and recorded build number, rejects deployment targets below iOS 17 and requires a beta bundle ID distinct from stock YouTube. The owner tested a private prelinked host on one device. Source fixtures and runtime results cannot establish publication rights.

The local beta now has separate compile, binary integration, Apple development signing and IPA packaging stages. The binary path uses a compatible, authorized arm64 app bundle and creates a separate app copy. The owned macOS fixture starts with an unlinked host binary. No public host-package release is approved.

SideStore export is now the default local IPA route for an authorized prelinked build. It stages a private copy, validates and updates the enhancement and supported extensions, and writes a versioned IPA plus SHA-256. Mac development pre-signing remains optional. The passing private artifact used the same prelinked layout with a separate ad hoc staging seal. See the Beta 1 record for the artifact-specific signing and build details.

Beta 2 local playback now observes the current player item’s duration in place of a recurring half-second retry. A delayed duration callback from an earlier item cannot update the current item’s lock-screen metadata. The portable suite, native compilation, Theos build and macOS observation fixture passed. The [Beta 2 build record](docs/BETA_2_VALIDATION.md) identifies the verified private IPA and the owner-reported 14/14 iPhone passes on iOS 27.2.1, including the local playback case for [upstream issue #216](KNOWN_ISSUES.md).

Beta 3 targets local playback work and resource lifetime. The [performance audit](docs/BETA_3_PERFORMANCE.md) records the selected fixes, the remaining investigation areas and the scope of the owned workload measurement. The [Beta 3 record](docs/BETA_3_VALIDATION.md) identifies the private IPA and passing native verification. The fixture measured one artwork read across 100 same-track refreshes. The owner subsequently reported 19/19 passes on iOS 27.2.1, including an in-place update and local playback regressions.

Beta 4 focuses on the [everyday viewing experience](docs/BETA_4_PRODUCT.md). It connects the existing local bookmark store to the video player, checks seek signatures, reduces work in settings search and speed overlays, and moves startup log reset onto its existing serial queue.

The [Beta 4 build record](docs/BETA_4_VALIDATION.md) identifies the private IPA, passing Xcode and Theos verification, owned seek and search fixtures, and the device checklist. The search fixture recorded one index build per 100 queries. The owner subsequently reported 24/24 passes on iOS 27.2.1, including an in-place update, settings search, and bookmark, chapter, speed and local playback regressions.

Beta 5 adds [Home Filters and the bookmark manager](docs/BETA_5_PRODUCT.md). The Home adapter processes verified standalone video cards on a current Home surface. Bookmark Backups is available through the existing settings dashboard and uses its own versioned JSON.

The [Beta 5 build record](docs/BETA_5_VALIDATION.md) identifies the verified private IPA, passing native and portable regressions, and the device checklist. The owner reported 29/29 passes, including the Beta 4 in-place update, bookmarks and Home Filters. The private rollback IPA passed SHA-256 and ZIP verification. Broader Home feed coverage and device measurements remain pending.

RC1 development combines interface accessibility updates, scoped Home filter exceptions, bookmark sorting, local caption search, playback rate guards and a budget for library artwork. See the [RC1 validation record](docs/RC1_VALIDATION.md) for build evidence and the device checklist.
