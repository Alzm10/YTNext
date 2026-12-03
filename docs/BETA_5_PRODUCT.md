# Beta 5 personalization and content controls

## Home Filters

- Open **YTNext Settings → Home and Content → Home Filters** to add a blocked channel ID or a direct YouTube `/channel/` link and any title phrases. Matching ignores capitalization. Enable **Match Whole Words** to avoid matching a phrase inside a longer word. Pause the feature with its enable switch without removing the rules.
- Revisit or refresh Home after changing the rules. The screen shows the count removed from the most recent compatible Home update. It stores rules in preferences and keeps the count for the current launch. It does not resolve display names or handles over the network.
- The adapter looks for the current Home browse identity and checked standalone video metadata. A collection with multiple items, an unidentified card, and other feed surfaces pass through. A lockup needs both a canonical video ID and a matching watch endpoint. The app does not delete, block access to, alter, or request replacement videos. The existing **Home & Feed** section controls remain available.

## Bookmark Manager and backups

- Open **YTNext Settings → Saved → Bookmarks** or the **Bookmark Manager** shortcut in **Player Studio**. Search titles and notes, browse groups by video, tap to edit a note, and swipe to delete. This is the same schema-1 store and location Beta 4 used. The in-player bookmark screen still handles seeking.
- Use **Backup and Restore → Bookmark Backups** to export JSON to Files or merge a saved file. Import validates the complete file, retains local bookmarks and notes on conflicts, and writes one atomic replacement only when needed. Identical video and millisecond positions are skipped and counted. A duplicate position cannot be added with a different ID. Existing duplicate records are preserved until explicitly deleted.
- The bookmark JSON and the legacy settings and media ZIP have separate restore actions. Existing ZIPs still work. A combined archive and multi-file transaction remain open. Keep the JSON file private if it contains personal notes.

## Interface and remaining scope

The settings dashboard separates **Saved** and **Home and Content**. Both existing settings entry points use the same destinations. The new screens use native grouped lists, system colors, Dynamic Type and labeled controls. System Health includes the current Home Filter switch state. Player Studio and Gestures retain the existing speed, seek interval and control layout options. Per-channel playback preferences and new presets remain open.
