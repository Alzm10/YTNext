# FFmpeg 8.1.2 applicability review

December 2, 2026. This review applies to the four arm64 archives in the source SBOM. It uses the embedded configure command, archive member tables, the app's local media call sites, NVD ranges, and the upstream release notes. Run `python3 Tools/ffmpeg_build_scope.py` and `python3 Tools/check_ffmpeg_advisories.py` from the same commit. The first command omits original build-machine paths and preserves the component switches and object names.

## Compiled surface and use

- The archives contain libavformat, libavcodec, libavutil and libswscale. The configured input demuxers are MOV/MP4, Matroska and image2. The app passes local URLs to libavformat and calls stream discovery. Normal output selects MP4 explicitly.
- The enabled parser and decoder requests cover H.264, HEVC, VP9, AV1, AAC, MJPEG and PNG. The object inventory shows a PNG parser and no native PNG decoder or encoder object. VideoToolbox is present. The audio-to-video artwork conversion sends an app-allocated, fixed-size frame to the H.264 VideoToolbox encoder and decodes artwork on a separate path.
- The build disables network support, libraries with device or filter graphs, external codec autodetection, assembler and command-line programs. Only the file protocol is enabled. Shared helpers in enabled libraries remain relevant even when a similarly named standalone format or codec is disabled.
- Imported media and artwork can reach the parser from the Files picker or other local storage. The path being local does not establish trust in the bytes. Archive CRC checks protect against damaged backups and do not validate media structure.

## Advisory disposition

| Evidence | Candidates | Disposition for these archives |
| --- | --- | --- |
| MOV parser and encryption helper are compiled. MOV inputs are auto-probed and processed. | CVE-2026-52297, CVE-2026-96611, CVE-2026-107678 | In scope. Block media-parser release approval until a fixed vendor revision or documented exclusion is verified. |
| HEVC, VP9, AAC bitstream filter, MJPEG and EXIF code are present. Input probing can initialize decoders, and artwork can be decoded explicitly. | CVE-2026-125180, CVE-2026-125183, CVE-2026-125223, CVE-2026-125225, CVE-2026-125245, CVE-2026-125255 | In scope for review. Confirm fixed version and specific entry-point conditions. |
| IAMF helpers appear in the archive. Some MOV and MP4 handling can share those helpers. | CVE-2025-25469, CVE-2026-52295, CVE-2026-66037 | Open. Verify patch ancestry and which functions the MOV/MP4 paths reach before assigning an exclusion. |
| Shared HDR, film-grain, libavformat stream-group helpers and VideoToolbox encoder code are present. | CVE-2026-107676, CVE-2026-125185, CVE-2026-125212, CVE-2026-135724 | Open. The app's fixed-size encoder frames restrict CVE-2026-125212 to a different caller shape in the inspected path. Keep the advisory under review until native media tests confirm the call boundary. |
| Network, DASH, HLS, and RTSP paths in the FFmpeg build are disabled. YTNext's separate inherited networking code uses different implementations. | CVE-2026-107660, CVE-2026-107675, CVE-2026-107677, CVE-2026-107695, CVE-2026-107696, CVE-2026-107697 | Affected FFmpeg components are outside this build. |
| Vulkan and NVDEC hardware paths, native PNG/APNG encoders and libavfilter are absent. Affected filters are separate from libswscale. | CVE-2026-64831, CVE-2026-64832, CVE-2026-66040, CVE-2026-66036, CVE-2026-66041, CVE-2026-135733 through CVE-2026-135745, CVE-2026-137907 | Affected components are outside this build. |
| Arm64 iPhoneOS is the sole compiled target. | CVE-2026-125181, CVE-2026-125251, CVE-2026-125253 | Reported big-endian or 32-bit conditions are outside the target architecture. |
| Shared source files can contain several independently selected formats. The app selects MP4 output. | CVE-2026-135711, CVE-2026-135712, CVE-2026-135715 | The standalone TTML, image2 and AVIF output paths described in these advisories are outside the inspected app call sites. |

NVD returned 203 version-level candidates. Remaining candidates and exact affected-function/patch ancestry checks are open. Static code presence by itself establishes review scope. It does not establish exploitability. The current maintenance candidate is [FFmpeg 8.1.4](https://ffmpeg.org/download.html). Keep the 8.1.2 lock until verified corresponding source, a reproducible rebuild, strict linker checks, and owned media import, remuxing, artwork and subtitle regression fixtures demonstrate the relevant security and compatibility results.

Sources: [FFmpeg security advisories](https://ffmpeg.org/security.html), [NVD CPE API](https://nvd.nist.gov/developers/vulnerabilities), [CVE-2026-52297](https://nvd.nist.gov/vuln/detail/CVE-2026-52297), [CVE-2026-96611](https://nvd.nist.gov/vuln/detail/CVE-2026-96611), [CVE-2026-107678](https://nvd.nist.gov/vuln/detail/CVE-2026-107678).

## 8.1.4 build qualification

The upstream 8.1.4 xz tarball was verified against its release signature using the published primary key fingerprint `FCF986EA15E6E293A5644F10B4322F04D67658D8`. The verified SHA-256 is `8155bdaf6640bfcec206d543a152832d1737a225eb64edf7d9e4f912f0f04bac`. The upstream tag peels to `b591b1fc0f69af869a2462963b96ef8aeeb456b6`. Release-branch history includes additional MOV and IAMF fixes. A branch comparison alone does not close individual advisory dispositions.

Run `bash Scripts/qualify-ffmpeg.sh` on the pinned macOS toolchain. CI can also run it through Source validation's `qualify_ffmpeg` input when available, or by pushing a candidate commit containing `[ffmpeg-candidate]`. The job verifies the checksum, rebuilds the four iOS archives in a temporary tree, compares the configure scope to the checked-in libraries and compiles and links YTNext with the rebuilt archives. The Intel macOS [qualification run](https://github.com/Alzm10/YTNext/actions/runs/46998413852/job/143884030771) passed. FFmpeg reported 8.1.4, the configure scope matched, and all 113 iOS translation units compiled and linked against the replacement archives. The checked-in dependency is still 8.1.2. Remaining upgrade gates include open advisory dispositions, owned media regressions and licensing materials.

[Official release verification and downloads](https://ffmpeg.org/download.html#verify) · [Upstream release comparison](https://github.com/FFmpeg/FFmpeg/compare/n8.1.2...n8.1.4)

### Advisory checks against the 8.1.4 tag

| Advisory | 8.1.4 evidence |
| --- | --- |
| CVE-2026-52297 | The official fix `8439e0203744a30d280668fcd086f74ed5001da1` was cherry-picked as `7d612d27aea2ee7d7de291348bd7f02d64b1988b`. The release tag contains the backport. |
| CVE-2026-107678 | The upstream advisory links [PR 24593](https://code.ffmpeg.org/FFmpeg/FFmpeg/pulls/24593). That PR includes `969c7eb091989a664cb7bf66a1f02051cc46cb52`, cherry-picked into the release tag as `cf5842c882edf2f7444b537e56a5a95fe2175ebd`. This confirms the referenced stack-exhaustion fix is present. |
| CVE-2026-96611 | The advisory references `059eb2e853c1f62b8df1b73be9318061a7a21b0b`. The 8.1.4 history has separate HEIF changes. Forward and reverse patch checks against the signed tarball were inconclusive. An equivalent fix for this advisory remains unverified. |

The release-tag checks apply to the 8.1.4 candidate and leave the current 8.1.2 exposure dispositions in place. [Upstream release history](https://github.com/FFmpeg/FFmpeg/compare/n8.1.2...n8.1.4) · [NVD CVE-2026-52297](https://nvd.nist.gov/vuln/detail/CVE-2026-52297) · [NVD CVE-2026-107678](https://nvd.nist.gov/vuln/detail/CVE-2026-107678) · [NVD CVE-2026-96611](https://nvd.nist.gov/vuln/detail/CVE-2026-96611)
