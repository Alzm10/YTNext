#!/usr/bin/env python3
"""Compare indexed substring search with a scan on generated schema-1 bookmarks."""
import hashlib
import json
from pathlib import Path
import sqlite3
import statistics
import tempfile
import time
import unicodedata
import uuid


def fold(value: str) -> str:
    return "".join(character for character in unicodedata.normalize("NFD", value.casefold())
                   if not unicodedata.combining(character))


def corpus(count: int) -> list[dict]:
    return [
        {
            "id": str(uuid.UUID(int=index + 1)).upper(),
            "mediaKey": f"youtube:{index // 4:011d}",
            "title": f"Study session {index // 4:04d}",
            "note": f'Café review for topic {index % 32}; note "{index:05d}"',
            "milliseconds": (index % 4) * 1000,
        }
        for index in range(count)
    ]


def import_owned_fixture(db: sqlite3.Connection, data: bytes) -> list[tuple]:
    parsed = json.loads(data)
    if parsed["schema"] != 1:
        raise ValueError("Expected a schema-1 fixture")
    rows = [
        (item["id"], item["mediaKey"], item["title"], item["note"], item["milliseconds"])
        for item in parsed["bookmarks"]
    ]
    with db:
        db.execute("CREATE TABLE bookmark (id TEXT PRIMARY KEY, media_key TEXT NOT NULL, "
                   "title TEXT NOT NULL, note TEXT NOT NULL, milliseconds INTEGER NOT NULL, "
                   "UNIQUE(media_key, milliseconds))")
        db.execute("CREATE VIRTUAL TABLE bookmark_index USING fts5(title, note, tokenize=trigram)")
        db.executemany("INSERT INTO bookmark VALUES (?, ?, ?, ?, ?)", rows)
        db.executemany("INSERT INTO bookmark_index VALUES (?, ?)",
                       ((fold(title), fold(note)) for _, _, title, note, _ in rows))
    if db.execute("PRAGMA integrity_check").fetchone() != ("ok",):
        raise RuntimeError("Owned database failed integrity_check")
    if db.execute("SELECT * FROM bookmark ORDER BY id").fetchall() != sorted(rows):
        raise RuntimeError("Owned database changed bookmark data")
    return rows


def search_sqlite(db: sqlite3.Connection, term: str) -> list[int]:
    if len(term) < 3:
        return [row[0] for row in db.execute(
            "SELECT rowid FROM bookmark_index WHERE instr(title, ?) OR instr(note, ?) ORDER BY rowid",
            (term, term),
        )]
    match = '"' + term.replace('"', '""') + '"'
    return [row[0] for row in db.execute(
        "SELECT rowid FROM bookmark_index WHERE bookmark_index MATCH ? ORDER BY rowid", (match,)
    )]


def measure(function, queries: tuple[str, ...], expected: list[list[int]]) -> tuple[float, float]:
    durations = []
    for _ in range(25):
        for term, wanted in zip(queries, expected):
            started = time.perf_counter_ns()
            result = function(term)
            durations.append((time.perf_counter_ns() - started) / 1e6)
            if result != wanted:
                raise RuntimeError(f"Fixture search diverged for {term!r}")
    return statistics.median(durations), statistics.quantiles(durations, n=20)[18]


def main() -> None:
    count = 10_000
    data = json.dumps({"schema": 1, "bookmarks": corpus(count)}, ensure_ascii=False).encode()
    original_digest = hashlib.sha256(data).hexdigest()
    with tempfile.TemporaryDirectory(prefix="ytnext-owned-bookmarks-") as folder:
        directory = Path(folder)
        legacy = directory / "original.json"
        snapshot = directory / "snapshot.json"
        legacy.write_bytes(data)
        snapshot.write_bytes(legacy.read_bytes())
        if hashlib.sha256(snapshot.read_bytes()).hexdigest() != original_digest:
            raise RuntimeError("Owned backup differs from its original")
        db = sqlite3.connect(directory / "prototype.sqlite")
        try:
            rows = import_owned_fixture(db, snapshot.read_bytes())
            try:
                with db:
                    db.execute("UPDATE bookmark SET note = 'rollback sentinel' WHERE rowid = 1")
                    db.execute("INSERT INTO bookmark VALUES (?, ?, ?, ?, ?)", rows[0])
            except sqlite3.IntegrityError:
                pass
            else:
                raise RuntimeError("Owned duplicate insertion unexpectedly succeeded")
            if db.execute("SELECT note FROM bookmark WHERE rowid = 1").fetchone() != (rows[0][3],):
                raise RuntimeError("Failed transaction changed a bookmark")
            if hashlib.sha256(legacy.read_bytes()).hexdigest() != original_digest:
                raise RuntimeError("Owned legacy store was modified")
            searchable = [(fold(row[2]), fold(row[3])) for row in rows]

            def scan(term: str) -> list[int]:
                return [index for index, (title, note) in enumerate(searchable, 1)
                        if term in title or term in note]

            queries = tuple(map(fold, ("CAFÉ review", "session 1500", '"00412"', "topic 21", "zZ", "missing")))
            expected = [scan(term) for term in queries]
            index = measure(lambda term: search_sqlite(db, term), queries, expected)
            linear = measure(scan, queries, expected)
            print(f"SQLite {sqlite3.sqlite_version}, {count:,} generated records, {len(queries) * 25} queries per method")
            print(f"FTS5 trigram median {index[0]:.3f} ms, p95 {index[1]:.3f} ms (sub-3-character term scans)")
            print(f"Pre-normalized text scan median {linear[0]:.3f} ms, p95 {linear[1]:.3f} ms")
            print("Original and snapshot verified, duplicate write rolled back, and search results matched.")
        finally:
            db.close()


if __name__ == "__main__":
    main()
