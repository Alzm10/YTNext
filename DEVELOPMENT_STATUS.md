# Development status

Last reviewed December 2, 2026. Current foundation work starts from `2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4`. The fork's default branch matched upstream `v1.2.0` at intake. No YTNext release is approved.

| Evidence | Result |
| --- | --- |
| Baseline source tree and issue metadata | Indexed. See [CODE_AUDIT.md](CODE_AUDIT.md). |
| Baseline Python tests | Five passed |
| Baseline source provenance and shell syntax | Passed |
| Baseline native source compilation | `make all` stopped at missing Theos. Apple SDK and Xcode are unavailable locally. |
| Integration, simulator, physical device and performance | Pending |

The [backlog](docs/BACKLOG.md) identifies acceptance criteria and dependencies. The active risks are authorization and licensing for inherited features, reliable native validation, privacy on startup, and file and settings restore safety.

Launch recovery, initial interface branding and backup namespace checks are implemented on `develop`. The portable startup-state fixture passes. The native backup fixture compiles and executes only with Apple Foundation and awaits the macOS runner. The current recovery UI depends on at least one compatible host settings hook. No device behavior is verified. Existing archive parsing and whole-library transactional restore remain open.

The source-only workflow now includes deterministic component hashes, a source SBOM, checksums, a changelog helper, a redacted secret scan, an FFmpeg advisory query and scoped Apple Clang analysis. A version-level advisory match is a review candidate. Binary dependency release approval and source/relink requirements remain open.

GitHub's portable and supply-chain jobs completed successfully on the supply-chain revision. That run executed the tracked-source secret scan and FFmpeg advisory query. The macOS jobs for the baseline and candidate were still queued at the time of this update; an Intel runner using the same SDK was configured as another route. Native compilation, linking, simulator and physical-device verification remain open.
