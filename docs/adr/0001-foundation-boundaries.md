# ADR 0001 — Foundation scope and validation

Status: Accepted for development.

Keep Objective-C and Objective-C++ as the host-facing integration. Keep legacy defaults keys, package IDs and filesystem paths until migration and rollback can be verified. User-facing branding can move independently.

Use separate, portable validation for deterministic logic and a native fixture for Foundation/UIKit behavior. Compile only against the licensed Apple SDK for native verification. Source review cannot substitute for host or physical testing. Existing third-party services and host-specific hooks require documented authorization and privacy review before a release candidate includes them.
