import 'dart:math';

import 'package:flutter/material.dart';
import 'package:tipitaka_pali/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../../business_logic/models/book.dart';
import '../../../data/flex_theme_data.dart';
import '../../../services/database/database_helper.dart';
import '../../../services/prefs.dart';
import '../../../services/repositories/book_repo.dart';
import '../../../utils/platform_info.dart';
import '../../widgets/pali_text_view.dart';
import '../reader/mobile_reader_container.dart';
import 'openning_books_provider.dart';

/// The Tipiṭaka and the other works in four columns, after the new-tab page
/// of the reader redesign by Iuliu Pop: Vinaya, Sutta, Abhidhamma, Añña.
/// A book opens in a tab; a nikāya or a work in several volumes opens out
/// into its books.
class TipitakaPage extends StatefulWidget {
  /// Called as a book is opened from the page, so the New tab holding it
  /// can give way to the book.
  final VoidCallback? onOpened;
  const TipitakaPage({super.key, this.onOpened});

  @override
  State<TipitakaPage> createState() => _TipitakaPageState();
}

/// A book, or a group of them that opens out.
class _Entry {
  final String name;
  final Book? book;
  final List<_Entry> children;
  const _Entry(this.name, {this.book, this.children = const []});
}

class _Column {
  final String pali, english;
  final List<_Entry> entries;
  const _Column(this.pali, this.english, this.entries);
}

class _TipitakaPageState extends State<TipitakaPage> {
  static Future<List<_Column>>? _columns;
  final Set<String> _open = {};

  @override
  void initState() {
    super.initState();
    _columns ??= _load();
  }

  static String _title(String name) =>
      name.isEmpty ? name : name[0].toUpperCase() + name.substring(1);

  /// Books in their order, a work in volumes ("yamakapāḷi (pa)", "(du)")
  /// gathered under its name.
  static List<_Entry> _books(List<Map<String, Object?>> rows) {
    final entries = <_Entry>[];
    final volumes = <String, List<_Entry>>{};
    final part = RegExp(r'^(.+?)\s*\(([^)]+)\)\s*$');
    for (final row in rows) {
      final name = row['name'] as String? ?? '';
      final book = Book(id: row['id'] as String, name: name);
      final m = part.firstMatch(name);
      if (m == null) {
        entries.add(_Entry(_title(name), book: book));
        continue;
      }
      final base = m[1]!;
      final list = volumes[base];
      final entry = _Entry(_title(name), book: book);
      if (list != null) {
        list.add(entry);
      } else {
        volumes[base] = [entry];
        entries.add(_Entry(_title(base), children: volumes[base]!));
      }
    }
    // A work with one volume only is that book.
    return [
      for (final e in entries)
        e.children.length == 1 ? e.children.first : e,
    ];
  }

  static Future<List<_Column>> _load() async {
    final db = await DatabaseHelper().database;
    final categories = {
      for (final row in await db
          .rawQuery('SELECT id, name FROM category ORDER BY sort_order'))
        row['id'] as String: row['name'] as String? ?? ''
    };
    final rows = await db.rawQuery(
        'SELECT id, name, basket, category FROM books ORDER BY sort_order');
    List<Map<String, Object?>> where(bool Function(String, String) test) => [
          for (final r in rows)
            if (test(r['basket'] as String? ?? '', r['category'] as String? ?? ''))
              r
        ];
    String inner(String id) {
      final name = categories[id] ?? id;
      return RegExp(r'\(([^)]+)\)\s*$').firstMatch(name)?[1] ?? name;
    }

    final nikayas = ['di', 'ma', 'sa', 'an', 'ku'];
    final annya = [
      for (final id in categories.keys)
        if (id.startsWith('annya')) id
    ];
    return [
      _Column('Vinaya', 'Monastic discipline',
          _books(where((b, c) => b == 'mula' && c == 'vi'))),
      _Column('Sutta', 'Discourses', [
        for (final n in nikayas)
          _Entry(_title(inner(n)),
              children: _books(where((b, c) => b == 'mula' && c == n)))
      ]),
      _Column('Abhidhamma', 'Higher teachings',
          _books(where((b, c) => b == 'mula' && c == 'bi'))),
      _Column('Añña', 'Other works', [
        for (final id in annya)
          if (where((b, c) => c == id).isNotEmpty)
            _Entry(_title(categories[id]!.isEmpty ? id : categories[id]!),
                children: _books(where((b, c) => c == id)))
      ]),
    ];
  }

  Future<void> _openBook(Book book, {int? page, String? highlight}) async {
    final firstPage = page ??
        await BookDatabaseRepository(DatabaseHelper()).getFirstPage(book.id);
    if (!mounted) return;
    widget.onOpened?.call();
    context.read<OpenningBooksProvider>().add(
        book: book, currentPage: firstPage, textToHighlight: highlight);
    if (Mobile.isPhone(context)) MobileReaderContainer.show(context);
  }

  static final _random = Random();

  /// Choose for me: a sutta of the Mūla, a story of the Dhammapada
  /// commentary or a Jātaka story, each of the three as likely, opened at
  /// its page.
  Future<void> _chooseForMe() async {
    final db = await DatabaseHelper().database;
    final pools = [
      // The suttas of the five nikāyas' Pāḷi.
      "SELECT s.book_id AS book_id, b.name AS book_name, s.page_number AS page, s.name AS name "
          "FROM suttas s JOIN books b ON b.id = s.book_id "
          "WHERE s.book_id LIKE 'mula\\_%' ESCAPE '\\'",
      // The Dhammapada commentary's stories (…vatthu).
      "SELECT t.book_id AS book_id, b.name AS book_name, t.page_number AS page, "
          "t.name AS name "
          "FROM tocs t JOIN books b ON b.id = t.book_id "
          "WHERE t.book_id LIKE 'attha_ku_02_%' AND t.name LIKE '%vatthu'",
      // The Jātaka commentary's stories (…jātakavaṇṇanā).
      "SELECT t.book_id AS book_id, b.name AS book_name, t.page_number AS page, "
          "t.name AS name "
          "FROM tocs t JOIN books b ON b.id = t.book_id "
          "WHERE t.book_id LIKE 'attha_ku_zat_%' "
          "AND t.name LIKE '%jātakavaṇṇanā'",
    ]..shuffle(_random);
    for (final sql in pools) {
      final rows = await db.rawQuery('$sql ORDER BY RANDOM() LIMIT 1');
      if (rows.isEmpty) continue;
      final row = rows.first;
      await _openBook(
          Book(
              id: row['book_id'] as String,
              name: row['book_name'] as String? ?? ''),
          page: row['page'] as int?,
          // Its title, found and marked on the page: the page may begin
          // with the end of the one before.
          highlight: row['name'] as String?);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Prefs.pageIsDark;
    final heading = Look.heading(dark: dark);
    final ink = Look.ink(dark: dark);
    final quiet = ink.withValues(alpha: 0.62);
    final rule = Look.rule(dark: dark);
    return FutureBuilder<List<_Column>>(
      future: _columns,
      builder: (context, snapshot) {
        final columns = snapshot.data;
        if (columns == null) return const SizedBox(height: 200);
        return LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth;
          final accent = Look.barAccent();
          final choose = InkWell(
            onTap: _chooseForMe,
            child: Container(
              padding: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: accent))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.shuffle, size: 20, color: accent),
                const SizedBox(width: 12),
                Text(AppLocalizations.of(context)!.chooseForMe,
                    style: TextStyle(
                        fontFamily: 'Gentium Plus',
                        fontStyle: FontStyle.italic,
                        fontSize: 22,
                        color: heading)),
              ]),
            ),
          );
          final title = Column(children: [
            Text('Tipiṭaka',
                style: TextStyle(
                    fontFamily: 'Gentium Plus',
                    fontStyle: FontStyle.italic,
                    fontSize: width >= 560 ? 64 : 44,
                    height: 1.1,
                    color: heading)),
            const SizedBox(height: 4),
            Text('The Three Baskets and other works',
                style: TextStyle(
                    fontFamily: 'Gentium Plus', fontSize: 22, color: quiet)),
          ]);
          final header = Column(children: [
            // Choose for me at the left, beside the title, as in the
            // redesign; under it on a narrow window.
            if (width >= 900)
              Stack(alignment: Alignment.center, children: [
                Align(alignment: Alignment.centerLeft, child: choose),
                title,
              ])
            else ...[
              title,
              const SizedBox(height: 16),
              choose,
            ],
            const SizedBox(height: 24),
            Row(children: [
              Expanded(child: Divider(color: rule, thickness: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Icon(Icons.spa_outlined,
                    size: 20, color: Look.barAccent()),
              ),
              Expanded(child: Divider(color: rule, thickness: 1)),
            ]),
            const SizedBox(height: 32),
          ]);
          // The three piṭakas side by side; Añña under them across the
          // whole width, its groups spread over columns of their own.
          final pitakas = columns.take(3).toList();
          final others = columns.skip(3).toList();
          Widget band(List<Widget> cells) => IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < cells.length; j++) ...[
                      if (j > 0) VerticalDivider(color: rule, width: 1),
                      Expanded(
                          child: Padding(
                        padding:
                            EdgeInsets.fromLTRB(j == 0 ? 0 : 28, 0, 20, 36),
                        child: cells[j],
                      )),
                    ],
                  ],
                ),
              );
          final rows = <Widget>[];
          if (width >= 760) {
            rows.add(band([
              for (final c in pitakas) _column(c, heading, ink, quiet),
            ]));
          } else {
            for (final c in pitakas) {
              rows.add(Padding(
                padding: const EdgeInsets.only(bottom: 36),
                child: _column(c, heading, ink, quiet),
              ));
            }
          }
          final perRow = width >= 1000 ? 3 : (width >= 560 ? 2 : 1);
          for (final c in others) {
            // The groups in order, down each column, then the next.
            final per = (c.entries.length / perRow).ceil();
            rows.add(Divider(color: rule, thickness: 1, height: 1));
            rows.add(const SizedBox(height: 32));
            rows.add(_heading(c, heading, quiet));
            rows.add(band([
              for (var k = 0; k < perRow; k++)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final e in c.entries.skip(k * per).take(per))
                      _entry(e, '${c.pali}/${e.name}', ink, quiet, 0),
                  ],
                ),
            ]));
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(32, 40, 32, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [header, ...rows],
            ),
          );
        });
      },
    );
  }

  /// A column's name, made smaller to fit rather than broken, and what it
  /// is in English under it.
  Widget _heading(_Column column, Color heading, Color quiet) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: PaliTextView(column.pali,
                style: TextStyle(
                    fontStyle: FontStyle.italic,
                    fontSize: 44,
                    height: 1.2,
                    color: heading)),
          ),
          const SizedBox(height: 6),
          Text(column.english, style: TextStyle(fontSize: 17, color: quiet)),
          const SizedBox(height: 22),
        ],
      );

  Widget _column(_Column column, Color heading, Color ink, Color quiet) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(column, heading, quiet),
        for (final e in column.entries)
          _entry(e, '${column.pali}/${e.name}', ink, quiet, 0),
      ],
    );
  }

  Widget _entry(_Entry e, String key, Color ink, Color quiet, int depth) {
    final open = _open.contains(key);
    final group = e.book == null;
    final row = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        if (group) {
          setState(() => open ? _open.remove(key) : _open.add(key));
        } else {
          _openBook(e.book!);
        }
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(depth * 18.0, 7, 4, 7),
        child: Row(children: [
          Flexible(
            child: PaliTextView(e.name,
                style: TextStyle(
                    fontSize: depth == 0 ? 22 : 19,
                    height: 1.3,
                    color: depth == 0 ? ink : quiet)),
          ),
          if (group)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Icon(open ? Icons.expand_less : Icons.expand_more,
                  size: 20, color: quiet),
            ),
        ]),
      ),
    );
    if (!group || !open) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        for (final c in e.children)
          _entry(c, '$key/${c.name}', ink, quiet, depth + 1),
      ],
    );
  }
}
