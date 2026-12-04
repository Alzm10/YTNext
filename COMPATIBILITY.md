# Compatibility

## 2.0 preview target

The planned test target is YouTube for iOS 21.47.6 with SideStore bundle ID `org.ytnext.beta1`, host minimum iOS 17.0 and the six RC1 extensions. RC1 metadata is verified. The 2.0 branch has source and owned-fixture checks, with SideStore continuity, active player compatibility, VoiceOver, and coexistence pending on the target iPhone. The host-specific adapter checks only known interfaces and leaves incompatible content surfaces intact. See [2.0 validation](docs/YTNEXT_2_0_VALIDATION.md).

| Environment | Source evidence | YTNext verification |
| --- | --- | --- |
| arm64 iOS 15.0+ | Enhancement dylib deployment target | Source compile, link and pinned Theos checks passed. Host runtime coverage requires a device. |
| YouTube 21.33.6 / iOS 16+ | Upstream documented comparison target | Pending, authorized host required |
| YouTube 21.47.6 / iOS 17+ | Upstream documented comparison target | Pending, authorized host required |
| iPhone 17 Pro Max / iOS 27.2.1 | Owner's first physical target | Physical device pending |
| iPad, landscape, foldable layout | Runtime and settings code exists | Physical device pending |
| iOS simulator | Native fixture tests are feasible. No supported simulator build of the proprietary host is supplied. | Pending |
| SideStore, AltStore | Apple signing lifetime, profile, entitlements and signed bundle determine behavior | Pending |
| LiveContainer | Container restrictions can change background execution, extensions, signing and host identity. | Pending |
| Cast, AirPlay, AirPods | Separate permissions and entitlements vary by installation, receiver and OS. | Pending |

## Optional Apple capabilities

Foundation Models exposes a Swift system model on compatible OS releases. Runtime checks must cover device eligibility, Apple Intelligence being enabled and model readiness. The current Objective-C and Objective-C++ enhancement build has no qualified Swift model bridge. The caption study tools provide the local deterministic path today. [Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels/generating-content-and-performing-tasks-with-foundation-models)

Library Backup uses Apple's existing document picker and share sheet. Shipping App Shortcuts or Siri actions requires qualifying intent discovery and signing in a supported target. Widgets and Live Activities require qualifying an extension and its integration with the host. App Groups and iCloud require authorized capabilities and matching provisioning. These integrations have no verified SideStore path in this preview. [App Shortcuts](https://developer.apple.com/documentation/appintents/appshortcutsprovider) · [Widget extensions](https://developer.apple.com/documentation/WidgetKit/Creating-a-Widget-Extension) · [App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups) · [iCloud capabilities](https://developer.apple.com/documentation/xcode/configuring-icloud-services)

No YTNext package has been certified for installation. Test with a legally usable host and authorized signing where applicable. Follow the signing tool's documented account, entitlement and expiration limits. Casting tests must include the denied-permission path and keep Apple authorization authoritative. Compare with the stock host before attributing a difference to the enhancement.
