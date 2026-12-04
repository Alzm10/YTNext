# Development builds

Baseline: upstream tag `v1.2.0`, commit `2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4`. The enhancement's Makefile targets arm64 with minimum iOS 15.0. It links the checked-in FFmpeg 8.1.2 archives and uses the checked-in DuoKit source and iOS frameworks.

The first workspace baseline run of `make all` failed because Theos was unavailable. This Linux host also lacks Apple Xcode and a licensed iOS SDK. All five inherited Python tests and the provenance audit passed. This evidence does not establish native compilation or binary reproducibility.

Portable minimum tools are Python 3.11+, Bash, Git and a C compiler. Native verification requires Xcode with the iPhoneOS SDK on a Mac. Capture the exact Xcode build, SDK build, compiler version, source revision and hashes of native inputs. Reproducing identical packaged artifacts requires a separately pinned packaging environment and authorization review.

The inherited `control` continues to identify the baseline as 1.2.0. It is not a YTNext release version. Source-only verification does not access or embed a host app, invoke signing tools, or publish artifacts.

Run `bash Scripts/verify-source.sh` locally. For the Apple SDK check, install full Xcode 26.5 (build `17F42`) from Apple Developer Downloads. Open Xcode once to finish first-launch setup, and install the iOS platform if Xcode prompts for it. Install Python 3.11 or later. The iPhoneOS SDK must report build `23F73`.

From a clean clone on macOS, run the candidate and baseline checks with the same toolchain:

```bash
git switch develop
git pull --ff-only
export DEVELOPER_DIR=/Applications/Xcode_26.5.app/Contents/Developer
python3 Tools/compile_ios_sources.py
baseline_dir="$(mktemp -d)"
git archive 2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4 | tar -xf - -C "$baseline_dir"
cp Tools/compile_ios_sources.py "$baseline_dir/Tools/"
python3 "$baseline_dir/Tools/compile_ios_sources.py"
```

The script builds temporary arm64 objects, links the dylib and Safari extension, and prints the Mach-O architecture, deployment platform and linked libraries. It uses the framework, system-library and static archive lists from each revision's Makefile. The check supplies CoreGraphics, CoreVideo and ImageIO when absent from the pinned baseline. The candidate declares those dependencies directly. The temporary products are discarded on exit. No dependency download or cache is required for the direct Xcode check. The Theos Makefile build runs separately on the candidate. On the same Mac, run `bash Scripts/verify-theos-build.sh`. It archives the checked-out commit into a temporary directory, fetches the pinned Theos commit and its recorded submodules, runs `make all` with the pinned SDK and signing disabled, verifies the arm64 output and discards it. Git access to Theos and its submodules is required. The native job avoids toolchain caches so a stale Xcode SDK or checkout cannot silently change inputs.

The new source-only workflow uses read-only permissions and pinned checkout v6. The inherited IPA, DEB and Pages jobs were removed from the development branch. Their original definitions remain in Git history for comparison.

`python3 Tools/supply_chain.py verify` checks the tracked vendored group hashes and notices. `python3 Tools/supply_chain.py sbom` generates a CycloneDX 1.6 source SBOM for the three vendored groups. `python3 Tools/supply_chain.py checksums PATH...` generates SHA-256 for explicitly named files. `bash Tools/changelog_since.sh BASE_REVISION` generates candidate changelog entries from the Git history. CI runs Gitleaks 8.30.1 with its published archive digest, reports FFmpeg CPE matches from NVD and runs Apple Clang static analysis on changed foundation modules. Dependency review still requires human verification of applicable configuration and distribution rights.

The FFmpeg source rebuild uses a SHA-256 pin for the fetched 8.1.2 tarball. An alternate FFmpeg version requires its own expected digest. The checked-in FFmpeg archives are independently covered by the vendored component lock.

The iOS jobs use `macos-26-intel` and explicitly target arm64 iPhoneOS. A develop push with the marker `[macos-arm64]` in its head commit message runs the same checks on Apple Silicon. The manual workflow can select that runner once the workflow is available on the default branch. The initial Apple Silicon jobs showed no runner assignment, while both subsequent Intel runs completed. Job records establish where the jobs waited. The runner service did not provide a repository-visible capacity or account concurrency diagnosis. Standard GitHub-hosted runner minutes are free for this public repository, with concurrent macOS job limits that depend on the account plan. The workflow grants read-only contents permissions and has no workflow-level concurrency group. Account-wide utilization and repository Actions policy require authenticated owner visibility.

References: [GitHub-hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners), [Actions limits](https://docs.github.com/en/actions/reference/limits), and [Xcode versions on the macOS runner image](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md).

## 2.0 dependency and revision attribution

The checked-in libav archives are the hash-locked 8.1.2 smoke-build input. The RC1-equivalent input is the pinned and rebuilt 8.1.4 source. Run `bash Scripts/qualify-ffmpeg.sh` to rebuild, compare configure scope, link with the pinned Apple SDK, and verify the Theos path in an isolated tree. Package only after reviewing the exact linked dependency version, corresponding source and relink kit. A source SBOM for the smoke build cannot describe an artifact built with replacement archives.

For an identified source-only Xcode build, set `YTNEXT_SOURCE_REVISION="$(git rev-parse HEAD)"` when the sources match that revision. System Health displays the supplied commit. Other builds show an unrecorded value when no revision was supplied.
