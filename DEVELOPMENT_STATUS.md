# Development status

Last reviewed December 2, 2026. Current foundation work starts from `2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4`. The fork's default branch matched upstream `v1.2.0` at intake. No YTNext release is approved.

| Evidence | Result |
| --- | --- |
| Baseline source tree and issue metadata | Indexed. See [CODE_AUDIT.md](CODE_AUDIT.md). |
| Baseline Python tests | Five passed |
| Baseline source provenance and shell syntax | Passed |
| Native source and links | [Run 46988098785](https://github.com/Alzm10/YTNext/actions/runs/46988098785) passed on candidate `2c2855b`. Pinned Xcode 26.5 compiled 109 baseline and 113 candidate units, linked the arm64 dylib and Safari extension, and passed the candidate Theos check on Intel. Theos emits an obsolete linker flag warning. |
| Integration, simulator, physical device and performance | Pending |

The [backlog](docs/BACKLOG.md) identifies acceptance criteria and dependencies. The active risks are authorization and licensing for inherited features, reliable native validation, privacy on startup, and file and settings restore safety.

Launch recovery, initial interface branding and backup namespace checks are implemented on `develop`. The portable startup-state fixture passes. The Apple Foundation backup-settings fixture passed on the Intel runner. Recovery has a UIKit fallback when both settings hooks are unavailable. No device behavior is verified. Stored ZIP and ZIP64 preflight, bounded extraction and CRC verification are implemented. The expanded archive metadata fixture passed on macOS. Restart-based whole-library exchange and journaled settings recovery passed the owned macOS transaction fixtures in [run 46984543648](https://github.com/Alzm10/YTNext/actions/runs/46984543648). Device verification remains open.

The source-only workflow now includes deterministic component hashes, a source SBOM, checksums, a changelog helper, a redacted secret scan, an FFmpeg advisory query and scoped Apple Clang analysis. A version-level advisory match is a review candidate. Binary dependency release approval and source/relink requirements remain open.

GitHub's portable and supply-chain jobs completed successfully on the supply-chain revision. That run executed the tracked-source secret scan and FFmpeg advisory query. The Intel runner completed source compilation where earlier Apple Silicon runs remained unassigned. Both revisions compiled and linked under Xcode 26.5 on Intel in [run 46982353073](https://github.com/Alzm10/YTNext/actions/runs/46982353073). The initial transaction fixture exposed a macOS temporary-directory path alias. The corrected fixture passed on Intel. An isolated Theos Makefile check pins Theos and its recursive submodules, uses the native SDK and inspects the output. The pinned Theos check passed on Intel in [run 46984815268](https://github.com/Alzm10/YTNext/actions/runs/46984815268). The [initial Apple Silicon run](https://github.com/Alzm10/YTNext/actions/runs/46986028912) passed direct Xcode compilation and linking and surfaced the same diagnostics format error in Theos. The [post-fix Apple Silicon run](https://github.com/Alzm10/YTNext/actions/runs/46987441658) was cancelled and its native jobs were requeued. Simulator and physical-device verification remain open.

The runtime registry manages the settings recovery entry, haptics and OLED appearance hooks. It records safe-mode, preference, dependency, conflict, compatibility and initialization results. The owned Objective-C ABI and dependency fixtures passed on Intel. Other inherited startup installers keep their existing paths and are outside this registry's coverage.

The linked FFmpeg archive inventory now identifies in-scope MOV/codec advisories and disabled components. The 8.1.4 maintenance candidate source signature is verified. An opt-in native rebuild and link job checks the same FFmpeg configure scope in an isolated tree. Corresponding source, static relinking and host/asset rights remain release gates.

System Health is accessible from both settings entry points and the safe-mode fallback. The screen displays versions, startup state, managed module statuses, storage and privacy choices. Redacted export and a restart-based haptics module switch are implemented. Theos caught a missing startup report format argument. The argument is corrected, and direct Apple SDK checks now treat format warnings as errors.

The [owner device checklist](docs/DEVICE_TESTING.md) is ready for an approved candidate and host.

The backup checksum helper now verifies the bytes copied during both export and restore. Owned fixtures for damaged payload bytes and write errors passed in run 46988098785.

The first independent product model provides versioned viewing profiles and a deterministic local filter preview. Portable C++ tests pass for channel and title decisions. The Apple Foundation serialization and preview fixture also passed in run 46988098785. Host feed integration is gated by compatibility testing.

YTNext has an original settings mark, a consistent development version, UIKit onboarding, and a shared About and Updates page with upstream credit and links. The implementation passed native source validation. Device appearance and accessibility checks are pending.

Both settings paths share the dashboard routes for Player Studio, appearance, navigation, privacy, backup and the media library. Search includes page names and multiword queries. Device UI verification remains open.

A local timestamp bookmark store supports notes, search, atomic updates and a metadata-free summary. Its Foundation fixture passed concurrent saves, edits, and preservation of a damaged store in run 46988098785. The model has no host UI route while host compatibility is pending.

The latest portable and supply-chain checks passed, including five Python cases, the C startup and C++ rules fixtures, the 16 localization tables, the 19 required English strings, three vendored dependency locks and the tracked-source secret scan. Physical-device acceptance, host verification of the named upstream issues, broader registry coverage, and AI provider and consent wiring remain open. Settings favorites and recent-change shortcuts are implemented. The [settings organization Foundation fixture and native build](https://github.com/Alzm10/YTNext/actions/runs/46998204444) passed. Device validation remains open.

The independent transcript-processing model prepares a bounded selected-text payload and binds remote access to a single-use consent receipt for that request and provider endpoint. The native owned fixture and [Keychain design](docs/TRANSCRIPT_PROCESSING.md) are in place. App UI, providers and device validation remain open.

OLED now registers as an optional startup module. Its installer checks each hook signature and reports the result in System Health. The individual OLED appearance choice retains its existing preference key. Verify host appearance and safe-mode behavior on device.
