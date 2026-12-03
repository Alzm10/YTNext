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

Run `bash Scripts/qualify-ffmpeg.sh` on the pinned macOS toolchain. CI can also run it through Source validation's `qualify_ffmpeg` input when available, or by pushing a candidate commit containing `[ffmpeg-candidate]`. The job verifies the checksum, rebuilds the four iOS archives in a temporary tree, compares the configure scope to the checked-in libraries, and tests direct Xcode and pinned Theos compilation and linking with the rebuilt archives. The Intel macOS [qualification run](https://github.com/Alzm10/YTNext/actions/runs/46998413852/job/143884030771) passed. FFmpeg reported 8.1.4, the configure scope matched, and all 113 iOS translation units compiled and linked against the replacement archives. The checked-in dependency is still 8.1.2. Remaining upgrade gates include open advisory dispositions, owned media regressions and licensing materials.

[Official release verification and downloads](https://ffmpeg.org/download.html#verify) · [Upstream release comparison](https://github.com/FFmpeg/FFmpeg/compare/n8.1.2...n8.1.4)

### Advisory checks against the 8.1.4 tag

| Advisory | 8.1.4 evidence |
| --- | --- |
| CVE-2026-52297 and CVE-2026-52295 | Both refer to `8439e0203744a30d280668fcd086f74ed5001da1`, cherry-picked as `7d612d27aea2ee7d7de291348bd7f02d64b1988b`. Both upstream tags contain the backport. |
| CVE-2026-107678 | The upstream advisory links [PR 24593](https://code.ffmpeg.org/FFmpeg/FFmpeg/pulls/24593). That PR includes `969c7eb091989a664cb7bf66a1f02051cc46cb52`, cherry-picked into the release tag as `cf5842c882edf2f7444b537e56a5a95fe2175ebd`. This confirms the referenced stack-exhaustion fix is present. |
| CVE-2026-96611 | The `release/8.1` backport `31a192f5dd75be9f7520db29ce44fa8f36ae8ba3` precedes both release tags. The signed 8.1.4 tarball contains the dimension validation, 64-bit grid accumulation and offsets, and upper-bound checks before narrowing. The checked-in 8.1.2 archive includes the diagnostic from the dimension check. |

These three dispositions are based on upstream release ancestry and source. The 8.1.2 binary provenance has not been rebuilt and independently compared. [Upstream release history](https://github.com/FFmpeg/FFmpeg/compare/n8.1.2...n8.1.4) · [NVD CVE-2026-52297](https://nvd.nist.gov/vuln/detail/CVE-2026-52297) · [NVD CVE-2026-107678](https://nvd.nist.gov/vuln/detail/CVE-2026-107678) · [NVD CVE-2026-96611](https://nvd.nist.gov/vuln/detail/CVE-2026-96611)

### Additional candidate dispositions

| Advisory | 8.1.4 source evidence |
| --- | --- |
| CVE-2026-125180 | Exact EXIF backport `a46202e` is in the tag. |
| CVE-2026-125183, CVE-2026-125185 | Exact HEVC and film-grain backports `696b9f9` and `d42dd1b` are in the tag. |
| CVE-2026-125223, CVE-2026-125225 | Exact VP9 and AAC filter backports `5f31ea7` and `df085df` are in the tag. |
| CVE-2026-125245, CVE-2026-125255 | Exact MJPEG backports `e47b960` and `c12ed23` are in the tag. |
| CVE-2026-107676, CVE-2026-125212, CVE-2026-135724 | Exact HDR, encoder frame size and stream group backports `a5b6b9d`, `d95f15e` and `8b80aed` are in the tag. |
| CVE-2026-66037 | The bundled IAMF backport `1005b29` and the 8.1.4 parser reject an out-of-range label count against remaining metadata before allocating. |
| CVE-2025-25469 | The linked fix `d5873be` is in `libavformat/iamf_parse.c`. The 8.1.4 source frees the allocated parameter on the same invalid subblock-duration path and also frees it at the earlier duration guard. |

### Owned media regression

Run `bash Scripts/test-ffmpeg-candidate-media.sh` with a C compiler, Make, and an FFmpeg CLI with H.264 and AV1 encoding via libx264 and libaom. The CLI generates temporary test patterns, a tone and caption text. The test binary links the checksum-verified 8.1.4 libraries and checks MP4 import and software H.264 decoding, H.264/AAC remux with timestamp and packet preservation, JPEG decode and RGB artwork scaling, Matroska subtitle text and timing, and AVIF dimensions and packet access. All four groups passed on Linux. The test uses shared iOS component options with Apple hardware options disabled. VideoToolbox encode/decode, UIKit media import and on-device playback still require an authorized device.

### Corresponding source and relinking

Use a clean checkout at the revision being reviewed. Supply the verified, unmodified 8.1.4 release tarball.

```bash
bash Scripts/prepare-ffmpeg-relink-sources.sh \
  /absolute/path/to/ffmpeg-8.1.4.tar.xz \
  /absolute/private/path/YTNext-FFmpeg-8.1.4-relink.tar.gz
```

The archive retains the FFmpeg source tarball, pinned build instructions, exact YTNext module sources and license notices. The qualification job builds all four libraries and performs strict iOS linking from the unpacked source materials. It contains no proprietary host, signing material or prebuilt archives. Pair it with the exact released build and any additional authorized source or linkable objects needed for that combination. Verify a recipient can actually relink and sign the result before distributing a binary. See [FFmpeg legal guidance](https://ffmpeg.org/legal.html) and [LGPL 2.1 section 6](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html).
