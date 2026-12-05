# Performance baseline

The comparison baseline is YTNext 1.0 RC1 source `65f8ecf`, built for YouTube for iOS 21.47.6. Use the same iPhone 17 Pro Max, iOS version, account state, release build configuration, library snapshot and workload on both revisions. The device should have comparable battery and thermal conditions. Log source and package digests privately when starting a measurement series.

| Metric | Workload and evidence to collect | Engineering target |
| --- | --- | --- |
| Cold and warm startup | Measure at least 15 launches per revision. Record median and p95 from process launch to comparable interactive state, then attribute enhancement startup and managed modules separately. | About 30% less enhancement startup overhead |
| Settings navigation | Repeat first open, warm reopen and representative searches. Capture time to first useful frame and main-thread work. | About 40% lower latency |
| Search | Use an owned 10,000-record library, the same corpus and queries, and cold/warm p95. Check result equality and cancellation. | Under 100 ms on the target iPhone |
| Memory | Measure peak resident memory on the same scrolling, library, media and caption workload. Record steady-state memory and cache state. | About 20% less enhancement-related peak |
| Energy and idle | Measure idle and foreground playback at the same screen brightness and network conditions. Record wakeups, CPU, thermal state and Energy Log samples through foreground and suspension. | About 15% less measurable enhancement energy overhead |

System Health exposes a monotonic startup work duration and per-managed-module initialization time. Instruments Points of Interest can show the `org.ytnext` `Startup` signpost named “Enhancement startup”. Its interval can include interrupted restore recovery when applicable. Compare these launches separately from ordinary starts. A lifecycle checkpoint is required to mark an ordinary launch complete.

Existing RC1 evidence includes owned fixtures for one artwork read per 100 same-item refreshes and one settings index build per 100 queries. Neither measures on-device UI or battery. The 2.0 timer avoids tick-count drift, and local study excerpts run on a serial queue with bounded work. Caption evidence ranking and bounded sidecar reads also run off the main thread. Audio and video share one local sleep scheduler and use existing UI playback refreshes to display remaining time. Device improvements against the targets remain unmeasured.

## Owned bookmark index experiment

Run `python3 Tools/benchmark_bookmark_search.py`. It generated 10,000 schema-1 bookmarks, verified a checksum-matched snapshot, imported a separate prototype, ran `PRAGMA integrity_check`, compared every record, forced a failed duplicate transaction, and verified the original checksum. Accented search, numeric strings, quoted text, short queries and misses returned identical results in both paths.

On Linux with SQLite 3.53.1, 150 warm queries per method measured 0.751 ms median and 4.845 ms p95 for the FTS5 trigram prototype, including the short-query fallback. A scan over the normalized in-memory fixture measured 0.715 ms median and 0.875 ms p95. These timings exclude iPhone hardware, UI work, first-open I/O and the current Objective-C search implementation. Retain schema-1 JSON until an Apple SDK fixture demonstrates equivalent matching and a measurable end-to-end benefit.

The continuation reproduced this owned experiment with SQLite 3.53.1, 10,000 records and 150 queries per method. Trigram median and p95 were 0.853 ms and 4.838 ms. The pre-normalized scan measured 0.657 ms and 0.793 ms. Search results matched, the duplicate transaction rolled back, and the original and snapshot verified. The 2.0 branch retains the existing store. These results describe the same synthetic workload on Linux.
