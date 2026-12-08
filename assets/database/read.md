# Database Preparing for project

The files to build with are the assets of the GitHub release
[`sentence-data-2026-09-28`](https://github.com/bksubhuti/tipitaka-pali-reader/releases/tag/sentence-data-2026-09-28);
see the project README. The Drive link below is the original, older database.
Because of Copyright.. the Database has been removed from the GIT
You may find it here: https://drive.google.com/drive/folders/1UI5kI4RdDnGNouPEwEVqu-xOPkrmFuRh?usp=sharing

The File may be mixed copyright and will have a "license" table describing the tables for the different data copyrights which are mostly creative commons nc or the pali data from vri which they claimed as copyright material even though it is public domain from the 6th Buddhist Council.
Some tables may be mixed and copyrighted by field codes (which describe the book name in the dictionary, etc)
Other dictionaries may also be copyrighted and are used with permission or permission is beign sought during the development stages.
Never the less, all are distributed as free and not commerical material and technicalities might need to be worked out.



## Problem with large assets file copy
rootBundle.load method loads all content of

[flutter issues](https://github.com/flutter/flutter/issues/26465)
## To megre part files to db file

```
cat tipitaka_pali_part.* > tipitaka_pali.db
```

## delete all part files

```
rm tipitaka_pali_part.*
```

## To split the files again type this:
(period at end is important)

```
split -b 50000k tipitaka_pali.db tipitaka_pali_part.
```

# The sentence databases

Three databases ship in this folder, none of them in git. The Pali one is the
same as it has always been, from the Drive link above. The other two are new
and are produced from it, so there is nothing to download for them.

| file | parts | size | where it comes from |
| --- | --- | --- | --- |
| `tipitaka_pali.db` | 10 | 451 MB | the Drive link above, with the page text removed |
| `epitaka.db` | 5 | 210 MB | built from an ePitaka release |
| `tpr_extension.db` | 1 | 22 MB | built from the two above |

## tipitaka_pali.db

The file on Drive is 656 MB and carries the canon as page HTML. The reader
builds its pages from ePitaka's sentences now, so that text is no longer read
and was costing 204 MB of the download. The `pages` table is emptied and the
file vacuumed:

```
sqlite3 tipitaka_pali.db "DELETE FROM pages; VACUUM;"
```

The table itself is kept. Books imported from HTML, and books installed from
an extension zip, are not in ePitaka and live there and nowhere else.

Since version 62 the Abhidhamma handbooks (`tika_bi_06` … `tika_bi_13`) are
built into both this file and `tpr_extension.db`, by applying the install
steps of `missing_books.pkg.db` (from `tools/extension_packages/`) to the two
files before they are split.

Since version 64 the same package (version 2) carries every other ePitaka
book TPR had no pages for: the Jātaka-ṭīkā, the Visuddhimagga-nidānakathā
and ePitaka's Añña collections, 59 books in all. A database release is built
from the shipped parts, in this order:

```
cat tipitaka_pali_part.* > tipitaka_pali.db    # and epitaka, tpr_extension
python tools/epitaka_migration/build_shipping_db.py --source epitaka.db --clean-only
python tools/extension_packages/build_missing_books.py --epitaka epitaka.db \
    --tpr tipitaka_pali.db --vri <romn folder> --out missing_books.pkg.db --books <new>
python tools/extension_packages/apply_package.py --pkg missing_books.pkg.db \
    --main tipitaka_pali.db --ext tpr_extension.db --epi epitaka.db
sqlite3 tipitaka_pali.db "ATTACH 'tpr_extension.db' AS ext" \
    ".read tools/epitaka_migration/data_fixes.sql"
```

The text clean comes first, because page offsets count the words of the
cleaned text. `data_fixes.sql` fixes in the data what the app used to patch
at startup (see `lib/services/database/data_patches.dart`); run it at every
release, it is safe to repeat. Then split, check that only a few parts
changed, and write SHA256SUMS. Version 64 changed 4 of the 18 parts.

Do not VACUUM a shipped database after changing it. VACUUM rewrites every
page, so every part changes and an Android update downloads the whole
database again. Left alone, new rows go at the end and most parts stay
byte for byte the same: adding those books changed 3 of the 14 parts.

Everything else is unchanged: the dictionaries, the word list, the contents,
the paragraph mapping and the sutta shortcuts all still ship.

Changing what is shipped means raising `DatabaseInfo.version` in
`lib/data/constants.dart`, or an install that already has the old file will
never copy the new one.

## epitaka.db

Download `epitaka.zip` from the ePitaka releases, unzip it, then trim it to the
tables TPR reads. The published file is 578 MB and most of that is dictionaries
and embeddings the app never touches.

```
python tools/epitaka_migration/build_shipping_db.py --source epitaka.db --out epitaka_ship.db
```

## tpr_extension.db

This is TPR's own: the page boundaries, the page markers for all four printed
editions, and the orphan flags, all keyed the way ePitaka keys its sentences.
It is produced by running the pipeline in `tools/epitaka_migration/` against
the original `tipitaka_pali.db` and the untrimmed `epitaka.db`. See the README
there; it takes about an hour, most of it in the matching step.

Note it must be rebuilt whenever a newer ePitaka release is used, because the
positions it stores are offsets into ePitaka's sentences.

## Splitting and merging

Put `epitaka.db` and `tpr_extension.db` in this folder and run:

```
bash split_epitaka.sh
```

To work on them again, `bash merge_epitaka.sh` puts them back together. If the
number of parts changes, update `pubspec.yaml` and `AssetsFile` in
`lib/data/constants.dart` to match.

## Translations

Not shipped. A reader chooses one at first start, or later in settings, and it
is downloaded and trimmed to the sentences alone on the device.
