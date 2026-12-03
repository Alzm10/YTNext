# YTNext 1.0 Beta 4 build and acceptance

Beta 4 adds opt-in video bookmarks, validates seek calls, and reduces work during settings search, speed-button rendering and startup logging. See the [feature and research notes](BETA_4_PRODUCT.md).

| Item | Recorded value |
| --- | --- |
| Source-only milestone tag | `v1.0.0-beta.4` |
| Enhancement revision | `b6c6dde67f3bcd2b55ac09ecb1ac6854f8169e10` |
| Source-only CI | [Run 47096921598](https://github.com/Alzm10/YTNext/actions/runs/47096921598) passed portable and supply-chain checks, Xcode compilation and linking, Theos, owned packaging and Foundation fixtures, and static analysis |
| Private build | Debian Clang and LLD 19.1.7, arm64 iPhoneOS, deployment target 15.0, Mach-O SDK version 16.4. All 119 translation units compiled and both targets linked |
| Linked dependencies | Vendored FFmpeg 8.1.2 and DuoKit, LLVM 19.1.7 compiler-rt OS version check |
| Enhancement UUID and SHA-256 | `4c4c4470-5555-3144-a183-29cd01f5ebe4`, `dd6069074161ab5fdff5c620053cbb0c5e7055fd3deaa039347f01a893f4eec5` |
| Staging | Verified Beta 3 base, host 21.47.6, `org.ytnext.beta1`, iOS 17.0 host minimum, six extensions and the matching English resources. rcodesign 0.29.0 applied ad hoc staging seals. SideStore provides final Apple signing |
| IPA | `YTNext-1.0-Beta-4-YouTube-21.47.6.ipa`, 146,927,996 bytes |
| IPA SHA-256 | `ab13e638bf6a967bbcaf0acac2c58a72f924b3eee782a518e2cf779d89df4a3b` |

The Beta 3 rollback and Beta 4 checksums passed. The Beta 4 archive passed ZIP integrity, metadata, executable, Mach-O signature seal, and resource checks. The package contains the bookmark storage implementation and updated English strings alongside the original host and six extensions.

## Automated results and measured work

The portable suite passed 20 Python tests and skipped two Apple-only cases locally. The macOS packaging step passed. The C startup state, C++ content rules, resource localization, provenance and vendored dependency checks passed. The existing Foundation regression fixtures and the new player timeline and settings search fixtures passed on macOS.

The search workload built its index once across 100 queries and verified explicit invalidation. The custom Settings controller now ranks once per query before rendering the grouped results. The previous controller performed the ranking twice per query. Device timing, memory and power were not measured.

## iPhone acceptance checklist

1. Export a settings and media backup. Import Beta 4 through **SideStore → My Apps → +** with the same account. Check in-place update, existing sign-in and settings, the home feed, playback, System Health, relaunch and coexistence with original YTKACE.
2. In **YTNext Settings → Player Studio**, enable **Timestamp Bookmarks**. On a seekable video, open the bookmark icon and save two different positions, with and without a note. Check that reopening the screen shows both. Jump to each position, delete one, then relaunch and verify the remaining entry.
3. Play a second video and verify the first video’s entries stay separate. Leave a bookmark sheet open while the host advances if practical. Verify a stale entry does not seek the newly playing video. In Button Layout, check the icon and try moving it to another supported position.
4. Check searches for `custom speed`, `timestamp bookmarks`, and a multiword gesture query from both YTNext settings paths. Check VoiceOver labels, Favorites and Recent Changes. Clear the search, then return from a preference page and search again.
5. Check the plus and minus speed buttons, default custom speed, tap-to-seek, and any existing Duo chapter controls your configuration exposes. Repeat local media seek and stop as a Beta 3 regression check.
6. For rollback, retain your external backup and use the [verified Beta 3 IPA](BETA_3_VALIDATION.md) and [rollback procedure](LOCAL_BETA.md#upgrade-and-rollback). Beta 4 bookmarks remain in the app container during a supported in-place rollback. The existing settings and media export does not include them.

## Owner-reported physical-device validation

The owner reported 24 passes on iPhone 17 Pro Max with iOS 27.2.1 on December 3, 2026.

| Check | Result |
| --- | --- |
| SideStore updated Beta 3 in place | Passed |
| YTNext launched without crashing | Passed |
| Google account stayed signed in | Passed |
| Previous settings were retained | Passed |
| YouTube home feed loaded | Passed |
| Video playback worked | Passed |
| YTNext settings opened | Passed |
| System Health opened | Passed |
| Settings search worked | Passed |
| Player Studio opened | Passed |
| Timestamp bookmarks could be enabled | Passed |
| Multiple timestamps could be saved | Passed |
| Bookmark notes could be saved | Passed |
| Selecting a bookmark sought to the correct timestamp | Passed |
| Different videos had separate bookmark lists | Passed |
| Bookmarks could be deleted | Passed |
| Bookmarks persisted after relaunch | Passed |
| Tap-to-seek worked | Passed |
| Chapter navigation worked | Passed |
| Playback speed controls worked | Passed |
| Local media playback worked | Passed |
| Lock-screen media controls worked | Passed |
| Closing and relaunching worked | Passed |
| Original YTKACE continued working | Passed |

The verified private IPA and checksum remain available for rollback. Device timing, memory and power remain unmeasured.
