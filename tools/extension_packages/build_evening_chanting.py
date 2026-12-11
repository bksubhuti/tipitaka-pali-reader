#!/usr/bin/env python3
"""Build two evening chanting books as extension packages.

    python3 build_evening_chanting.py <nissarana.pdf> <nauyana.epub> <out folder>

* Nissarana Vanaya Evening Chanting, from a PDF. Ghostscript (`gs`) gives the
  text line by line; a page of the PDF is a page of the book. Each line is
  told Pāḷi or English by build_chanting_books.language(); wrapped lines are
  joined back. Headings are listed by hand (HEADINGS_NISSARANA).
* Nā-Uyana Evening Chanting, from an epub. Bold text is Pāḷi, plain is
  English; each chapter file is a page, the front matter is split into
  foreword, pronunciation and preliminary chanting, and the end notes become
  a last "Notes" page (the note numbers stay in the text as superscripts).

Both are marked as the other chanting packages are: Pāḷi in
`<span class="palitext">` (ṁ written ṃ), English in
`<span class="translation_text" lang="en">`.
"""

import html
import re
import sqlite3
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from build_chanting_books import SCHEMA, flat, language, wrap  # noqa: E402

PACKAGE_FORMAT = 1
PACKAGE_VERSION = 1
CATEGORY = ("annya_chant", "Chanting", "annya")

def esc(s: str) -> str:
    return html.escape(s, quote=False)


def pali_fix(s: str) -> str:
    """Letters from Sinhala-roman fonts, written as the converters expect."""
    return (s.replace("ē", "e").replace("ō", "o").replace("Ē", "E").replace("Ō", "O")
            .replace("ņ", "ṇ").replace("ļ", "ḷ").replace("ț", "ṭ"))


def para(text: str, lang: str | None) -> str:
    inner = esc(pali_fix(text) if lang == "pi" else text)
    return f"<p>{wrap(inner, lang)}</p>"


ENGLISH_HEADINGS = ("Paying respect", "Paying respects", "Protective Chant",
                    "Short Silent", "Sharing", "Aspirations", "Evening Chanting", "Notes",
                    "PĀḶI PRONUNCIATION")


def heading(text: str, level: int = 2) -> str:
    """'Pāḷi : English', 'Pāḷi (English)', 'ENGLISH (Pāḷi)': each part marked."""
    m = re.match(r"^(.*?)\s*(\(.*\)|[:–-]\s.*)$", text)
    parts = [m[1], m[2]] if m and m[1] else [text]
    out = []
    for p in parts:
        lead = re.match(r"^([(:–\-\s\d.]*)(.*?)([)\s:.]*)$", p)
        body = lead[2]
        lang = "en" if body.startswith(ENGLISH_HEADINGS) else language(body)
        if lang == "pi":
            body = pali_fix(body)
        out.append(lead[1] + wrap(esc(body), lang) + lead[3])
    return f"<h{level}>{' '.join(out)}</h{level}>"


# ---------------------------------------------------------------- Nissarana

# heading line(s) as they stand in the PDF -> (level, toc type)
HEADINGS_NISSARANA = {
    "Ārādhanā: Invitation": 3,
    "Padīpa Pūjā :  Offering of lamps": 3,
    "Sugandha Pūjā : Offering of incense": 3,
    "Puppha Pūjā : Offering of Flowers": 3,
    "Pānīya Pūjā : Offering of Drinks": 3,
    "Gilāna paccaya : Offering of medicines": 3,
    "Buddha Vandanā (Homage to the Buddha)": 3,
    "Dhamma Vandanā (Homage to the Dhamma)": 3,
    "Saṅgha Vandanā (Homage to the Saṅgha)": 3,
    "Cetiya Vandanā : Homage to the three main objects of veneration": 3,
    "Bodhi Vandanā : Salutation to the Bodhi Tree:": 3,
    "Protective Chanting": 2,
    "Ratana Sutta – The Discourse on the Jewels": 3,
    "Karaṇīya metta Sutta - The discourse on practicing loving-kindness": 3,
    "Mora Paritta – The Peacock": 3,
    "Khaṇḍa Paritta : Protction from Snakes": 3,
    "Paying respect to Seven Sammā Sambuddhas": 3,
    "Protective Chants": 3,
    "Short Silent meditation": 2,
    "Sharing of merits": 2,
    "Sharing merits to Bodhisatta Metteyya": 3,
    "Paying respects to Most venerable Mātara Srī Ñānārāma Mahā Thero": 3,
    "Aspirations": 3,
    "Puññānumodana & accaya vivaraṇa": 3,
    "Sharing of merits and revealing transgression": 3,
}


def nissarana_pages(pdf: Path) -> list[list[tuple]]:
    """[[('h', level, text) | ('p', lang, text)], ...] one list per PDF page."""
    with tempfile.TemporaryDirectory() as tmp:
        txt = Path(tmp) / "out.txt"
        subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=txtwrite",
                        f"-sOutputFile={txt}", str(pdf)], check=True)
        lines = txt.read_text(encoding="utf-8").splitlines()

    pages, blocks = [], []
    heads = {re.sub(r"\s+", " ", k): v for k, v in HEADINGS_NISSARANA.items()}
    pending = None  # a heading that runs over two lines
    prev = None     # (lang, raw line) of the block still open for joining
    for raw in lines:
        line = raw.strip()
        norm = re.sub(r"\s+", " ", line)
        if re.fullmatch(r"\d+", line):          # page number: page ends
            pages.append(blocks)
            blocks, prev = [], None
            continue
        if not line or set(line) <= {"="}:
            prev = None
            continue
        if pending:
            norm = pending + ("" if pending.endswith("-") else " ") + norm
            pending = None
        if norm in heads:
            blocks.append(("h", heads[norm], norm))
            prev = None
            continue
        if any(k.startswith(norm + " ") or k.startswith(norm) and k != norm
               and len(norm) > 20 for k in heads):
            pending = norm
            continue
        lang = language(norm) or "en"
        indent = len(raw) - len(raw.lstrip())
        # a wrapped line: same indent, and the one before was long or broke
        # inside a word. It keeps the language of the line it continues.
        if (prev and prev[0] == indent and
                (len(prev[1]) >= 72 or re.search(r"\w-$", prev[1]))):
            kind, plang, text = blocks[-1]
            joiner = "" if re.search(r"\w-$", text) and lang == "pi" else " "
            blocks[-1] = (kind, plang, text + joiner + norm)
            prev = (indent, raw.rstrip())
            continue
        blocks.append(("p", lang, norm))
        prev = (indent, raw.rstrip())
    if blocks:
        pages.append(blocks)
    return pages


def render_blocks(blocks: list[tuple]) -> str:
    out = []
    for kind, a, text in blocks:
        out.append(heading(text, a) if kind == "h" else para(text, a))
    return "".join(out)


# ---------------------------------------------------------------- Nā-Uyana

NS = "{http://www.w3.org/1999/xhtml}"
# small capitals the epub runs together
JOINED = {"THEPEACOCK'S": "THE PEACOCK'S", "[DEITY'S]PROTECTION": "[DEITY'S] PROTECTION",
          "SUN[": "SUN [", "GREATKASSAPATHERAFACTORSOFAWAKENING":
          "GREAT KASSAPA THERA FACTORS OF AWAKENING", "DAILYREFLECTIONS": "DAILY REFLECTIONS",
          "MERITS'WITH": "MERITS' WITH"}
SINHALA = re.compile(r"Svāmīni Bhāgyavatun")


def local(el) -> str:
    return el.tag.replace(NS, "")


def is_bold(el) -> bool:
    return "bold" in (el.get("class") or "").split()


def inline(el, bold_chars: list, notes: bool = True) -> str:
    """The element's text, escaped, with note links as <sup>n</sup>.
    Counts bold and plain characters into bold_chars [bold, plain]."""
    parts = []

    def walk(e, bold):
        bold = bold or is_bold(e)
        if local(e) == "a" and (e.get("href") or "").find("#filepos") >= 0:
            n = "".join(e.itertext()).strip()
            if n.isdigit() and notes:
                parts.append(f"<sup>{n}</sup>")
            if e.tail:
                add(e.tail, bold_outer[-1])
            return
        if e.text:
            add(e.text, bold)
        bold_outer.append(bold)
        for c in e:
            walk(c, bold)
            if c.tail and local(c) != "a":
                add(c.tail, bold)
        bold_outer.pop()

    def add(t, bold):
        t = t.replace("Ý", "–").replace("\xa0", " ")
        parts.append(esc(t))
        n = len(t.strip())
        bold_chars[0 if bold else 1] += n

    bold_outer = [False]
    walk(el, False)
    return re.sub(r"\s+", " ", "".join(parts)).strip()


def caps_heading(text: str) -> bool:
    plain_text = re.sub(r"<[^>]+>|\([^)]*\)|\[[^\]]*\]|[\d.']", "", html.unescape(text))
    letters = [c for c in plain_text if c.isalpha()]
    return len(letters) >= 4 and sum(c.isupper() for c in letters) / len(letters) > 0.85


def nauyana_pages(epub: Path) -> list[tuple[str, list[str], str]]:
    """[(page html, [(toc level, toc text)], first heading)]"""
    z = zipfile.ZipFile(epub)
    ncx = z.read("toc.ncx").decode("utf-8")
    toc_titles = [html.unescape(t).replace("Ý", "–")
                  for t in re.findall(r"<text>([^<]*)</text>", ncx)]
    # small-capital headings lose their spaces: find the TOC wording
    by_letters = {}
    for t in toc_titles:
        t = re.sub(r"\s+\d+$", "", re.sub(r"\s+", " ", t)).strip()
        by_letters[re.sub(r"[^\w]", "", t).upper()] = t

    files = sorted(n for n in z.namelist() if re.match(r"index_split_\d+\.html", n))
    pages: list[list[str]] = []
    notes: list[str] = []
    for name in files:
        root = ET.fromstring(z.read(name))
        body = root.find(f"{NS}body")
        page: list[str] = []
        skip_toc = False
        for el in body.iter():
            tag = local(el)
            if tag == "li":
                bc = [0, 0]
                notes.append(f'<p><sup>{el.get("value")}</sup> '
                             f'{wrap(inline(el, bc), "en")}</p>')
                continue
            if tag == "table":
                rows = []
                for tr in el.iter(f"{NS}tr"):
                    cells = [inline(td, [0, 0], notes=False) for td in tr
                             if local(td) in ("td", "th")]
                    rows.append("<tr>" + "".join(
                        f'<td style="padding:0 .6em">{c}</td>' for c in cells) + "</tr>")
                page.append(("p", "<table>" + "".join(rows) + "</table>"))
                continue
            if tag not in ("p", "blockquote") or _inside(el, body, ("li", "table")):
                continue
            if tag == "blockquote" and _has_child(el, ("p",)):
                continue
            bc = [0, 0]
            text = inline(el, bc)
            words = html.unescape(re.sub(r"<[^>]+>", "", text)).strip()
            cls = el.get("class") or ""
            if not words or words in ("X", "x") or cls == "calibre_12":
                continue
            if words == "Table of Contents":
                skip_toc = True
                continue
            if skip_toc:
                if el.find(f".//{NS}a") is not None:
                    continue
                skip_toc = False
            if name.endswith("000.html") and words in ("FOREWORD", "PĀḶI PRONUNCIATION",
                                                       "EVENING CHANTING"):
                pages.append(page)
                page = []
            if caps_heading(text) and len(words) < 200 and page and page[-1][0] == "h" \
                    and re.search(r"\b(THE|FOR|AND|OF|TO|IN|WITH)$", page[-1][1]):
                # a heading that runs over two lines
                page[-1] = ("h", page[-1][1] + " " + re.sub(r"<sup>\d+</sup>", "", html.unescape(text)))
                continue
            if caps_heading(text) and len(words) < 200:
                key = re.sub(r"[^\w]", "", re.sub(r"<sup>\d+</sup>", "", text)).upper()
                key = key.replace("Ý", "")
                nice = by_letters.get(key) or re.sub(r"<sup>\d+</sup>", "", html.unescape(text))
                nice = re.sub(r"\s+", " ", re.sub(r"(\S)\(", r"\1 (", nice))
                for joined, spaced in JOINED.items():
                    nice = nice.replace(joined, spaced)
                # "(Karaṇīya-Metta-Sutta)" on its own line belongs to the heading
                page.append(("h", nice))
                continue
            if re.fullmatch(r"\([^)]*\)(<sup>\d+</sup>)?", text) and page and page[-1][0] == "h":
                page[-1] = ("h", page[-1][1] + " " + re.sub(r"<sup>\d+</sup>", "", html.unescape(text)))
                continue
            lang = "pi" if bc[0] > bc[1] else "en"
            if SINHALA.search(words):
                lang = None
            if lang == "pi":
                text = pali_fix(text)
            page.append(("p", f"<p>{wrap(text, lang)}</p>"))
        if name.endswith("000.html"):
            pages.append(page)   # the title page, split off below
        else:
            pages.append(page)

    # front matter: [before FOREWORD] [FOREWORD…] [PRONUNCIATION…] [EVENING CHANTING…]
    out = []
    for blocks in pages:
        if not blocks:
            continue
        out.append(blocks)
    title_page = out.pop(0)  # title page lines: dropped, the book title says it
    del title_page
    result = []
    for blocks in out:
        htmls, tocs = [], []
        for b in blocks:
            if b[0] == "h":
                level = 2 if not tocs else 3
                htmls.append(heading(b[1], level))
                tocs.append(b[1])
            else:
                htmls.append(b[1])
        result.append(("".join(htmls), tocs))
    if notes:
        result.append(("<h2>Notes</h2>" + "".join(notes), ["Notes"]))
    return result


def _inside(el, body, tags) -> bool:
    parent = {c: p for p in body.iter() for c in p}
    p = parent.get(el)
    while p is not None:
        if local(p) in tags:
            return True
        p = parent.get(p)
    return False


def _has_child(el, tags) -> bool:
    return any(local(c) in tags for c in el.iter() if c is not el)


# ---------------------------------------------------------------- package


def write_package(out: Path, pkg_id: str, book_id: str, title: str,
                  pages: list[str], tocs: list[tuple[str, str, int]], note: str) -> Path:
    path = out / f"{pkg_id}.pkg.db"
    path.unlink(missing_ok=True)
    db = sqlite3.connect(path)
    db.execute("CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT)")
    db.executemany("INSERT INTO meta VALUES (?, ?)", [
        ("id", pkg_id), ("version", str(PACKAGE_VERSION)), ("title", title),
        ("description", note), ("format", str(PACKAGE_FORMAT))])
    db.execute("CREATE TABLE commands (seq INTEGER PRIMARY KEY, "
               "phase TEXT NOT NULL DEFAULT 'install', op TEXT NOT NULL, target TEXT, arg TEXT)")
    db.execute('CREATE TABLE pages ("bookid" TEXT, "page" INTEGER, "content" TEXT, "paranum" TEXT)')
    for t in ("books", "category", "tocs"):
        db.execute(f"CREATE TABLE {t} {SCHEMA[t]}")
    db.execute("INSERT INTO books VALUES (?,?,?,?,?,?,?,0)",
               (book_id, "annya", CATEGORY[0], title, 1, len(pages), len(pages)))
    db.execute("INSERT INTO category VALUES (?,?,?,0)", CATEGORY)
    db.executemany("INSERT INTO pages VALUES (?,?,?,?)",
                   [(book_id, i + 1, c, "") for i, c in enumerate(pages)])
    db.executemany("INSERT INTO tocs VALUES (?,?,?,?)",
                   [(book_id, name, kind, page) for name, kind, page in tocs])
    owned = [f"DELETE FROM main.pages WHERE bookid = '{book_id}'",
             f"DELETE FROM main.tocs WHERE book_id = '{book_id}'",
             f"DELETE FROM main.books WHERE id = '{book_id}'"]
    steps = [("install", "sql", None, f"CREATE TABLE IF NOT EXISTS main.{t} {flat(c)}")
             for t, c in SCHEMA.items()]
    steps += [("install", "sql", None, s) for s in owned]
    steps += [("install", "copy", f"main.{t}", t) for t in ("category", "books", "pages", "tocs")]
    steps += [("remove", "sql", None, s) for s in owned]
    db.executemany("INSERT INTO commands (phase, op, target, arg) VALUES (?,?,?,?)", steps)
    db.commit()
    db.execute("VACUUM")
    db.close()
    zip_path = out / f"{pkg_id}.pkg.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        z.write(path, path.name)
    return zip_path


def toc_text(h: str) -> str:
    return re.sub(r"\s+", " ", h).strip()


def main() -> None:
    pdf, epub, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)

    # Nissarana
    title = "Nissarana Vanaya Evening Chanting"
    ps = nissarana_pages(pdf)
    pages, tocs = [], [("Homage (Namo tassa)", "title", 1)]
    for i, blocks in enumerate(ps):
        if i == 0:
            blocks = [("h", 2, "Evening Chanting")] + blocks
        pages.append(render_blocks(blocks))
        for kind, level, text in blocks:
            if kind == "h" and text != "Evening Chanting":
                tocs.append((toc_text(text), "chapter" if level == 2 else "title", i + 1))
    z = write_package(out, "chant_nissarana", "annya_chant_nissarana", title, pages, tocs,
                      "Nissarana Vanaya evening chanting, Pāḷi with English")
    report("chant_nissarana", pages, tocs, z)

    # Nā-Uyana
    title = "Nā-Uyana Evening Chanting"
    pages, tocs = [], []
    for i, (content, heads) in enumerate(nauyana_pages(epub)):
        pages.append(content)
        for j, h in enumerate(heads):
            tocs.append((toc_text(h), "chapter" if j == 0 else "title", i + 1))
    z = write_package(out, "chant_nauyana", "annya_chant_nauyana", title, pages, tocs,
                      "Nā-Uyana Āraṇya evening chanting, Pāḷi with English")
    report("chant_nauyana", pages, tocs, z)


def report(pkg_id, pages, tocs, z):
    joined = "".join(pages)
    print(f"{pkg_id}: {len(pages)} pages, {len(tocs)} toc, "
          f"Pāḷi {joined.count('palitext')}, English {joined.count('translation_text')}, "
          f"{z.stat().st_size / 1000:.0f} KB")


if __name__ == "__main__":
    main()
