#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

python3 -m unittest discover -s Tests -v
python3 Tools/audit_provenance.py
python3 Tools/verify_tracked_artifacts.py
python3 Tools/validate_localizations.py
python3 Tools/supply_chain.py verify
fixture_dir="$(mktemp -d)"
trap 'rm -rf "$fixture_dir"' EXIT
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror Tests/test_startup_state.c -o "$fixture_dir/test-startup"
"$fixture_dir/test-startup"
echo "Startup state tests passed"
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror Tests/test_local_loop.c -lm -o "$fixture_dir/test-local-loop"
"$fixture_dir/test-local-loop"
echo "Local playback loop range fixtures passed"
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror Tests/test_local_audio_dsp.c \
    Tweak/Features/Downloads/LocalAudioDSP.c -lm -o "$fixture_dir/test-audio"
"$fixture_dir/test-audio"
echo "Local audio processing fixtures passed"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror Tests/test_local_content_rules.cpp -o "$fixture_dir/test-rules"
"$fixture_dir/test-rules"
for script in Scripts/*.sh Tools/*.sh; do
    bash -n "$script"
done
git diff --check
