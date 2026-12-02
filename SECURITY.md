# Security

Report issues privately to the repository owner, preferably via GitHub's private vulnerability reporting when enabled. Include the affected source revision and impact. Use synthetic inputs and omit media identifiers, signed URLs, account data, signing material, and raw logs.

## Threat model

Untrusted inputs include imported media and backup files, host renderer objects, external JSON, DNS and service replies, and build dependencies. YTNext-specific trust boundaries include the host runtime, app-owned defaults and files, Apple permission prompts, external APIs and GitHub Actions. Private host interfaces are not stable contracts. Validate data and types before using them and gate optional integration failures independently from settings access.

The launch state and source-only tools contain no credentials. Review dependency provenance before restoring artifact distribution. Treat media parsers, arbitrary preference writes, incomplete restores, stale hook signatures and mutable CI code as high-risk areas.

See [the audit](CODE_AUDIT.md), [the privacy inventory](PRIVACY.md) and [release gates](RELEASE_PROCESS.md).
