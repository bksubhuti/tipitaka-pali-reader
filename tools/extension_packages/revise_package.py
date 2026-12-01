#!/usr/bin/env python3
"""Revise a built chanting package: Pāḷi spelling and English, paragraph by paragraph.

    python3 revise_package.py <old.pkg.db> <revisions.json> <out folder>

The revisions file names paragraphs as "PAGE.N": the N-th <p>/<hN> block of
that page (0-based), as `--list` prints them:

    python3 revise_package.py --list <old.pkg.db>

    {
      "version": 2,
      "pali":    {"1.9": "new Pāḷi text"},            # the paragraph's Pāḷi
      "en":      {"1.11": "new English text"},          # the paragraph's English
      "paras":   {"18.12": [["en", "…"], ["pi", "…"]]}, # one paragraph → several
      "heading": {"14.15": [["pi", "…"], [null, " : "], ["en", "…"]]},
      "toc":     {"old TOC name": "new TOC name"}
    }

A paragraph holding both Pāḷi and English keeps its layout; "pali" and "en"
replace only the text of their span. Pāḷi and English are marked as in the
other chanting packages (build_chanting_books.wrap).
"""

import html
import json
import re
import shutil
import sqlite3
import sys
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from build_chanting_books import wrap  # noqa: E402

BLOCK = re.compile(r"<(p|h\d)>(.*?)</\1>", re.S)
SPAN = re.compile(r'(<span class="(palitext|translation_text)"[^>]*>)(.*?)(</span>)', re.S)


def segs(items: list) -> str:
    return "".join(wrap(html.escape(t, quote=False), lang) if lang else html.escape(t, quote=False)
                   for lang, t in items)


def revise_page(page: int, content: str, rev: dict, done: set) -> str:
    blocks = list(BLOCK.finditer(content))
    out, last = [], 0
    for i, m in enumerate(blocks):
        key = f"{page}.{i}"
        out.append(content[last:m.start()])
        last = m.end()
        tag, inner = m[1], m[2]
        if key in rev.get("paras", {}):
            out.append("".join(f"<p>{segs([p])}</p>" for p in rev["paras"][key]))
        elif key in rev.get("heading", {}):
            out.append(f"<{tag}>{segs(rev['heading'][key])}</{tag}>")
        else:
            def one(s: re.Match) -> str:
                kind = "pali" if s[2] == "palitext" else "en"
                new = rev.get(kind, {}).get(key)
                if new is None:
                    return s[0]
                done.add((kind, key))
                text = new.replace("ṁ", "ṃ") if kind == "pali" else new
                return s[1] + html.escape(text, quote=False) + s[4]
            inner = SPAN.sub(one, inner)
            out.append(f"<{tag}>{inner}</{tag}>")
            continue
        done.add(("paras" if key in rev.get("paras", {}) else "heading", key))
    out.append(content[last:])
    return "".join(out)


def list_package(db_path: Path) -> None:
    db = sqlite3.connect(db_path)
    for page, content in db.execute("SELECT page, content FROM pages ORDER BY page"):
        for i, m in enumerate(BLOCK.finditer(content)):
            kinds = "".join("P" if k == "palitext" else "E" for _, k, _, _ in SPAN.findall(m[2])) or "-"
            print(f"{page}.{i} {m[1]} {kinds}: {html.unescape(re.sub(r'<[^>]+>', '', m[2]))}")


def main() -> None:
    if sys.argv[1] == "--list":
        list_package(Path(sys.argv[2]))
        return
    old, rev_path, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    rev = json.loads(rev_path.read_text(encoding="utf-8"))
    out.mkdir(parents=True, exist_ok=True)
    new = out / old.name
    shutil.copyfile(old, new)
    db = sqlite3.connect(new)
    done: set = set()
    rows = db.execute("SELECT rowid, page, content FROM pages ORDER BY page").fetchall()
    for rowid, page, content in rows:
        db.execute("UPDATE pages SET content=? WHERE rowid=?", (revise_page(page, content, rev, done), rowid))
    for a, b in rev.get("toc", {}).items():
        db.execute("UPDATE tocs SET name=? WHERE name=?", (b, a))
    db.execute("UPDATE meta SET value=? WHERE key='version'", (str(rev["version"]),))
    db.commit()
    db.execute("VACUUM")
    db.close()
    wanted = {(k, key) for k in ("pali", "en", "paras", "heading") for key in rev.get(k, {})}
    missing = sorted(wanted - done)
    if missing:
        sys.exit(f"Not applied (no such paragraph or span): {missing}")
    zip_path = out / new.name.replace(".db", ".zip")
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        z.write(new, new.name)
    print(f"{len(done)} revisions -> {zip_path} ({zip_path.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
