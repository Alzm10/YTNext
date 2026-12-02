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
| Inherited logs | The download log can contain contextual metadata and is separate from any future redacted health report. Treat old log exports as sensitive. |
| Safari extension | Reads the current supported page URL, keeps a bounded per-session list of recent redirects and opens supported links using the host's URL scheme. |

Service terms and attribution are listed in [Third-Party Notices](THIRD_PARTY_NOTICES.md). Future AI providers must be opt-in, with clear disclosure and per-export consent, and API credentials in Keychain.

The YTNext launch report only includes the diagnostic schema, current and next safe-mode flags, the capped interrupted-startup count and local storage availability. It is shared only through the user-initiated share sheet. It excludes viewing history, content IDs, account data and app paths. The small launch-state record stays in app support and is marked for exclusion from backup. First-launch onboarding no longer initiates Cast discovery. The inherited casting path remains under review.
