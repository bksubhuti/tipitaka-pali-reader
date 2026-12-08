"""
Applies an extension package's install steps to the shipped databases, the
way the app does on a device (lib/services/extensions/extension_packages.dart),
so a database release can carry the package itself.

    python apply_package.py --pkg missing_books.pkg.db \
        --main tipitaka_pali.db --ext tpr_extension.db --epi epitaka.db

`sql` and `copy` steps run in one transaction; `reindex` steps are skipped,
since the search index is built on the device from the shipped data. The
package is recorded in applied_package with no stamp: the mark of a package
the shipped database carries, so a device that kept an older copy deletes it
instead of applying it again.

Do not VACUUM afterwards (see assets/database/read.md).
"""

import argparse
import sqlite3


def apply(pkg, main, ext, epi):
    db = sqlite3.connect(main)
    db.execute('ATTACH ? AS ext', (ext,))
    db.execute('ATTACH ? AS epi', (epi,))
    db.execute('ATTACH ? AS pkg', (pkg,))
    meta = dict(db.execute('SELECT key, value FROM pkg.meta'))
    steps = db.execute("SELECT seq, op, target, arg FROM pkg.commands "
                       "WHERE phase = 'install' ORDER BY seq").fetchall()
    with db:
        for seq, op, target, arg in steps:
            if op == 'sql':
                db.execute(arg)
            elif op == 'copy':
                schema, table = target.split('.', 1)
                into = {r[1] for r in db.execute(
                    f'PRAGMA {schema}.table_info({table})')}
                cols = [r[1] for r in db.execute(f'PRAGMA pkg.table_info({arg})')
                        if r[1] in into]
                if not cols:
                    raise SystemExit(f'step {seq}: nothing in common with {target}')
                names = ', '.join(f'"{c}"' for c in cols)
                n = db.execute(f'INSERT OR REPLACE INTO {schema}."{table}" '
                               f'({names}) SELECT {names} FROM pkg."{arg}"').rowcount
                print(f'  {target}: {n} rows')
            elif op != 'reindex':
                raise SystemExit(f'step {seq}: unknown op {op}')
        db.execute('CREATE TABLE IF NOT EXISTS main.applied_package '
                   '(id TEXT PRIMARY KEY, version INTEGER, stamp TEXT)')
        db.execute('INSERT OR REPLACE INTO main.applied_package VALUES (?, ?, ?)',
                   (meta['id'], int(meta['version']), ''))
    db.close()
    print(f"applied {meta['id']} {meta['version']}")


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--pkg', required=True)
    ap.add_argument('--main', required=True, help='tipitaka_pali.db')
    ap.add_argument('--ext', required=True, help='tpr_extension.db')
    ap.add_argument('--epi', required=True, help='epitaka.db')
    a = ap.parse_args()
    apply(a.pkg, a.main, a.ext, a.epi)


if __name__ == '__main__':
    main()
