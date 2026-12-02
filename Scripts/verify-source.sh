#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

python3 -m unittest discover -s Tests -v
python3 Tools/audit_provenance.py
for script in Scripts/*.sh Tools/*.sh; do
    bash -n "$script"
done
git diff --check
