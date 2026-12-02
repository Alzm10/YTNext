# Compatibility

| Environment | Source evidence | YTNext verification |
| --- | --- | --- |
| arm64 iOS 15.0+ | Deployment target of the inherited enhancement dylib | Native source build pending |
| YouTube 21.33.6 / iOS 16+ | Upstream documented comparison target | Pending, authorized host required |
| YouTube 21.47.6 / iOS 17+ | Upstream documented comparison target | Pending, authorized host required |
| iPhone 17 Pro Max / iOS 27.2.1 | Owner's first physical target | Physical device pending |
| iPad, landscape, foldable layout | Runtime and settings code exists | Physical device pending |
| iOS simulator | Native fixture tests are feasible. No supported simulator build of the proprietary host is supplied. | Pending |
| SideStore, AltStore | Apple signing lifetime, profile, entitlements and signed bundle determine behavior | Pending |
| LiveContainer | Container restrictions can change background execution, extensions, signing and host identity. | Pending |
| Cast, AirPlay, AirPods | Separate permissions and entitlements vary by installation, receiver and OS. | Pending |

No YTNext package has been certified for installation. Test with a legally usable host and authorized signing where applicable. Follow the signing tool's documented account, entitlement and expiration limits. Casting tests must include the denied-permission path and keep Apple authorization authoritative. Compare with the stock host before attributing a difference to the enhancement.
