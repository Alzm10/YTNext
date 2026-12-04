# Known issues

## 2.0 preview verification gaps

- Some private player interfaces and the descendant overlay can be unavailable while the host loads. Profile speed, end-of-video timer and excerpt seeks require compatibility checks before changing the player.
- Sleep timer countdowns catch up on resumption. Exact expiration behavior during iOS suspension and host playback behavior at the end of a video require a physical-device test.
- Study Excerpts, Study Cards and Find Caption Evidence use the selected caption track. Host caption availability and content quality vary.
- Local chapters require metadata recognized by AVFoundation in the current locale. Local frame stepping depends on the paused item's capabilities. Subtitle Studio applies to UTF-8 SRT or VTT sidecars up to 4 MiB and 20,000 cues.
- Local Gesture Studio makes triple tap and long press opt-in. Triple tap takes priority when both tap counts are assigned. Verify the delay, swipe conflicts and VoiceOver on device.
- The tracked FFmpeg 8.1.2 archives support source smoke builds. Release-equivalent work uses the qualified source rebuild and the open applicability review.
- Device follow-up includes [upstream #301](https://github.com/itzzace/ytkace/issues/301) on light-mode back navigation, [#305](https://github.com/itzzace/ytkace/issues/305) on fullscreen actions, and [#270](https://github.com/itzzace/ytkace/issues/270) on seek feedback.

All twelve named reports are open upstream in the audit snapshot. Source applicability below is distinct from observing the reported behavior on a device.

| Issue | Baseline source assessment | Reproduction to verify |
| --- | --- | --- |
| [#274](https://github.com/itzzace/ytkace/issues/274) Cast stalls | Plausible. Permission overrides and discovery are separate from route connection. AirPlay fixes do not establish Google Cast behavior. | Same receiver, network, owned media and permitted host. Compare successful route establishment after permission grant, denial and a retry. |
| [#283](https://github.com/itzzace/ytkace/issues/283) Player settings button | Reopened upstream. Gesture and overlay layout remain separate code paths. | Move the settings button to left, middle and right. Tap inside each visible button frame in portrait and landscape. |
| [#250](https://github.com/itzzace/ytkace/issues/250) Spatial Audio | Needs device and AirPods. Source alone cannot verify route capability or host-specific audio. | With the same AirPods and supported track, compare the stock host and local fixture playback route. |
| [#216](https://github.com/itzzace/ytkace/issues/216) Stale lock-screen metadata | Plausible. Local library and host queue publish metadata through different paths. Beta 2 replaces the local duration polling loop with AVFoundation observation scoped to the current item. | Advance A to B from a locked device. Assert artwork, title and elapsed time for B. [Beta 2 owner test passed](docs/BETA_2_VALIDATION.md) for local track transitions on iOS 27.2.1. |
| [#246](https://github.com/itzzace/ytkace/issues/246) iPad videos grid | Plausible. Source has layout overrides and phone/iPad presentation flags. | Compare channel Videos and Home in full screen, Split View and rotated layouts. |
| [#254](https://github.com/itzzace/ytkace/issues/254) Unlisted collaborative playlist | Host behavior uncertain. Playlist downloads do not exercise the host browsing surface. | Use an owned unlisted collaborative playlist. Compare stock host and enhancement scrolling to the last item. |
| [#252](https://github.com/itzzace/ytkace/issues/252) SponsorBlock privacy | Confirmed source gap. Segment lookup sends an entire video ID. | Use synthetic data and a test transport. Assert request, match selection and failure fallback. |
| [#245](https://github.com/itzzace/ytkace/issues/245) Channel/title rules | Confirmed missing. Third-party lists and renderer-category switches are not arbitrary local rules. | Test exact and partial title matches, canonical channel IDs, absent metadata and reveal. |
| [#227](https://github.com/itzzace/ytkace/issues/227) Chapter gestures | No configurable chapter navigation gesture identified. | Use a chaptered fixture. Test both directions, endpoints, VoiceOver and conflicts. |
| [#292](https://github.com/itzzace/ytkace/issues/292) Vertical fullscreen gesture | Existing orientation and fullscreen paths. Requested swipe behavior unverified. | Swipe up on a portrait clip, rotate, exit and repeat with gesture settings off. |
| [#242](https://github.com/itzzace/ytkace/issues/242) Continue Watching | Overlay visibility setting exists. Separate mini-player banner handling is unverified. | Compare banner and normal mini-player with an authorized account that exposes the banner. |
| [#270](https://github.com/itzzace/ytkace/issues/270) Seek timestamp | Source path has separate scrub and normal layouts. Exact alignment unverified. | Compare boundaries in LTR/RTL and at multiple text sizes. |

See the [upstream index](docs/audit/upstream-index.csv) for initial triage of the rest of the issue history and [audit findings](CODE_AUDIT.md) for development blockers.
