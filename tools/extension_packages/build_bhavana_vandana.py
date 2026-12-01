#!/usr/bin/env python3
"""Build Bhāvanā Vandanā (Bhavana Society, Bhante Gunaratana) as a chanting package.

    python3 build_bhavana_vandana.py <vandana.pdf> <out folder> [--words <tpr db folder>]

Source: https://www.buddhistelibrary.org/en/albums/asst/ebook/vandana.pdf

* Only the chanting (PDF pages 42-193); the descriptions before it are left out.
* The PDF has Pāḷi on the left page and English on the right. Each facing
  pair becomes one TPR page, the English after each Pāḷi block, as in the
  other chanting packages. Blocks are paired in order; PAIRS sets the few
  pairs where the two pages are split differently.
* The text comes from Ghostscript's positioned text (txtwrite -dTextFormat=0),
  read character by character:
  - the old PaliPalatino font: ü ṃ, õ ṇ, ï ṅ, ó ḍ, ñ ṭ (a real ñ is in the
    Palatino font);
  - small capitals are private-use letters (U+F761… = a…), old-style digits
    U+F730…;
  - ligatures (ﬁ, ﬀ, tt) leave stray spaces, which are taken out.
* Pāḷi spelling: FIX corrects the mistakes the typing and the old font left
  (saranaṃ → saraṇaṃ, Sangha → Saṅgha …). --words lists the Pāḷi words not
  found in TPR's DPD inflections or the ePitaka text, to review.
"""

import html
import re
import sqlite3
import statistics
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from build_chanting_books import SCHEMA, flat, language, wrap  # noqa: E402

PACKAGE_FORMAT = 1
PACKAGE_VERSION = 1
PKG_ID = "chant_bhavana"
BOOK_ID = "annya_chant_bhavana"
TITLE = "Bhāvanā Vandanā (Bhavana Society)"
CATEGORY = ("annya_chant", "Chanting", "annya")
FIRST, LAST = 42, 193  # PDF pages of the chanting (Pāḷi on even pages)

OLD = {"ü": "ṃ", "õ": "ṇ", "ï": "ṅ", "ó": "ḍ", "ñ": "ṭ", "Ü": "Ṃ", "Õ": "Ṇ", "Ñ": "Ṭ"}
LIG = {"ﬀ": "ff", "ﬁ": "fi", "ﬂ": "fl", "ﬃ": "ffi", "ﬄ": "ffl", "ĳ": "ij"}

# Pāḷi headings: the small capitals have no diacritics.
HEADINGS = {
    "Tisarana-Sila Yacana": "Tisaraṇasīla-yācanā",
    "Tirataṇa": "Tisaraṇa",
    "Aṭṭhangasila": "Aṭṭhaṅgasīla",
    "Sangha Vandanā": "Saṅgha Vandanā",
    "Ariya Atthangika Magga": "Ariya Aṭṭhaṅgika Magga",
    "Paṭicca Samuppāda": "Paṭiccasamuppāda",
    "Patiloma": "Paṭiloma",
    "Tanhā Janeti Imaṃ Gehaṃ": "Taṇhā Janeti Imaṃ Gehaṃ",
    "Abhinham Paccavekkhitabba Dhamma": "Abhiṇhaṃ Paccavekkhitabbā Dhammā",
    "Khamā Yacana": "Khamāyācanā",
    "Mangala Sutta": "Maṅgala Sutta",
    "Mahā Jayamangala Gāthā": "Mahājayamaṅgala Gāthā",
    "Annattalakkhaṇa Sutta": "Anattalakkhaṇa Sutta",
    "Adittapariyāya Sutta": "Ādittapariyāya Sutta",
    "Buddha Jayamangala Gathas": "Buddhajayamaṅgala Gāthā",
    "Bojjhangaparitta": "Bojjhaṅgaparitta",
    "Tilakkhanadi Gatha": "Tilakkhaṇādi Gāthā",
    "Attha Mahāpurisa Vitakka": "Aṭṭha Mahāpurisavitakkā",
    "Metta Bhavana": "Mettā Bhāvanā",
    "Karanīya Metta Sutta": "Karaṇīyametta Sutta",
    "Maraṇa Sati": "Maraṇassati",
    "Pattanumodana": "Pattānumodanā",
}

# Facing pairs split differently: [(Pāḷi block numbers, English block numbers)].
PAIRS = {
    46: [([0], [0, 1]), ([1], [2]), ([2], [3])],
    48: [([0], [0]), ([1, 2], [1]), ([3], [2])],
    82: [([0], [0]), ([1], [1]), ([2, 3], [2]), ([4], [3])],
    112: [([0], [0]), ([1], [1]), ([2, 3], [2]), ([4], [3]), ([5], [4])],
    124: [([0], [0]), ([1], [1]), ([2], [2, 3])],
    134: [([0], [0]), ([1], [1]), ([2], [2]), ([3], [3]), ([4], [])],
    160: [([0], [0]), ([1], [1, 2, 3, 4, 5, 6, 7, 8])],
}

# Pāḷi spelling (bhavana_vandana_fixes.json): "fix" word for word (whole words
# only), "phrases" for words broken or run together.
import json  # noqa: E402
_FIXES = json.loads((Path(__file__).parent / "bhavana_vandana_fixes.json").read_text(encoding="utf-8"))
FIX: dict[str, str] = _FIXES["fix"]
PHRASES: dict[str, str] = _FIXES["phrases"]
JOINED: list[str] = []

LABEL = re.compile(r"^((?:\(?(?:Laity|Monk|Nun|Monk / [Nn]un|Monk / Nun, followed by Laity|"
                   r"Monk / nun, followed by laity)\)?:?)\s*)(.*)$")


# ------------------------------------------------------------------ reading

def char(c: str, font: str) -> str:
    o = ord(c)
    if 0xF730 <= o <= 0xF739 or 0xF761 <= o <= 0xF77A:
        return chr(o - 0xF700)
    if o == 0xF7F1:
        return "ñ"
    if "PaliPalatino" in font and c in OLD:
        return OLD[c]
    return LIG[c] + "\0" if c in LIG else c


def read_page(xml: str) -> list[list[dict]]:
    chars = []
    for font, body in re.findall(r'<span bbox="[^"]*" font="([^"]*)" size="[^"]*">(.*?)</span>', xml, re.S):
        for cb, c in re.findall(r'<char bbox="([^"]*)" c="([^"]*)"', body):
            y = float(cb.split()[1])
            raw = html.unescape(c)
            chars.append((y, char(raw, font), 0xF761 <= ord(raw[0]) <= 0xF77A))
    rows: dict[float, list] = {}
    for y, c, sc in chars:
        key = next((k for k in rows if abs(k - y) < 3), y)
        rows.setdefault(key, []).append((c, sc))
    lines = []
    for y in sorted(rows):
        text = "".join(c for c, _ in rows[y])          # the PDF's own order
        text = re.sub(r"\0 ?", "", text)
        text = re.sub(r"tt (?=[aāiīuūeoh’])", "tt", text)
        text = re.sub(r"\s+", " ", text).strip()
        if text:
            lines.append({"y": y, "t": text, "sc": any(s for _, s in rows[y])})
    if lines and re.fullmatch(r"\d+", lines[-1]["t"]):
        lines.pop()
    gaps = [b["y"] - a["y"] for a, b in zip(lines, lines[1:])]
    lead = statistics.median(gaps) if gaps else 0
    blocks, cur = [], []
    for i, line in enumerate(lines):
        if cur and (line["y"] - lines[i - 1]["y"] > lead * 1.4 or line["sc"] != cur[-1]["sc"]):
            blocks.append(cur)
            cur = []
        cur.append(line)
    if cur:
        blocks.append(cur)
    return [[{"t": l["t"], "sc": l["sc"]} for l in b] for b in blocks]


def read_pdf(pdf: Path) -> dict[int, list]:
    pages = {}
    with tempfile.TemporaryDirectory() as tmp:
        for p in range(FIRST, LAST + 1):
            out = Path(tmp) / f"{p}.xml"
            subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=txtwrite", "-dTextFormat=0",
                            f"-dFirstPage={p}", f"-dLastPage={p}", f"-sOutputFile={out}", str(pdf)], check=True)
            pages[p] = read_page(out.read_text(encoding="utf-8", errors="replace"))
    return pages


# ------------------------------------------------------------------ words

def join_split_words(text: str, known) -> str:
    """'nibbin dati' → 'nibbindati', 'con sciousness' → 'consciousness'."""
    words = text.split(" ")
    out = []
    for w in words:
        if out:
            a, b = out[-1], w
            core_a = re.sub(r"^\W+", "", a)
            core_b = re.sub(r"\W+$", "", b)
            lig = re.search(r"(ff|ft|fi|fl|tt)$", core_a)
            if lig and core_b and core_b[0].islower() and known((core_a + core_b).lower()):
                JOINED.append(f"{a} {w} -> {a + w}")
                out[-1] = a + w
                continue
            if core_a and core_b and re.fullmatch(r"[^\W\d]+", core_a) and re.fullmatch(r"[^\W\d]+", core_b):
                joined = (core_a + core_b).lower()
                if known(joined) and not (known(core_a.lower()) and known(core_b.lower())):
                    JOINED.append(f"{a} {w} -> {a + w}")
                    out[-1] = a + w
                    continue
        out.append(w)
    return " ".join(out)


def fix_pali(text: str) -> str:
    for a, b in PHRASES.items():
        text = text.replace(a, b)
    def one(m: re.Match) -> str:
        w = m[0]
        if w in FIX:
            return FIX[w]
        if w.lower() in FIX and w[0].isupper():
            f = FIX[w.lower()]
            return f[0].upper() + f[1:]
        return w
    return re.sub(r"[^\W\d_]+", one, text)


# ------------------------------------------------------------------ layout

def joined(lines: list[str], prose: bool, english: bool = False) -> list[str]:
    """Wrapped lines back into paragraphs. A line ending a sentence ends the
    paragraph; verse keeps its lines; a long line that stops mid-sentence
    takes the next one back."""
    paras: list[str] = []
    for t in lines:
        new = (not paras or re.match(r"^(\d+\.|l\.|\*|\()", t)
               or re.match(r"^(Laity|Monk|Nun)\b", t)
               or re.search(r"[.!?”)]$", paras[-1]) and t[:1].isupper()
               or t.split(" ")[0] == paras[-1].split(" ")[0] and t[:1].isupper())
        prev = paras[-1] if paras else ""
        cont = (english or prose or prev.startswith("*") or prev.endswith("-")
                or len(prev) >= 40 and not re.search(r"[.!?…]$", prev) and t[:1].islower())
        if not new and cont:
            paras[-1] += ("" if prev.endswith("-") else " ") + t
        else:
            paras.append(t)
    return paras


def instruction(t: str) -> bool:
    return bool(re.fullmatch(r"\(.*\)", t) or LABEL.match(t) and not LABEL.match(t)[2])


def interleave(pali: list[str], eng: list[str]) -> list[tuple[str, str]] | None:
    """[(text, 'pi'|'en')] with each English line after its Pāḷi line, when the
    two sides have as many lines once instructions are set aside."""
    said = {t.lower() for t in pali if instruction(t)}
    eng = [t for t in eng if not (instruction(t) and t.lower() in said)]
    pc = [t for t in pali if not instruction(t)]
    ec = [t for t in eng if not instruction(t)]
    if len(pc) != len(ec) or len(pc) < 2:
        return None
    out, ei = [], 0
    for t in pali:
        out.append((t, None))
        if instruction(t):
            continue
        while ei < len(eng) and instruction(eng[ei]):
            out.append((eng[ei], "en"))
            ei += 1
        out.append((eng[ei], "en"))
        ei += 1
    out += [(t, "en") for t in eng[ei:]]
    return out


def is_prose(lines: list[str]) -> bool:
    return bool(lines) and sum(len(t) for t in lines) / len(lines) >= 38


def render_line(t: str, lang: str | None) -> str:
    m = LABEL.match(t)
    if m and m[1].strip() and (m[2] == "" or ":" in m[1] or m[1].startswith("(")):
        label, rest = m[1], m[2]
        if label.startswith("(") and not label.rstrip().endswith(")"):
            label, rest = "", t
    else:
        label, rest = "", t
    body = ""
    if rest:
        lg = lang or language(rest) or "en"
        txt = fix_pali(rest) if lg == "pi" else rest
        body = wrap(html.escape(txt, quote=False), lg)
    lab = wrap(html.escape(label.strip(), quote=False), "en") + " " if label.strip() else ""
    return f"<p>{lab}{body}</p>"


def heading(pali: str, english: str) -> str:
    pali = HEADINGS.get(pali, pali)
    english = english.replace(" / ", " ")
    if not english:
        return f"<h3>{wrap(html.escape(pali), 'en' if pali.startswith('Sharing') else 'pi')}</h3>", pali
    return (f"<h3>{wrap(html.escape(pali), 'pi')} ({wrap(html.escape(english), 'en')})</h3>",
            f"{pali} ({english})")


def build_pages(pages: dict[int, list], words_out: list) -> tuple[list[str], list[tuple[str, int]]]:
    out, toc = [], []
    for n, p in enumerate(range(FIRST, LAST + 1, 2), start=1):
        left, right = pages[p], pages.get(p + 1, [])
        pairs = PAIRS.get(p) or [([i], [i] if i < len(right) else []) for i in range(len(left))]
        if not PAIRS.get(p) and len(right) > len(left):
            pairs[-1] = (pairs[-1][0], list(range(len(left) - 1, len(right))))
        html_parts = []
        for li, ri in pairs:
            lb = [l for i in li for l in left[i]]
            rb = [l for i in ri for l in right[i]]
            text_l = " / ".join(l["t"] for l in lb)
            if lb and all(l["sc"] for l in lb) and not text_l.startswith("Namo"):
                h, name = heading(text_l, " / ".join(l["t"] for l in rb))
                html_parts.append(h)
                toc.append((name, n))
                continue
            pali_lines = [l["t"] for l in lb]
            pali_paras = joined(pali_lines, is_prose(pali_lines))
            eng_paras = joined([l["t"] for l in rb], False, english=True)
            for t in pali_paras:
                lg = language(re.sub(r"^\*", "", LABEL.match(t)[2] if LABEL.match(t) else t))
                if lg == "pi":
                    words_out.append(t)
            pairs_ = interleave(pali_paras, eng_paras)
            eng_lines = [l["t"] for l in rb]
            if (not pairs_ and len(pali_lines) == len(eng_lines) > 2
                    and all(len(t.split()) <= 3 for t in pali_lines)):     # word lists
                pairs_ = [x for a, b in zip(pali_lines, eng_lines) for x in ((a, None), (b, "en"))]
            if pairs_:
                html_parts += [render_line(t, lg) for t, lg in pairs_]
            else:
                html_parts += [render_line(t, None) for t in pali_paras]
                html_parts += [render_line(t, "en") for t in eng_paras]
        out.append("".join(html_parts))
    return out, toc


# ------------------------------------------------------------------ package

def write_package(contents: list[str], toc: list[tuple[str, int]], out: Path) -> Path:
    path = out / f"{PKG_ID}.pkg.db"
    path.unlink(missing_ok=True)
    db = sqlite3.connect(path)
    db.execute("CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT)")
    db.executemany("INSERT INTO meta VALUES (?, ?)", [
        ("id", PKG_ID), ("version", str(PACKAGE_VERSION)), ("title", TITLE),
        ("description", "Bhāvanā Vandanā, Book of Devotion (Bhavana Society), Pāḷi with English"),
        ("format", str(PACKAGE_FORMAT)),
    ])
    db.execute("CREATE TABLE commands (seq INTEGER PRIMARY KEY, "
               "phase TEXT NOT NULL DEFAULT 'install', op TEXT NOT NULL, target TEXT, arg TEXT)")
    db.execute('CREATE TABLE pages ("bookid" TEXT, "page" INTEGER, "content" TEXT, "paranum" TEXT)')
    for table in ("books", "category", "tocs"):
        db.execute(f"CREATE TABLE {table} {SCHEMA[table]}")
    db.execute("INSERT INTO books VALUES (?,?,?,?,?,?,?,0)",
               (BOOK_ID, "annya", CATEGORY[0], TITLE, 1, len(contents), len(contents)))
    db.execute("INSERT INTO category VALUES (?,?,?,0)", CATEGORY)
    db.executemany("INSERT INTO pages VALUES (?,?,?,?)",
                   [(BOOK_ID, i, c, "") for i, c in enumerate(contents, start=1)])
    db.executemany("INSERT INTO tocs VALUES (?,?,?,?)", [(BOOK_ID, name, "title", page) for name, page in toc])
    owned = [f"DELETE FROM main.pages WHERE bookid = '{BOOK_ID}'",
             f"DELETE FROM main.tocs WHERE book_id = '{BOOK_ID}'",
             f"DELETE FROM main.books WHERE id = '{BOOK_ID}'"]
    steps = [("install", "sql", None, f"CREATE TABLE IF NOT EXISTS main.{t} {flat(c)}") for t, c in SCHEMA.items()]
    steps += [("install", "sql", None, s) for s in owned]
    steps += [("install", "copy", f"main.{t}", t) for t in ("category", "books", "pages", "tocs")]
    steps += [("remove", "sql", None, s) for s in owned]
    db.executemany("INSERT INTO commands (phase, op, target, arg) VALUES (?,?,?,?)", steps)
    db.commit()
    db.execute("VACUUM")
    db.close()
    zip_path = out / f"{PKG_ID}.pkg.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        z.write(path, path.name)
    return zip_path


def pali_words(db_dir: Path):
    """Known Pāḷi forms: DPD inflections and every word of the ePitaka Pāḷi."""
    known = set()
    t = sqlite3.connect(db_dir / "tipitaka_pali.db")
    known.update(r[0] for r in t.execute("SELECT inflection FROM dpd_inflections_to_headwords"))
    e = sqlite3.connect(db_dir / "epitaka.db")
    for (s,) in e.execute("SELECT pali FROM sentences"):
        known.update(re.findall(r"[^\W\d_]+", re.sub(r"<[^>]+>", " ", s or "").lower()))
    return known


def main() -> None:
    args = sys.argv[1:]
    words_dir = None
    if "--words" in args:
        i = args.index("--words")
        words_dir = Path(args[i + 1])
        del args[i:i + 2]
    pdf, out = Path(args[0]), Path(args[1])
    out.mkdir(parents=True, exist_ok=True)
    pages = read_pdf(pdf)

    english = set(Path("/usr/share/dict/words").read_text().lower().split())
    pali = pali_words(words_dir) if words_dir else set()
    for blocks in pages.values():
        for b in blocks:
            for line in b:
                line["t"] = join_split_words(line["t"], lambda w: w in english or w in pali)

    seen: list[str] = []
    contents, toc = build_pages(pages, seen)
    zip_path = write_package(contents, toc, out)
    print(f"{len(contents)} pages, {len(toc)} headings -> {zip_path} ({zip_path.stat().st_size // 1024} KB)")
    (out / "joined_words.txt").write_text("\n".join(JOINED), encoding="utf-8")
    if pali:
        unknown: dict[str, int] = {}
        for t in seen:
            for w in re.findall(r"[^\W\d_]+", fix_pali(t).lower()):
                if w not in pali:
                    unknown[w] = unknown.get(w, 0) + 1
        (out / "pali_lines.txt").write_text("\n".join(seen), encoding="utf-8")
        (out / "unknown_pali.txt").write_text(
            "\n".join(f"{n}\t{w}" for w, n in sorted(unknown.items(), key=lambda x: -x[1])), encoding="utf-8")
        print(f"{len(unknown)} Pāḷi words not in DPD or ePitaka -> {out / 'unknown_pali.txt'}")


if __name__ == "__main__":
    main()
