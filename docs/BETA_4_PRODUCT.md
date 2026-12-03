# Beta 4 viewing experience

## Changes

- Timestamp Bookmarks is opt-in in **YTNext Settings → Player Studio**. The button uses the existing customizable player layout. It captures the current timestamp, then offers a note, a list of positions for that video, jumping to a position, and deletion. Bookmark reads and writes run on a worker queue. Records stay in the app’s Application Support directory, with no lookup, export, or network request added by this feature.
- The tap-to-seek gesture and the existing Duo chapter control check the receiver and complete Objective-C method signature before invoking a seek. The bookmark path also checks that the same video is current and the timestamp is within its reported duration.
- Both settings search surfaces reuse an index within each search session and invalidate it when YTNext preferences change. The custom Settings screen ranks results once per query and reuses that result for grouped display. Existing Favorites, Recent Changes, and custom default and hold-speed preferences remain available.
- The two speed button images are drawn once when needed. Startup submits log reset to the same serial queue as subsequent log writes, allowing initialization to continue while file work runs. Manual reset retains synchronous behavior.

## Research and scope

NewPipe’s local organization is a reference for keeping user-saved state on device. The YTLitePlus speed and chapter controls helped identify overlapping features already available in YTNext. Its reported overlay-speed crash reinforces guarding runtime interfaces. SponsorBlock’s chapter navigation issue illustrates why the native timeline and added markers should remain independent. Beta 4 uses the native timeline for seeks and independently written UIKit and Foundation code. [NewPipe](https://github.com/TeamNewPipe/NewPipe) · [YTLitePlus controls](https://github.com/orgs/YTLitePlus/discussions/86) · [Overlay crash report](https://github.com/YTLitePlus/YTLitePlus/issues/712) · [Chapter navigation issue](https://github.com/ajayyy/SponsorBlock/issues/2055)

The current bookmark view is per video. Cross-video browsing, feed rule integration, expanded chapter gestures, and their host validation are separate roadmap items. Settings and media backups do not include the new bookmark store. Beta 3 rollback keeps the same app container when SideStore accepts an in-place reinstall. Deleting the app removes its container.
