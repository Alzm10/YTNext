#!/usr/bin/env bash
# Official release tarball digests used by the source and native checks.
ffmpeg_baseline_version=8.1.2
ffmpeg_baseline_sha256=464beb5e7bf0c311e68b45ae2f04e9cc2af88851abb4082231742a74d97b524c
ffmpeg_candidate_version=8.1.4
ffmpeg_candidate_sha256=8155bdaf6640bfcec206d543a152832d1737a225eb64edf7d9e4f912f0f04bac

ffmpeg_check_archive() {
    local archive="$1"
    local pin="$2"
    local actual
    if command -v sha256sum >/dev/null 2>&1; then
        actual="$(sha256sum "$archive" | cut -d' ' -f1)"
    else
        actual="$(shasum -a 256 "$archive" | cut -d' ' -f1)"
    fi
    if [[ "$(printf '%s' "$pin" | tr '[:upper:]' '[:lower:]')" != "$actual" ]]; then
        echo "FFmpeg source digest mismatch for $(basename "$archive")." >&2
        return 1
    fi
}
