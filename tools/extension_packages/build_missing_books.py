"""
Builds the extension package that adds ePitaka books TPR has no pages for.

ePitaka carries 67 books TPR cannot open: they have sentences in epitaka.db
but no rows in tpr_extension.db's page_break, so no book in the library, no
pages, no search and no links. Most of them have printed Myanmar page
numbers in VRI's XML (github.com/VipassanaTech/tipitaka-xml, romn/*.xml), and
ePitaka's para_id is the position of the <p> element in that same file, so the
pages can be carried across exactly.

The output is a package database the app installs as it is (see
lib/services/extensions/extension_package.dart): a `meta` table, a `commands`
table of steps to run, and the data those steps copy.

    python build_missing_books.py --epitaka epitaka.db --tpr tipitaka_pali.db \
        --vri path/to/tipitaka-xml/romn --out missing_books.pkg.db [--books Moh,...]

It also writes the zip to publish, missing_books.pkg.zip; the app knows a
package in a zip by the .pkg.db ending.

Every input is opened read-only. Word offsets are counted with the migration's
one tokenizer, tools/epitaka_migration/pali_text.py, as every other page
offset in TPR is.
"""

import argparse
import bisect
import difflib
import os
import re
import sqlite3
import sys
import urllib.request
import zipfile

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'epitaka_migration'))
from pali_text import tokenize  # noqa: E402

PACKAGE_ID = 'missing_books'
PACKAGE_VERSION = 2

VRI_URL = ('https://raw.githubusercontent.com/VipassanaTech/tipitaka-xml/'
           'main/romn/{}.xml')

# Words to a made-up page, for a book with no printed page numbers: about
# what a Myanmar page holds (Mohavicchedanī 142, Jātaka-aṭṭhakathā 198).
SYNTH_WORDS = 170

# The books this package adds, in library order: ePitaka id, TPR id, basket,
# category, the name the library shows, and its sort order (a book printed in
# several volumes takes the next numbers too, so leave room). The Abhidhamma
# handbooks first; they are core study texts beside the Saṅgaha. They are in
# the shipped databases since version 62; the rest since 64.
BOOKS = [
    ('Abhidh-av', 'tika_bi_06', 'tika', 'bi', 'abhidhammāvatāro', 1541),
    ('Abhidh-av-pt', 'tika_bi_07', 'tika', 'bi', 'abhidhammāvatāra-purāṇaṭīkā', 1542),
    ('Abhidh-av-nt', 'tika_bi_08', 'tika', 'bi', 'abhidhammāvatāra-abhinavaṭīkā', 1543),
    ('Namar-p', 'tika_bi_09', 'tika', 'bi', 'nāmarūpaparicchedo', 1545),
    ('Abhidh-av-vinich', 'tika_bi_10', 'tika', 'bi', 'paramatthavinicchayo', 1546),
    ('Abhidh-av-sacc', 'tika_bi_11', 'tika', 'bi', 'saccasaṅkhepo', 1547),
    ('AbhMāt', 'tika_bi_12', 'tika', 'bi', 'abhidhammamātikāpāḷi', 1548),
    ('Moh', 'tika_bi_13', 'tika', 'bi', 'mohavicchedanī', 1549),

    # Jātaka-ṭīkā: in ePitaka, not in VRI, no printed pages. Beside the
    # other Khuddaka ṭīkās, before the Netti ṭīkās (1470).
    ('Ja-ṭ-i', 'tika_ku_zat_01', 'tika', 'ku', 'jātakaṭīkā (pa)', 1461),
    ('Ja-ṭ-ii', 'tika_ku_zat_02', 'tika', 'ku', 'jātakaṭīkā (du)', 1462),
    ('Ja-ṭ-iii', 'tika_ku_zat_03', 'tika', 'ku', 'jātakaṭīkā (ta)', 1463),
    ('Ja-ṭ-iv', 'tika_ku_zat_04', 'tika', 'ku', 'jātakaṭīkā (ca)', 1464),
    ('Ja-ṭ-v', 'tika_ku_zat_05', 'tika', 'ku', 'jātakaṭīkā (pañca)', 1465),

    # Beside the books of their kind already in Añña.
    ('Vism-nid', 'annya_bi_08', 'annya', 'annya_bi', 'visuddhimagganidānakathā', 1645),
    ('Anudīp', 'annya_ledi_01', 'annya', 'annya_ledi', 'anudīpanīpāṭha', 1950),
    ('Paṭṭhuddes', 'annya_ledi_02', 'annya', 'annya_ledi', 'paṭṭhānuddesadīpanīpāṭha', 1955),
    ('Bālāv', 'annya_sadda_18', 'annya', 'annya_sadda', 'bālāvatāra', 1871),

    # ePitaka's own Añña groups, in VRI's file order.
    ('DN-pv', 'annya_pv_01', 'annya', 'annya_pv', 'dīghanikāya-pucchāvissajjanā', 1900),
    ('MN-pv', 'annya_pv_02', 'annya', 'annya_pv', 'majjhimanikāya-pucchāvissajjanā', 1905),
    ('SN-pv', 'annya_pv_03', 'annya', 'annya_pv', 'saṃyuttanikāya-pucchāvissajjanā', 1910),
    ('AN-pv', 'annya_pv_04', 'annya', 'annya_pv', 'aṅguttaranikāya-pucchāvissajjanā', 1915),
    ('Vin-pv', 'annya_pv_05', 'annya', 'annya_pv', 'vinayapiṭaka-pucchāvissajjanā', 1920),
    ('Abh-pv', 'annya_pv_06', 'annya', 'annya_pv', 'abhidhammapiṭaka-pucchāvissajjanā', 1925),
    ('Att-pv', 'annya_pv_07', 'annya', 'annya_pv', 'aṭṭhakathā-pucchāvissajjanā', 1930),

    ('Nāmakkp', 'annya_vandana_01', 'annya', 'annya_vandana', 'namakkārapāḷi', 2000),
    ('Nāmakkṭ', 'annya_vandana_02', 'annya', 'annya_vandana', 'namakkāraṭīkā', 2002),
    ('MhPaṇām', 'annya_vandana_03', 'annya', 'annya_vandana', 'mahāpaṇāmapāṭha', 2004),
    ('Vāsamāl', 'annya_vandana_04', 'annya', 'annya_vandana', 'vāsamālinī', 2006),
    ('Tigumb', 'annya_vandana_05', 'annya', 'annya_vandana', 'tigumbacetiyathomanā', 2008),
    ('LakkhBudth', 'annya_vandana_06', 'annya', 'annya_vandana', 'lakkhaṇātobuddhathomanā', 2010),
    ('Sutvan', 'annya_vandana_07', 'annya', 'annya_vandana', 'suttavandanā', 2012),
    ('Jinal', 'annya_vandana_08', 'annya', 'annya_vandana', 'jinālaṅkāra', 2014),
    ('Kamal', 'annya_vandana_09', 'annya', 'annya_vandana', 'kamalāñjali', 2016),
    ('Pajjm', 'annya_vandana_10', 'annya', 'annya_vandana', 'pajjamadhu', 2018),
    ('Buddhaguṇ', 'annya_vandana_11', 'annya', 'annya_vandana', 'buddhaguṇagāthāvalī', 2020),

    ('Cūḷgv', 'annya_vamsa_01', 'annya', 'annya_vamsa', 'cūḷaganthavaṃsa', 2100),
    ('Sas', 'annya_vamsa_02', 'annya', 'annya_vamsa', 'sāsanavaṃsappadīpikā', 2102),
    ('Mhv', 'annya_vamsa_03', 'annya', 'annya_vamsa', 'mahāvaṃsa', 2104),

    ('Kavid', 'annya_niti_01', 'annya', 'annya_niti', 'kavidappaṇanīti', 2200),
    ('Nītim', 'annya_niti_02', 'annya', 'annya_niti', 'nītimañjarī', 2202),
    ('Dhammn', 'annya_niti_03', 'annya', 'annya_niti', 'dhammanīti', 2204),
    ('Mhran', 'annya_niti_04', 'annya', 'annya_niti', 'mahārahanīti', 2206),
    ('Lokan', 'annya_niti_05', 'annya', 'annya_niti', 'lokanīti', 2208),
    ('Suttn', 'annya_niti_06', 'annya', 'annya_niti', 'suttantanīti', 2210),
    ('Vasala', 'annya_niti_07', 'annya', 'annya_niti', 'vasalasutta', 2212),
    ('Sūrn', 'annya_niti_08', 'annya', 'annya_niti', 'sūrassatīnīti', 2214),
    ('Cāṇn', 'annya_niti_09', 'annya', 'annya_niti', 'cāṇakyanītipāḷi', 2218),
    ('Narad', 'annya_niti_10', 'annya', 'annya_niti', 'naradakkhadīpanī', 2220),
    ('Catur', 'annya_niti_11', 'annya', 'annya_niti', 'caturārakkhadīpanī', 2222),

    ('Rasav', 'annya_pakinnaka_01', 'annya', 'annya_pakinnaka', 'rasavāhinī', 2300),
    ('Sīmav', 'annya_pakinnaka_02', 'annya', 'annya_pakinnaka', 'sīmavisodhanī', 2302),
    ('Vessg', 'annya_pakinnaka_03', 'annya', 'annya_pakinnaka', 'vessantarāgīti', 2304),

    ('MoggVutt', 'annya_sihala_01', 'annya', 'annya_sihala', 'moggallānavuttivivaraṇapañcikā', 2400),
    ('Thup', 'annya_sihala_02', 'annya', 'annya_sihala', 'thūpavaṃsa', 2402),
    ('Dat.h', 'annya_sihala_03', 'annya', 'annya_sihala', 'dāṭhāvaṃsa', 2404),
    ('Dhātpvil', 'annya_sihala_04', 'annya', 'annya_sihala', 'dhātupāṭhavilāsinī', 2406),
    ('Dhātv', 'annya_sihala_05', 'annya', 'annya_sihala', 'dhātuvaṃsa', 2408),
    ('Hattv', 'annya_sihala_06', 'annya', 'annya_sihala', 'hatthavanagallavihāravaṃsa', 2410),
    ('Jina-c', 'annya_sihala_07', 'annya', 'annya_sihala', 'jinacarita', 2412),
    ('Jinvdīp', 'annya_sihala_08', 'annya', 'annya_sihala', 'jinavaṃsadīpanī', 2414),
    ('Tel', 'annya_sihala_09', 'annya', 'annya_sihala', 'telakaṭāhagāthā', 2416),
    ('Mil-t', 'annya_sihala_10', 'annya', 'annya_sihala', 'milindaṭīkā', 2418),
    ('Padamañj', 'annya_sihala_11', 'annya', 'annya_sihala', 'padamañjarī', 2420),
    ('Padsādh', 'annya_sihala_12', 'annya', 'annya_sihala', 'padasādhana', 2422),
    ('Saddbind', 'annya_sihala_13', 'annya', 'annya_sihala', 'saddabindupakaraṇa', 2424),
    ('Dhatup', 'annya_sihala_14', 'annya', 'annya_sihala', 'kaccāyanadhātumañjūsā', 2426),
    ('Samantak', 'annya_sihala_15', 'annya', 'annya_sihala', 'samantakūṭavaṇṇanā', 2428),
]

# Library groups the books above need that the database does not have:
# ePitaka's names for its Añña collections. Sort orders after byākaraṇādi.
CATEGORIES = [
    ('annya_pv', 'saṅgāyana-pucchā vissajjanā', 'annya', 110),
    ('annya_ledi', 'leḍī sayāḍo gantha-saṅgaho', 'annya', 120),
    ('annya_vandana', 'buddha-vandanā gantha-saṅgaho', 'annya', 130),
    ('annya_vamsa', 'vaṃsa-gantha-saṅgaho', 'annya', 140),
    ('annya_niti', 'nīti-gantha-saṅgaho', 'annya', 150),
    ('annya_pakinnaka', 'pakiṇṇaka-gantha-saṅgaho', 'annya', 160),
    ('annya_sihala', 'sīhaḷa-gantha-saṅgaho', 'annya', 170),
]

# Where ePitaka's paragraph ids stop being the <p> positions of the VRI file:
# from VRI paragraph `start` on, ePitaka's id is `shift` higher. ePitaka
# gives Sāsanavaṃsappadīpikā's title line twice (paragraphs 2 and 3).
PARA_SHIFTS = {'e0702n.nrf': [(3, 1)]}

# Misprinted page numbers in VRI, corrected where only one number fits:
# (file, paragraph, edition, printed) -> page. Others that do not fit
# (Vasala's "10" between 102 and 105, Sūrassatī's "17" between 173 and 182)
# are dropped by the order check, and their text stays on the page before.
PAGE_FIXES = {('e0105n.nrf', 144, 'M', 1): 10}

PARA_RE = re.compile(r'<p\b([^>]*)>(.*?)</p>', re.S)
REND_RE = re.compile(r'rend="([^"]*)"')
PB_RE = re.compile(r'<pb ed="([A-Z])" n="(\d+)\.(\d+)"\s*/>')


def read_vri(vri_dir, name):
    """The paragraphs of one VRI file, in order: (rend, body)."""
    path = os.path.join(vri_dir, name + '.xml')
    if not os.path.exists(path):
        os.makedirs(vri_dir, exist_ok=True)
        print('downloading', name)
        urllib.request.urlretrieve(VRI_URL.format(name), path)
    raw = open(path, 'rb').read()
    text = raw.decode('utf-16') if raw[:2] in (b'\xff\xfe', b'\xfe\xff') \
        else raw.decode('utf-8')
    out = []
    for attrs, body in PARA_RE.findall(text):
        m = REND_RE.search(attrs)
        out.append((m.group(1) if m else '', body))
    return out


def markers_in(body):
    """Each page marker in a paragraph: (edition, vol, page, word offset)."""
    out = []
    pos = 0
    words = 0
    for m in PB_RE.finditer(body):
        words += len(tokenize(PB_RE.sub(' ', body[pos:m.start()])))
        pos = m.end()
        out.append((m.group(1), int(m.group(2)), int(m.group(3)), words))
    return out


class Paragraph:
    """One ePitaka paragraph: its sentences' tokens, for placing offsets."""

    def __init__(self, para_id, lines):
        self.para_id = para_id
        self.lines = lines  # [(line_id, tokens)]
        self.words = [w for _, toks in lines for w in toks]

    def place(self, offset):
        """(line_id, word_index) of word [offset] of the paragraph."""
        for line_id, toks in self.lines:
            if offset < len(toks):
                return line_id, offset
            offset -= len(toks)
        line_id, toks = self.lines[-1]
        return line_id, len(toks)


def map_offset(vri_words, epi_words, offset):
    """Where word [offset] of the VRI paragraph falls in ePitaka's, and
    whether it fell inside text the two agree on."""
    if vri_words == epi_words:
        return offset, True
    sm = difflib.SequenceMatcher(None, vri_words, epi_words, autojunk=False)
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if offset < i2 or (offset == i2 and tag == 'equal' and i2 == len(vri_words)):
            if tag == 'equal':
                return j1 + (offset - i1), True
            # Inside a stretch the two word differently: the start of the
            # matching stretch, which is a word or two off at most.
            return min(j1 + (offset - i1), max(j2 - 1, j1)), False
    return len(epi_words), offset == len(vri_words)


def synth_pages(order, epi_paras):
    """Pages for a book with no printed page numbers: a new page at the
    first sentence once SYNTH_WORDS words have gone by, or at a paragraph
    once three quarters of that have. (para, line, word, page, exact)."""
    pages = []
    words = 0
    for para_id in order:
        for k, (line_id, toks) in enumerate(epi_paras[para_id].lines):
            if not pages or words >= SYNTH_WORDS or (
                    k == 0 and words >= SYNTH_WORDS * 3 // 4):
                pages.append((para_id, line_id, 0, len(pages) + 1, 0))
                words = 0
            words += len(toks)
    return pages


def build(args):
    epi = sqlite3.connect(f'file:{args.epitaka}?mode=ro', uri=True)
    tpr = sqlite3.connect(f'file:{args.tpr}?mode=ro', uri=True)

    wanted = [b for b in BOOKS if not args.books or b[0] in args.books]
    existing = {r[0] for r in tpr.execute('SELECT id FROM books')}
    for _, tpr_id, *_ in wanted:
        if any(e == tpr_id or e.startswith(tpr_id + '_') for e in existing):
            sys.exit(f'{tpr_id} is already a book in tipitaka_pali.db')

    if os.path.exists(args.out):
        os.remove(args.out)
    out = sqlite3.connect(args.out)
    out.executescript('''
        CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
        CREATE TABLE commands (
            seq INTEGER PRIMARY KEY,
            phase TEXT NOT NULL DEFAULT 'install',  -- install / remove
            op TEXT NOT NULL,                       -- sql / copy / reindex
            target TEXT,
            arg TEXT
        );
        CREATE TABLE books (id TEXT PRIMARY KEY, basket TEXT, category NUMERIC,
            name TEXT, firstpage INTEGER, lastpage INTEGER, pagecount INTEGER,
            sort_order INTEGER);
        CREATE TABLE paragraphs (book_id TEXT, paragraph_number INTEGER,
            page_number INTEGER);
        CREATE TABLE page_break (book_id TEXT NOT NULL, para_id INTEGER NOT NULL,
            line_id INTEGER NOT NULL, tpr_book TEXT NOT NULL,
            tpr_page INTEGER NOT NULL, word_index INTEGER NOT NULL,
            exact INTEGER NOT NULL);
        CREATE TABLE page_mark (book_id TEXT NOT NULL, para_id INTEGER NOT NULL,
            line_id INTEGER NOT NULL, edition TEXT NOT NULL, vol INTEGER,
            page INTEGER, word_index INTEGER NOT NULL, exact INTEGER NOT NULL);
        CREATE TABLE sentence_ext (book_id TEXT NOT NULL,
            para_id INTEGER NOT NULL, line_id INTEGER NOT NULL,
            mypage_word_index INTEGER, glue_state TEXT,
            PRIMARY KEY (book_id, para_id, line_id));
    ''')

    report = []
    vri_cache = {}
    out.execute('CREATE TABLE category (id TEXT PRIMARY KEY, name TEXT, '
                'basket TEXT, sort_order INTEGER)')
    used = {b[3] for b in wanted}
    out.executemany('INSERT INTO category VALUES (?,?,?,?)',
                    [c for c in CATEGORIES if c[0] in used])
    for book, tpr_id, basket, category, name, sort in wanted:
        vri_id = epi.execute('SELECT vri_id FROM books WHERE book_id = ?',
                             (book,)).fetchone()[0] or ''
        vri_name = vri_id  # e.g. abh06t.nrf, published as abh06t.nrf.xml
        if vri_name and vri_name not in vri_cache:
            vri_cache[vri_name] = read_vri(args.vri, vri_name)
        vri = vri_cache.get(vri_name, [])
        # The edition the pages follow: Myanmar where the file has it; the
        # Sinhala-collection files (e12xx) carry only their own edition, O.
        eds = {ed for _, body in vri for ed, *_ in markers_in(body)}
        shifts = PARA_SHIFTS.get(vri_name, [])

        def to_epi(i):
            return i + sum(d for start, d in shifts if i >= start)

        def to_vri(e):
            for start, d in sorted(shifts, reverse=True):
                if e - d >= start:
                    return e - d
            return e
        page_ed = 'M' if 'M' in eds or not eds else sorted(eds)[0]

        paras = {}
        for para_id, line_id, pali in epi.execute(
                'SELECT para_id, line_id, pali FROM sentences WHERE book_id = ? '
                'ORDER BY para_id, line_id', (book,)):
            paras.setdefault(para_id, []).append(
                (line_id, tokenize(pali or '')))
        order = sorted(paras)
        epi_paras = {p: Paragraph(p, lines) for p, lines in paras.items()}

        # Every paragraph of the file holding ePitaka text, whichever book.
        # ePitaka files a paragraph under a neighbouring book now and then
        # (Namar-p's "Namo tassa" is Saccasaṅkhepa's first sentence), so a
        # book can come in runs with other books' text between them.
        owned = {r[0] for r in epi.execute(
            'SELECT DISTINCT s.para_id FROM sentences s JOIN books b '
            'ON b.book_id = s.book_id WHERE b.vri_id = ?', (vri_id,))}
        owned_sorted = sorted(owned)
        others = sorted(owned - set(epi_paras))

        # Walk the file in order, following the Myanmar page, and place
        # every marker that falls in this book. A marker in a paragraph
        # ePitaka folds into the next (a verse number) goes to the start of
        # the paragraph it was folded into.
        first, last = order[0], order[-1]
        marks = []        # (para, line, word, edition, vol, page, exact)
        breaks = []       # (para, line, word, vol, page, exact); page None = unknown
        current = None    # the Myanmar page the text has reached
        previous = None   # the last paragraph of this book seen
        for i, (rend, body) in enumerate(vri, 1):
            e = to_epi(i)  # the ePitaka paragraph this one is
            if e > last:
                break
            found = [(ed, vol, PAGE_FIXES.get((vri_name, i, ed, page), page), at)
                     for ed, vol, page, at in markers_in(body)]
            if e in epi_paras:
                target = e
            elif e not in owned:
                k = bisect.bisect_right(owned_sorted, e)
                target = owned_sorted[k] if k < len(owned_sorted) else None
                if target not in epi_paras:
                    target = None
            else:
                target = None
            if target is None:
                for ed, vol, page, _ in found:
                    if ed == page_ed:
                        current = (vol, page)
                continue

            para = epi_paras[target]
            k = bisect.bisect_right(others, previous) if previous else 0
            if target != previous and (
                    previous is None or
                    (k < len(others) and others[k] < target)):
                # The book starts, or comes back after another's text.
                line = para.lines[0][0]
                breaks.append((target, line, 0) + (current or (None, None))
                              + (1, True))
            previous = target
            if target == e:
                vri_words = tokenize(PB_RE.sub(' ', body))
                for ed, vol, page, at in found:
                    offset, exact = map_offset(vri_words, para.words, at)
                    line, word = para.place(offset)
                    marks.append((e, line, word, ed, vol, page, int(exact)))
                    if ed == page_ed:
                        breaks.append((e, line, word, vol, page, int(exact),
                                       False))
                        current = (vol, page)
            else:
                line = para.lines[0][0]
                for ed, vol, page, _ in found:
                    marks.append((target, line, 0, ed, vol, page,
                                  int(rend == 'hangnum')))
                    if ed == page_ed:
                        breaks.append((target, line, 0, vol, page,
                                       int(rend == 'hangnum'), False))
                        current = (vol, page)

        if not any(not b[6] for b in breaks):
            # No printed page numbers: even pages of about SYNTH_WORDS
            # words, each starting at a sentence, marked inexact.
            pages = synth_pages(order, epi_paras)
            volumes = [(0, pages)]
            report.append(f'{book}: no printed page numbers, '
                          f'{len(pages)} made-up pages')
            merged = None
        else:
            merged = []
            # Where the book starts, or comes back, it is on the page the text
            # before it reached, but only if the next marker carries that page
            # on (Moh starts part way down page 95 and 96 follows). A book that
            # starts its own numbering, as each book in abh06t does from 1, is
            # on its own first page.
            resolved = []
            for k, b in enumerate(breaks):
                if b[6]:
                    nxt = next((c for c in breaks[k + 1:] if not c[6]), None)
                    continues = (nxt is not None and b[4] is not None and
                                 nxt[3] == b[3] and nxt[4] == b[4] + 1)
                    if not continues:
                        if nxt is None:
                            continue
                        b = b[:3] + nxt[3:5] + (1, True)
                resolved.append(b[:6])
            for b in resolved:
                if merged and b[3:5] == merged[-1][3:5]:
                    continue
                if merged and b[:3] == merged[-1][:3]:
                    # Two pages starting at one place: the later one wins.
                    merged[-1] = b
                    continue
                merged.append(b)

            # One TPR book per printed volume, as TPR has always split them,
            # so that page numbers are the printed ones.
            volumes = []
            for b in merged:
                if not volumes or volumes[-1][0] != b[3]:
                    volumes.append((b[3], []))
                pages = volumes[-1][1]
                if pages and b[4] <= pages[-1][3]:
                    report.append(f'{book}: page {b[4]} of volume {b[3]} out of '
                                  f'order after {pages[-1][3]}, dropped')
                    continue
                pages.append((b[0], b[1], b[2], b[4], b[5]))

        for para, line, word, ed, vol, page, exact in marks:
            out.execute('INSERT INTO page_mark VALUES (?,?,?,?,?,?,?,?)',
                        (book, para, line, ed, vol, page, word, exact))

        # Verse lines break without opening a prose paragraph.
        for i in order:
            v = to_vri(i)
            rend = vri[v - 1][0] if v <= len(vri) else ''  # none: no VRI
            if rend.startswith('gatha'):
                out.execute('INSERT OR REPLACE INTO sentence_ext '
                            '(book_id, para_id, line_id, glue_state) '
                            'VALUES (?,?,?,?)',
                            (book, i, epi_paras[i].lines[0][0], 'verse'))

        numerals = ['pa', 'du', 'ta', 'ca', 'pañca']
        vripara = [(para_id, int(m.group()))
                   for para_id, v in epi.execute(
                       "SELECT para_id, vripara FROM sentences WHERE book_id = ? "
                       "AND vripara <> '' ORDER BY para_id, line_id", (book,))
                   for m in [re.match(r'\d+', v or '')] if m]
        for k, (vol, pages) in enumerate(volumes):
            split = len(volumes) > 1
            vid = f'{tpr_id}_{k + 1:02d}' if split else tpr_id
            vname = f'{name} ({numerals[k]})' if split else name
            for para, line, word, page, exact in pages:
                out.execute('INSERT INTO page_break VALUES (?,?,?,?,?,?,?)',
                            (book, para, line, vid, page, word, exact))

            # Paragraph numbers, for going to a paragraph: the page each
            # first appears on, within this volume.
            first_para = pages[0][0]
            next_para = (volumes[k + 1][1][0][0] if k + 1 < len(volumes)
                         else 1 << 30)
            seen = set()
            for para_id, number in vripara:
                if para_id < first_para or para_id >= next_para or number in seen:
                    continue
                seen.add(number)
                page = pages[0][3]
                for p, _, _, pg, _ in pages:
                    if p <= para_id:
                        page = pg
                    else:
                        break
                out.execute('INSERT INTO paragraphs VALUES (?,?,?)',
                            (vid, number, page))

            out.execute('INSERT INTO books VALUES (?,?,?,?,?,?,?,?)',
                        (vid, basket, category, vname, pages[0][3],
                         pages[-1][3], len(pages), sort + k))
            inexact = sum(1 for b in pages if not b[4])
            report.append(f'{book:18} -> {vid:15} pages {pages[0][3]}-'
                          f'{pages[-1][3]} ({len(pages)}), '
                          f'{inexact} placed inexactly')
        report.append(f'{"":18}    {len(marks)} page marks ({page_ed} pages)')

    books = [r[0] for r in out.execute('SELECT DISTINCT book_id FROM page_break')]
    tpr_ids = [r[0] for r in out.execute('SELECT id FROM books ORDER BY sort_order')]
    in_list = ','.join(f"'{b}'" for b in tpr_ids)
    epi_list = ','.join(f"'{b}'" for b in books)
    cats = [r[0] for r in out.execute('SELECT id FROM category')]
    cat_list = ','.join(f"'{c}'" for c in cats) or "''"

    out.executemany('INSERT INTO meta VALUES (?,?)', [
        ('id', PACKAGE_ID),
        ('version', str(PACKAGE_VERSION)),
        ('title', 'Books missing from TPR'),
        ('description', 'Adds ePitaka books that had no pages in TPR, '
                        'paged by VRI\'s Myanmar page numbers.'),
        ('format', '1'),
    ])
    # Rows these books own are cleared first, so applying again (after an
    # update replaces the databases, or a newer package) leaves one copy.
    clear = [
        ('sql', None, f'DELETE FROM main.category WHERE id IN ({cat_list})'),
        ('sql', None, f'DELETE FROM main.books WHERE id IN ({in_list})'),
        ('sql', None, f'DELETE FROM main.paragraphs WHERE book_id IN ({in_list})'),
        ('sql', None, f'DELETE FROM ext.page_break WHERE tpr_book IN ({in_list})'),
        ('sql', None, f'DELETE FROM ext.page_mark WHERE book_id IN ({epi_list})'),
        ('sql', None, f'DELETE FROM ext.sentence_ext WHERE book_id IN ({epi_list})'),
    ]
    steps = [('install', *c) for c in clear] + [
        ('install', 'copy', 'main.category', 'category'),
        ('install', 'copy', 'main.books', 'books'),
        ('install', 'copy', 'main.paragraphs', 'paragraphs'),
        ('install', 'copy', 'ext.page_break', 'page_break'),
        ('install', 'copy', 'ext.page_mark', 'page_mark'),
        ('install', 'copy', 'ext.sentence_ext', 'sentence_ext'),
        ('install', 'reindex', None, ','.join(books)),
    ] + [('remove', *c) for c in clear] + [
        ('remove', 'reindex', None, ','.join(books)),
    ]
    out.executemany('INSERT INTO commands (phase, op, target, arg) '
                    'VALUES (?,?,?,?)', steps)
    out.commit()
    out.execute('VACUUM')
    out.close()

    base = args.out[:-len('.db')] if args.out.endswith('.db') else args.out
    with zipfile.ZipFile(base + '.zip', 'w', zipfile.ZIP_DEFLATED) as z:
        z.write(args.out, os.path.basename(args.out))

    text = '\n'.join(report)
    print(text)
    with open(base + '_report.txt', 'w') as f:
        f.write(text + '\n')


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--epitaka', required=True)
    ap.add_argument('--tpr', required=True, help='tipitaka_pali.db, to avoid id clashes')
    ap.add_argument('--vri', required=True, help='folder of VRI romn/*.xml (downloaded if missing)')
    ap.add_argument('--out', default='missing_books.pkg.db')
    ap.add_argument('--books', type=lambda s: s.split(','), default=None)
    build(ap.parse_args())


if __name__ == '__main__':
    main()
