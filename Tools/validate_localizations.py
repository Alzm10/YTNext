#!/usr/bin/env python3
"""Validate .strings syntax and the English fallback for new YTNext strings."""

from collections import Counter
from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[1]
BUNDLE = ROOT / "Resources" / "YTKACE.bundle"
TOKEN = re.compile(
    r'(?P<comment>\s+|/\*[\s\S]*?\*/|//[^\n]*)|'
    r'"(?P<key>(?:[^"\\]|\\.)*)"\s*=\s*"(?P<value>(?:[^"\\]|\\.)*)"\s*;',
    re.DOTALL,
)
YTNEXT_KEYS = {
    "Launch Recovery",
    "System Health",
    "Favorites and Recent Changes",
    "Add to Favorites",
    "Remove from Favorites",
    "Welcome to YTNext",
    "About and Updates",
    "Player Studio",
    "Media Library",
    "Backup and Restore",
    "Share Redacted Report",
    "Restore Scheduled",
    "Choose Backup",
    "Safe Mode Is Active",
    "Normal Launch",
    "Safe mode skips optional features to help you open settings.",
    "Use Normal Mode Next Launch",
    "Use Safe Mode Next Launch",
    "Close and reopen the app for the change to take effect.",
    "Share Launch Report",
    "Could Not Save Launch Setting",
    "The backup has invalid or non-YTNext settings",
    "Home Filters",
    "Title Phrases",
    "Match Whole Words",
    "Bookmark Backups",
    "Import Bookmarks",
    "Export Bookmarks",
    "Startup Work",
    "Switches apply after you close and reopen the app. The status describes this launch.",
    "Custom Sleep Timer",
    "Enter a whole number from 1 to 720 minutes.",
    "Start Timer",
    "Viewing Profiles",
    "Switch playback preferences for different sessions",
    "New Custom Profile",
    "Add Viewing Profile",
    "Import Viewing Profile",
    "Export Viewing Profile",
    "Use Profile",
    "Use for 30 Minutes",
    "End Temporary Profile",
    "Edit Profile",
    "Duplicate Profile",
    "Delete Profile",
    "Caption Preference",
    "Autoplay Preference",
    "Use global preferences",
    "YouTube caption default",
    "Captions on",
    "Captions off",
    "Stop autoplay",
    "Use YouTube autoplay",
    "Profile Name",
    "Enter a supported playback speed.",
    "Could Not Save Profile",
    "Study Excerpts",
    "Full Transcript",
    "Finding local excerpts",
    "No matching study excerpts",
    "Save Excerpt as Note",
    "This excerpt could not be saved as a note.",
    "Saved to Bookmark Manager",
    "Preview Rules",
    "Refresh Home to reveal filtered cards.",
    "End Temporary Reveal",
    "Reveal for 10 Minutes",
    "Check a sample title and optional channel against saved rules.",
    "Sample video title",
    "Check Rules",
    "Sample title exceeds the length limit.",
    "Visible. No rule matched.",
    "Visible by channel exception.",
    "Hidden by blocked channel.",
    "Hidden by title phrase.",
    "Personal Library",
    "Search saved media",
    "No matching saved media",
    "Privacy Center",
    "Bookmarks and Study Notes",
    "Open bookmarks, study notes and saved media",
    "Local data, service controls and sharing",
    "Processed on this device from captions you open.",
    "Data and Services",
    "Local Data",
    "Source Revision",
    "Could Not Import Profile",
    "Leave speed empty to use the global setting. Supported speeds are 0.25× through 5×.",
    "Profiles apply supported playback preferences. Speed applies to the next video. Family is a viewing preference.",
    "The saved profile data could not be loaded. Your saved data is preserved.",
    "Pause and Show Notice",
    "Pause Quietly",
    "End of video is unavailable for this player.",
    "Sleep timer ended. Playback could not be paused.",
}


def read_entries(path: Path) -> list[tuple[str, str]]:
    rows = []
    source = path.read_text(encoding="utf-8-sig")
    position = 0
    while position < len(source):
        match = TOKEN.match(source, position)
        if not match:
            line = source.count("\n", 0, position) + 1
            raise ValueError(f"{path}:{line}: invalid .strings syntax")
        if match["key"] is not None:
            rows.append((match["key"], match["value"]))
        position = match.end()
    return rows


def main() -> int:
    paths = sorted(BUNDLE.glob("*.lproj/Localizable.strings"))
    if not paths:
        print("No localization tables found", file=sys.stderr)
        return 1
    try:
        for path in paths:
            rows = read_entries(path)
            counts = Counter(key for key, _ in rows)
            duplicates = sorted(key for key in YTNEXT_KEYS if counts[key] > 1)
            if duplicates:
                raise ValueError(f"{path}: duplicate YTNext keys: {', '.join(duplicates)}")
            if path.parent.name == "en.lproj":
                english = dict(rows)
                missing = sorted(key for key in YTNEXT_KEYS if not english.get(key))
                if missing:
                    raise ValueError(f"{path}: missing English fallback: {', '.join(missing)}")
    except (OSError, UnicodeError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1
    print(f"Validated {len(paths)} localization tables and {len(YTNEXT_KEYS)} English fallback strings")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
