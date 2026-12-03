# YTNext 1.0 Beta 5 build and acceptance

The [Beta 5 feature record](BETA_5_PRODUCT.md) covers opt-in Home filtering, the central bookmark manager, bookmark backups and the settings changes.

| Item | Recorded value |
| --- | --- |
| Enhancement revision | `79819d2053bf823dbdbb32a89b5cbc1ce9b7a620` |
| Source-only CI | [Run 47102020053](https://github.com/Alzm10/YTNext/actions/runs/47102020053) passed portable and supply-chain checks, Xcode compilation and linking, Theos, owned packaging and Foundation fixtures, and static analysis |
| Private build | Debian Clang and LLD 19.1.7, arm64 iPhoneOS, deployment target 15.0, Mach-O SDK version 16.4. All 123 translation units compiled and both targets linked |
| Linked dependencies | Vendored FFmpeg 8.1.2 and DuoKit, LLVM 19.1.7 compiler-rt OS version check |
| Enhancement UUID and SHA-256 | `4c4c4476-5555-3144-a144-47576d22d05e`, `39fff0df15207af22e8012626440dd9ef2a30b7ed029f313c18f22db3dcae0bf` |
| Staging | Verified Beta 4 base, host 21.47.6, `org.ytnext.beta1`, iOS 17.0 host minimum, six extensions and matching English resources. rcodesign 0.29.0 applied ad hoc staging seals. SideStore provides final Apple signing |
| IPA | `YTNext-1.0-Beta-5-YouTube-21.47.6.ipa`, 146,984,893 bytes |
| IPA SHA-256 | `cbd2a1342ac03c3710dbe6730220ebdcdc689541be50316b77a10dbcc590f841` |

Both private IPA checksums passed. Beta 5 passed archive integrity, application metadata, Mach-O signature seals and resource asset verification. Public CI contains only source and owned fixtures.

## Automated verification

The portable suite passed 20 Python tests and skipped two Apple-only cases locally. The macOS packaging step passed. C startup and C++ rules fixtures, the resource locale checks and vendored dependency checks passed. The native Home filter fixture measured four removed cards and five unchanged cards without mutating the source array. The bookmark fixture verified an atomic merge, skipped duplicates, rejected a symlink and conflicting IDs, and checked that rejected imports preserved the previous file bytes. These are correctness counts. No device timing, memory or power measurements were taken.

## iPhone acceptance checklist

1. Back up settings and media, then update Beta 4 in place through **SideStore → My Apps → +** using the same account. Check saved settings, Google sign-in, Home, video playback, relaunch, System Health and original YTKACE.
2. Open **YTNext Settings → Home and Content → Home Filters**. Pick a title phrase and a known channel ID from Home cards. Enable filters and refresh Home. Check both rule types, case-insensitive matches, whole-word versus substring matching, and the last-update count. Check that unsupported cards and other surfaces such as Search, Subscriptions and a channel page are preserved. Pause filters and refresh Home again.
3. In **Saved → Bookmarks**, check that Beta 4 bookmarks still appear. Search for a note, check video grouping, edit it, and relaunch. From the in-player list, check that seeking still works and that trying to save the same precise position again is rejected.
4. Export JSON with **Backup and Restore → Bookmark Backups**. Import it twice, then test a malformed JSON file and check that bookmarks stay intact. Check the import summary and the separate existing settings and media ZIP workflow.
5. Check both settings entry points, search, Favorites and Recent Changes, large text, VoiceOver, light and dark appearance, Player Studio speed, seek and chapter controls, and lock-screen local media playback.
6. Keep the [verified Beta 4 backup](BETA_4_VALIDATION.md) and follow the [rollback procedure](LOCAL_BETA.md#upgrade-and-rollback). For an app reinstall that removes the container, retain both the settings and media ZIP and the separate bookmark JSON.

## Owner-reported device results

All 29 acceptance checks passed on the owner’s iPhone. The five beta reports total 95 passes, including repeated regression checks. The source-only milestone `v1.0.0-beta.5` points to the enhancement revision above. The private rollback copy was preserved and its SHA-256 and ZIP integrity were independently rechecked.

1. SideStore updated Beta 4 in place.
2. YTNext launched without crashing.
3. The Google account remained signed in.
4. Previous settings were retained.
5. The YouTube home feed loaded.
6. YouTube video playback worked.
7. YTNext settings opened.
8. System Health opened.
9. Settings search worked.
10. Beta 4 bookmarks were retained.
11. Bookmark Manager opened.
12. Bookmarks were grouped by video.
13. Bookmark search worked.
14. Existing bookmark notes could be edited.
15. Duplicate bookmarks were prevented.
16. Bookmark JSON export worked.
17. Bookmark JSON import preserved existing entries.
18. Home Filters opened.
19. Channel blocking worked.
20. Title phrase filtering worked.
21. Whole-word matching worked.
22. Unrelated videos stayed visible.
23. The hidden-card count reflected the tested filter.
24. Pausing filters and refreshing restored hidden cards.
25. Filter rules persisted after relaunch.
26. Player controls and timestamp seeking still worked.
27. Local media and lock-screen controls still worked.
28. YTNext closed and relaunched.
29. The original YTKACE still worked.

Device performance measurements and broader Home renderer coverage remain pending.
