"""Fills a migrated basic-crud-rust database with the benchmark fixture.

The post describes the fixture but publishes no generator: 10 categories, 10,000 posts with
1,584 bytes of rich text each, 80% published, 10% featured, and a 320x180 PNG on the last post.

Usage: python3 -I make_fixture.py DATABASE IMAGE_DIR
"""

import json
import sqlite3
import struct
import sys
import zlib
from datetime import datetime, timedelta, timezone

POSTS = 10_000
CONTENT_BYTES = 1_584
CATEGORIES = ["Laravel", "PHP", "JavaScript", "Vue.js", "React.js", "Angular.js", "Java", "C#", "C++", "Python"]
TAGS = ["laravel", "php", "rust", "go", "roc", "sqlite", "json", "http"]
BASE = datetime(2026, 1, 1, tzinfo=timezone.utc)
IMAGE_NAME = "benchmark-10000.png"


def stamp(moment):
    # The format that Laravel Rust 0.1.2 writes to SQLite.
    return moment.strftime("%Y-%m-%dT%H:%M:%S.%f+00:00")


def content(number):
    paragraph = (
        f"<p>Post <strong>{number}</strong> of the benchmark fixture. "
        "It has <em>rich text</em>, a <a href=\"https://example.com/\">link</a>, and a list.</p>"
        "<ul><li>First item</li><li>Second item</li><li>Third item</li></ul>"
    )
    body = paragraph
    filler = "<p>Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt.</p>"
    while len(body) + len(filler) <= CONTENT_BYTES:
        body += filler
    pad = CONTENT_BYTES - len(body) - len("<p></p>")
    body += "<p>" + "x" * pad + "</p>"
    assert len(body.encode()) == CONTENT_BYTES
    return body


def png(width, height):
    rows = b"".join(
        b"\x00" + b"".join(bytes((x * 255 // width, y * 255 // height, 128)) for x in range(width)) for y in range(height)
    )

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b"")


def main(database, image_dir):
    connection = sqlite3.connect(database)
    connection.execute("BEGIN")
    created = stamp(BASE)
    connection.executemany(
        "INSERT INTO categories (id, title, deleted_at, created_at, updated_at) VALUES (?, ?, NULL, ?, ?)",
        [(index + 1, title, created, created) for index, title in enumerate(CATEGORIES)],
    )
    rows = []
    for number in range(1, POSTS + 1):
        moment = BASE + timedelta(minutes=number)
        tags = [TAGS[(number + offset) % len(TAGS)] for offset in range(number % 4)]
        rows.append(
            (
                number,
                f"Benchmark post #{number:05d}",
                f"benchmark-post-{number:05d}",
                f"The description of benchmark post {number}.",
                content(number),
                f"posts/{IMAGE_NAME}" if number == POSTS else None,
                (number - 1) % len(CATEGORIES) + 1,
                json.dumps(tags, separators=(",", ":")) if tags else None,
                1 if number % 10 == 0 else 0,
                stamp(moment) if number % 5 != 0 else None,
                stamp(moment),
                stamp(moment),
            )
        )
    connection.executemany(
        "INSERT INTO posts (id, title, slug, description, content, image, category_id, tags, is_featured,"
        " published_at, created_at, updated_at, deleted_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)",
        rows,
    )
    connection.commit()
    connection.execute("VACUUM")
    mode = connection.execute("PRAGMA journal_mode=WAL").fetchone()[0]
    assert mode == "wal", mode
    connection.close()

    with open(f"{image_dir}/{IMAGE_NAME}", "wb") as image:
        image.write(png(320, 180))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
