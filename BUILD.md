# Development builds

Baseline: upstream tag `v1.2.0`, commit `2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4`. The enhancement's Makefile targets arm64 with minimum iOS 15.0. It links the checked-in FFmpeg 8.1.2 archives and uses the checked-in DuoKit source and iOS frameworks.

The first workspace baseline run of `make all` failed because Theos was unavailable. This Linux host also lacks Apple Xcode and a licensed iOS SDK. All five inherited Python tests and the provenance audit passed. This evidence does not establish native compilation or binary reproducibility.

Portable minimum tools are Python 3.11+, Bash, Git and a C compiler. Native verification requires Xcode with the iPhoneOS SDK on a Mac. Capture the exact Xcode build, SDK build, compiler version, source revision and hashes of native inputs. Reproducing identical packaged artifacts requires a separately pinned packaging environment and authorization review.

The inherited `control` continues to identify the baseline as 1.2.0. It is not a YTNext release version. Source-only verification does not access or embed a host app, invoke signing tools, or publish artifacts.

Run `bash Scripts/verify-source.sh` locally. On a Mac with pinned Xcode 26.5 build 17F42, run `DEVELOPER_DIR=/Applications/Xcode_26.5.app/Contents/Developer python3 Tools/compile_ios_sources.py`. The compile check produces temporary arm64 objects and reports the SDK build. It does not claim linking or bit-for-bit package reproducibility.

The new source-only workflow uses read-only permissions and pinned checkout v6. The inherited IPA, DEB and Pages jobs were removed from the development branch. Their original definitions remain in Git history for comparison.

`python3 Tools/supply_chain.py verify` checks the tracked vendored group hashes and notices. `python3 Tools/supply_chain.py sbom` generates a CycloneDX 1.6 source SBOM for the three vendored groups. `python3 Tools/supply_chain.py checksums PATH...` generates SHA-256 for explicitly named files. `bash Tools/changelog_since.sh BASE_REVISION` generates candidate changelog entries from the Git history. CI runs Gitleaks 8.30.1 with its published archive digest, reports FFmpeg CPE matches from NVD and runs Apple Clang static analysis on changed foundation modules. Dependency review still requires human verification of applicable configuration and distribution rights.

The FFmpeg source rebuild uses a SHA-256 pin for the fetched 8.1.2 tarball. An alternate FFmpeg version requires its own expected digest. The checked-in FFmpeg archives are independently covered by the vendored component lock.

The iOS jobs use the macOS 26 Intel runner with the same pinned Xcode 26.5 build and an explicit arm64 iPhoneOS target. They were moved from the arm64 runner queue after neither iOS job was assigned a runner during initial verification. Both environments use a native Apple SDK.
