# YTNext 1.0 Beta 2 build record

Beta 2 changes local media’s Now Playing duration updates. It observes the current player item and drops callbacks for replaced items. The update retains the YouTube 21.47.6 host and app identity used in the [Beta 1 device pass](BETA_1_VALIDATION.md).

| Item | Recorded value |
| --- | --- |
| Enhancement revision | `a08019b1deeb248515d8c56ac1b957488dc360ba` |
| Native CI | [Run 47032159020](https://github.com/Alzm10/YTNext/actions/runs/47032159020) passed Xcode 26.5 compilation and linking, the pinned Theos check, packaging fixtures, Foundation fixtures, the new duration observer fixture and static analysis |
| Private cross-build | Debian Clang and LLD 19.1.7, arm64 iPhoneOS, deployment 15.0, Mach-O SDK version 16.4. All 114 source units compiled, and the dylib and Safari extension linked |
| Linked dependencies | Vendored FFmpeg 8.1.2 and DuoKit, LLVM 19.1.7 compiler-rt OS version check |
| Enhancement UUID and SHA-256 | `4c4c4455-5555-3144-a1d3-e60f6b7bb111`, `23a53969842a941ebb639ae494aa582ddba97a79ddecb42e2036e87910bb29d9` |
| Staging | Private copy of Beta 1, retaining `org.ytnext.beta1`, iOS 17.0 host minimum, all six extensions and matching notices. rcodesign 0.29.0 resealed the archive ad hoc |
| Private IPA | `YTNext-1.0-Beta-2-YouTube-21.47.6.ipa`, 146,899,980 bytes |
| IPA SHA-256 | `73051926ce2d0c387c062279c56e14d7b56fa3a5c0b323ce21701ce4558bd4b1` |

Both private IPA checksums passed. The staged Beta 2 app passed checks of its archive integrity, Mach-O load commands and executable contents, per-page signature hashes, and bundle resource seals. The verified Safari extension build is separate from the IPA, which retains Beta 1’s six extensions. SideStore supplies final Apple signing at installation.

Repeat the nine Beta 1 checks after updating. For the changed behavior, import two owned tracks with distinct titles and artwork. Lock the screen, advance from A to B, and verify the title, artwork, elapsed time and scrubber. Switch tracks rapidly and stop while a duration is still loading. Keep the verified Beta 1 IPA and an external backup for [rollback](LOCAL_BETA.md#upgrade-and-rollback). Physical-device and performance results for Beta 2 are pending.
