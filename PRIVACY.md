# Privacy

YTNext is a local-first project. It adds no mandatory account or developer telemetry. The host handles its own data separately. The table documents inherited source behavior. Availability can vary with preferences, host, installation and runtime guards.

| Integration | Inherited outbound data or local storage |
| --- | --- |
| SponsorBlock | Full video ID and categories for lookups. Submission and votes use a device-generated identifier and selected segment data or vote action. |
| DeArrow | Video ID for branding and video ID plus thumbnail timestamp for images. |
| AiSList | Downloads shared channel lists from GitHub. User reports can submit video URL and report fields. The report flow can query YouTube oEmbed. |
| Return YouTube Dislike | Full video ID for lookups. Optional votes send the vote and a random client identifier. |
| Host and media helpers | May send video or playlist identifiers, visitor/client context, rendition URLs, caption requests and artwork requests to host or content domains. Review permissions and retention before enabling these in a candidate. |
| Cast | Local network discovery can expose that the device is looking for Cast services. Local network access is controlled by iOS. |
| Local settings and library | Stores settings, imported/downloaded media, metadata and resume data in the host's sandbox. Exported backups can contain private viewing or file information. |
| Inherited logs | The download log can contain contextual metadata and is separate from the redacted System Health report. Treat old log exports as sensitive. |
| Safari extension | Reads the current supported page URL, keeps a bounded per-session list of recent redirects and opens supported links using the host's URL scheme. |

Service terms and attribution are listed in [Third-Party Notices](THIRD_PARTY_NOTICES.md). AI processing requires a separate preview and an explicit confirmation for each remote request.

System Health builds a shareable report on demand from a fixed set of fields. It includes versions, launch state, managed module outcomes, whether local capacity could be checked and selected privacy preference states. Precise free storage is displayed only in the local UI. The report omits account and viewing data, identifiers, private paths, raw logs and backup contents. Sharing requires the user to open the iOS share sheet. The launch-state record stays in app support and is excluded from backup. First-launch onboarding keeps Cast discovery off until the user requests it.

## 2.0 preview data

Study Excerpts, Study Cards and Find Caption Evidence process only the caption track the user is already browsing. These tools run locally and create no network request. The caption browser can still request the selected track from its existing host endpoint. An excerpt is stored only if the user saves it to Bookmark Manager. That note follows existing bookmark storage, deletion and JSON export. Selective Library Backup also includes the notes and organization data that the user chooses to export through Files. Treat an exported backup as private. Viewing profiles are local settings and can be exported on request. Privacy Center exposes existing SponsorBlock, DeArrow and Return YouTube Dislike controls and opens the local backup and redacted diagnostics screens. This data inventory covers the enhancement.


## Optional AI Intelligence

OpenAI receives the approved caption excerpt and task at its Responses endpoint. The app does not add account, viewing history or media identifiers to the JSON. The key is typed into a secure field for each send and held for that request. The transport disables cookies, caches, redirects and stored URL credentials. OpenAI's handling and billing policies apply to confirmed requests. [Processing and consent](docs/TRANSCRIPT_PROCESSING.md)


The separate Study Library stores explicitly saved caption tracks and AI insights with their source cues in a protected local file. Offline search keeps the source captions and timestamps distinct from generated text. Privacy Center can delete all Saved Study records after confirmation. Separately saved bookmark notes and previously exported copies remain available. Library Backup can optionally include saved captions and insights, and offers password protection for both archive variants. The passphrase is entered for export or import and is kept out of preferences, diagnostics and archives. Theme files contain appearance choices. Home rule files can contain private channel identifiers and phrases.

YTNext does not change the host application's own history, storage or data controls through these features.

## Local viewing history

Viewing History starts disabled and requires confirmation in Privacy Center. It records the latest play date for a file in an eligible local library folder after the player reports active playback. Stored keys use library-relative filenames. The history excludes host browsing, account information and other app activity. Keeping history for 7, 30, 90 or 365 days prunes older entries at the next history read or write. Users can stop recording, clear retained entries or export a separate document to Files. The protected iOS history directory is excluded from device backup. The current Library Backup and settings ZIP omit history and consent.

When the user selects multiple saved transcripts, each request includes excerpts from two to four chosen documents and the selected task. The preview associates each opaque request alias with the local source. Outbound document metadata excludes local titles, persistent document identifiers, media identifiers and cue timestamps. Validated citations restore these fields locally from the request snapshot. Saved multi-source insights retain the local document identity and title alongside the original quote and timestamp.
