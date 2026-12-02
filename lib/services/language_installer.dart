import 'dart:io';

import 'package:archive/archive_io.dart' hide ZLibDecoder;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'package:tipitaka_pali/services/database/data_patches.dart';
import 'package:tipitaka_pali/services/database/database_helper.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// A translation that can be installed.
class LanguageOption {
  /// The ePitaka code, e.g. 'en'.
  final String code;

  /// What to call it in the interface.
  final String name;

  const LanguageOption(this.code, this.name);

  String get fileName => 'lang_$code.db';
  String get archiveName => 'epitaka_$code.zip';
}

/// The stages of installing or removing a language, in order, so a screen
/// can show where it has got to rather than one message that never changes.
enum LanguageStep {
  download('Download'),
  unpack('Unpack'),
  prepare('Prepare'),
  attach('Open'),
  close('Close'),
  delete('Delete from the device'),
  indexing('Update the search index'),
  wordList('Update search suggestions');

  /// The English name, for logs. The screen shows `languageStepTitle`,
  /// in the reader's language.
  final String label;
  const LanguageStep(this.label);

  /// The stages installing a language goes through.
  static const install = [download, unpack, prepare, attach, indexing, wordList];

  /// The stages removing a language goes through.
  static const removal = [close, delete, indexing, wordList];
}

/// Reports a stage, a fraction where one is known, and a message.
typedef LanguageProgress = void Function(
    LanguageStep step, double? fraction, String message);

/// Downloads a translation from the ePitaka releases and installs it.
///
/// The published file carries far more than TPR needs: summaries, translation
/// remarks, confidence notes. Keeping only the sentences takes English from
/// 616 MB to 181 MB, so the download is unpacked, the sentences are copied
/// into a small database of their own, and the original is deleted. What
/// remains on the device is the translation and nothing else.
///
/// A language is then just a file. Installing one is this; removing one is
/// deleting the file. Neither requires rebuilding anything else, though the
/// search index is rebuilt so the new language can be searched.
class LanguageInstaller {
  LanguageInstaller._();

  /// Where the releases live. Rolling tag, so the newest is always here.
  ///
  /// A test run can point it elsewhere, such as a folder of the archives
  /// served on this computer, to try an install without waiting on a slow
  /// connection: `--dart-define=TPR_LANG_URL=http://127.0.0.1:8765`. Without
  /// it, every build uses the releases.
  static const releaseUrl = String.fromEnvironment('TPR_LANG_URL',
      defaultValue:
          'https://github.com/dhammanana/epitaka_app/releases/download/latest');

  /// The translations ePitaka publishes.
  static const available = <LanguageOption>[
    LanguageOption('en', 'English'),
    LanguageOption('my', 'Myanmar'),
    LanguageOption('si', 'Sinhala'),
    LanguageOption('th', 'Thai'),
    LanguageOption('vi', 'Vietnamese'),
    LanguageOption('zh', 'Chinese'),
    LanguageOption('km', 'Khmer'),
    LanguageOption('lo', 'Lao'),
    LanguageOption('hi', 'Hindi'),
    LanguageOption('ru', 'Russian'),
    LanguageOption('pt', 'Portuguese'),
    LanguageOption('de', 'German'),
    LanguageOption('ja', 'Japanese'),
    LanguageOption('ta', 'Tamil'),
    LanguageOption('es', 'Spanish'),
    LanguageOption('fr', 'French'),
    LanguageOption('cs', 'Czech'),
    LanguageOption('id', 'Indonesian'),
    LanguageOption('ko', 'Korean'),
    LanguageOption('bn', 'Bengali'),
    LanguageOption('mr', 'Marathi'),
    LanguageOption('ne', 'Nepali'),
  ];

  static String get _dir => Prefs.databaseDirPath;

  /// What to call a language code in the interface.
  static String nameOf(String code) => available
      .firstWhere((o) => o.code == code,
          orElse: () => LanguageOption(code, code.toUpperCase()))
      .name;

  /// Whether a language is installed: on the device, whole, and attached.
  /// A file alone is not enough; one left part written is removed at start.
  static bool isInstalled(String code) =>
      DatabaseHelper.installedLanguages.contains(code);

  /// Ending for anything an install has not finished writing. The real name
  /// is given only as the last step, so a file under it is always whole, and
  /// anything left with this ending is removed at the next start.
  static const unfinished = '.incomplete';

  /// Where language files live. Overridable so the install can be exercised
  /// against a scratch directory rather than the real one.
  @visibleForTesting
  static String? directoryOverride;

  static String get _target => directoryOverride ?? _dir;

  /// Installs [option] and makes it ready to read and search, reporting each
  /// stage as it goes.
  ///
  /// Leaves nothing behind on failure: a half-written language would attach
  /// and then answer no queries, which is worse than not having it.
  static Future<void> install(
    LanguageOption option, {
    LanguageProgress? onStep,
  }) =>
      _keepingAwake(() => _install(option, onStep: onStep));

  /// Keeps the screen on while [work] runs. A phone that sleeps part-way
  /// through a download or the indexing after it can suspend the app and
  /// leave the install unfinished.
  static Future<T> _keepingAwake<T>(Future<T> Function() work) async {
    try {
      await WakelockPlus.enable();
    } catch (_) {
      // Not every platform has one; the install goes ahead without it.
    }
    try {
      return await work();
    } finally {
      try {
        await WakelockPlus.disable();
      } catch (_) {}
    }
  }

  static Future<void> _install(
    LanguageOption option, {
    LanguageProgress? onStep,
  }) async {
    // Everything is written under a name that says it is unfinished, and
    // given the real one only once whole. A download or copy cut off part
    // way, by the app closing or the phone dying, then cannot be mistaken
    // for an installed language, and is cleared at the next start.
    final archive = File(join(_target, '${option.archiveName}$unfinished'));
    final unpacked =
        File(join(_target, 'epitaka_${option.code}.db$unfinished'));
    final prepared = File(join(_target, '${option.fileName}$unfinished'));
    final target = File(join(_target, option.fileName));

    try {
      onStep?.call(LanguageStep.download, null, 'Downloading ${option.name}…');
      final source = await _download(
          '$releaseUrl/${option.archiveName}', archive,
          onProgress: (fraction, message) =>
              onStep?.call(LanguageStep.download, fraction, message));

      onStep?.call(LanguageStep.unpack, null, 'Unpacking ${option.name}…');
      await _unpack(archive, unpacked);
      await archive.delete();

      onStep?.call(LanguageStep.prepare, null, 'Preparing ${option.name}…');
      if (await prepared.exists()) await prepared.delete();
      await _copySentences(unpacked, prepared, source);
      await unpacked.delete();
    } catch (e) {
      debugPrint('installing ${option.code} failed: $e');
      for (final leftover in [archive, unpacked, prepared]) {
        if (await leftover.exists()) {
          try {
            await leftover.delete();
          } catch (_) {}
        }
      }
      rethrow;
    }

    if (directoryOverride != null) {
      // A test of the file work alone, against a scratch directory.
      if (await target.exists()) await target.delete();
      await prepared.rename(target.path);
      onStep?.call(LanguageStep.prepare, 1, '${option.name} installed');
      return;
    }

    onStep?.call(LanguageStep.attach, null, 'Opening ${option.name}…');
    // Opening waits its turn behind any indexing still running, such as the
    // language installed just before this one, which can be minutes. Saying
    // what it waits for, so it does not look stuck.
    void waiting() {
      final message = DatabaseHelper.indexStatus.value;
      if (message != null) {
        onStep?.call(LanguageStep.attach, null,
            'Opening ${option.name}… (waiting: $message)');
      }
    }

    DatabaseHelper.indexStatus.addListener(waiting);
    final bool replacing;
    try {
      // Downloading again over a copy in use: the old one is let go only now
      // that the new one is whole, so a failed download leaves it working.
      replacing = isInstalled(option.code);
      if (replacing) await DatabaseHelper().detachLanguage(option.code);
      if (await target.exists()) await target.delete();
      await prepared.rename(target.path);
      await DatabaseHelper().attachLanguage(option.code);
    } finally {
      DatabaseHelper.indexStatus.removeListener(waiting);
    }
    // Indexed again from the new file rather than kept from the old.
    if (replacing) await DatabaseHelper().forgetLanguageIndex(option.code);
    // Shown as well as installed. These are two different things in the
    // preferences, and leaving the second one out is why installing a
    // language beyond the first had no visible effect.
    activate(option.code);

    await _reindex(onStep);
    onStep?.call(LanguageStep.wordList, 1, '${option.name} installed');
  }

  /// Brings search and the suggestions up to date with the installed set.
  ///
  /// Only the language that changed is indexed; the Pali index is left as it
  /// is. If a build started at launch is still running, this waits for it,
  /// and the message says so rather than sitting still.
  static Future<void> _reindex(LanguageProgress? onStep) async {
    void status() {
      final message = DatabaseHelper.indexStatus.value;
      if (message != null) onStep?.call(LanguageStep.indexing, null, message);
    }

    onStep?.call(LanguageStep.indexing, null, 'Indexing for search…');
    DatabaseHelper.indexStatus.addListener(status);
    try {
      await DatabaseHelper().buildSentenceFtsIfNeeded();
    } finally {
      DatabaseHelper.indexStatus.removeListener(status);
    }

    onStep?.call(LanguageStep.wordList, null, 'Updating search suggestions…');
    // Adds an installed language's words, or puts the list back without a
    // removed one's; it works out which from what is installed.
    await DatabaseHelper().updateTranslationWordLists(
        onProgress: (message) =>
            onStep?.call(LanguageStep.wordList, null, message));
  }

  /// Uses a copy already on the device instead of downloading it again:
  /// shows it, and makes sure search and the suggestions cover it.
  static Future<void> useLocal(String code, {LanguageProgress? onStep}) =>
      _keepingAwake(() async {
        activate(code);
        await _reindex(onStep);
        onStep?.call(LanguageStep.wordList, 1, '${nameOf(code)} ready');
      });

  /// What the release server says about a language's download, or null when
  /// it cannot be reached.
  static Future<LanguageSource?> onlineCopy(LanguageOption option) async {
    try {
      final response = await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      )).head('$releaseUrl/${option.archiveName}',
          options: Options(followRedirects: true));
      return LanguageSource.fromHeaders(response.headers);
    } catch (e) {
      debugPrint('could not check ${option.code} online: $e');
      return null;
    }
  }

  /// What was recorded about the download a language on the device came
  /// from, or null for a copy installed before that was recorded.
  static Future<LanguageSource?> deviceCopy(String code) async {
    try {
      final db = await DatabaseHelper().database;
      final rows = await db.rawQuery(
          "SELECT key, value FROM lang_$code.meta "
          "WHERE key IN ('source_modified', 'source_size')");
      final values = {
        for (final row in rows) row['key'] as String: row['value'] as String?
      };
      if (values['source_modified'] == null) return null;
      return LanguageSource(
          values['source_modified'], int.tryParse(values['source_size'] ?? ''));
    } catch (_) {
      return null;
    }
  }

  /// When the copy on the device was installed, from its file.
  static DateTime? installedOn(String code) {
    try {
      return File(join(_dir, 'lang_$code.db')).lastModifiedSync();
    } catch (_) {
      return null;
    }
  }

  /// Adds [code] to the languages shown beneath the Pali, keeping the order
  /// the reader has chosen and doing nothing if it is already there.
  static void activate(String code) {
    // Best effort. The file is already written by the time this runs, and the
    // attach reconciles anything missing at the next open, so failing to
    // record the preference must not fail the install.
    try {
      final known = Prefs.knownLanguages;
      if (!known.contains(code)) Prefs.knownLanguages = [...known, code];
      final active = [...Prefs.activeLanguages];
      if (active.contains(code)) return;
      Prefs.activeLanguages = [...active, code];
    } catch (e) {
      debugPrint('could not record $code as shown: $e');
    }
  }

  /// Turns a language off without removing the file, or back on again.
  ///
  /// Off is not the same as gone: the download is kept, so a reader who wants
  /// the Pali alone for a while does not pay for it twice.
  static void setShown(String code, bool shown) {
    final active = [...Prefs.activeLanguages];
    if (!shown) {
      Prefs.activeLanguages = active.where((c) => c != code).toList();
      return;
    }
    if (active.contains(code)) return;
    // Known as well as shown. Shown alone, the next start took it for a
    // language just found and added it to the shown list a second time.
    if (!Prefs.knownLanguages.contains(code)) {
      Prefs.knownLanguages = [...Prefs.knownLanguages, code];
    }
    // Back into its remembered place rather than onto the end, so switching
    // one off and on again does not reorder the page.
    final order = Prefs.knownLanguages;
    final wanted = [...active, code]
      ..sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    Prefs.activeLanguages = wanted;
  }

  /// Whether a language is being shown beneath the Pali.
  static bool isShown(String code) => Prefs.activeLanguages.contains(code);

  /// Removes an installed language, and takes it out of search.
  static Future<void> remove(String code, {LanguageProgress? onStep}) async {
    onStep?.call(LanguageStep.close, null, 'Closing ${nameOf(code)}…');
    // Detached first: an attached file cannot be deleted on Windows, and on
    // the others deleting it underneath an open connection leaves queries
    // answering from a file that is no longer there.
    await DatabaseHelper().detachLanguage(code);
    onStep?.call(LanguageStep.delete, null, 'Deleting ${nameOf(code)}…');
    final file = File(join(_dir, 'lang_$code.db'));
    if (await file.exists()) await file.delete();
    Prefs.activeLanguages =
        Prefs.activeLanguages.where((c) => c != code).toList();
    // Forgotten as well as removed, so installing it again offers it afresh
    // rather than treating it as one that was switched off.
    Prefs.knownLanguages =
        Prefs.knownLanguages.where((c) => c != code).toList();
    await _reindex(onStep);
    onStep?.call(LanguageStep.wordList, 1, 'Removed');
  }

  /// Streams the download to disk. Held in memory, the larger languages are
  /// well over a hundred megabytes, which a low-end phone may not have to
  /// spare.
  static Future<LanguageSource> _download(
    String url,
    File target, {
    void Function(double? progress, String message)? onProgress,
  }) async {
    final response = await Dio().download(
      url,
      target.path,
      onReceiveProgress: (received, total) {
        if (total > 0) {
          onProgress?.call(received / total,
              'Downloading… ${(received / total * 100).round()}%');
        }
      },
      options: Options(
        followRedirects: true,
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    if (response.statusCode != 200) {
      throw Exception('download failed with status ${response.statusCode}');
    }
    final source = LanguageSource.fromHeaders(response.headers);
    // A connection that drops can end a download early without an error.
    // What arrived must be all the server said it would send.
    final received = await target.length();
    if (source.size != null && received != source.size) {
      throw Exception('download incomplete: $received of ${source.size} bytes');
    }
    return source;
  }

  /// Unpacks the database out of the archive, streamed from file to file
  /// through the platform's own zlib.
  ///
  /// The archive package only finds where the database sits. Left to inflate
  /// it too, it held the whole database in memory and took minutes in pure
  /// Dart, long enough that the install looked stuck; zlib takes seconds.
  static Future<void> _unpack(File archive, File target) async {
    final input = InputFileStream(archive.path);
    final ZipFileHeader? entry;
    try {
      entry = ZipDirectory.read(input)
          .fileHeaders
          .where((h) =>
              h.filename.endsWith('.db') && !h.filename.contains('__MACOSX'))
          .firstOrNull;
    } finally {
      input.closeSync();
    }
    final offset = entry?.localHeaderOffset;
    final length = entry?.compressedSize;
    if (entry == null || offset == null || length == null) {
      throw Exception('no database inside ${basename(archive.path)}');
    }

    // The data starts after the entry's own header, whose name and extra
    // field can differ in length from those in the index.
    final file = await archive.open();
    final int start;
    try {
      await file.setPosition(offset);
      final header = ByteData.sublistView(await file.read(30));
      if (header.lengthInBytes < 30 ||
          header.getUint32(0, Endian.little) != 0x04034b50) {
        throw Exception('${basename(archive.path)} is damaged');
      }
      start = offset +
          30 +
          header.getUint16(26, Endian.little) +
          header.getUint16(28, Endian.little);
    } finally {
      await file.close();
    }

    final stored = archive.openRead(start, start + length);
    final Stream<List<int>> data = switch (entry.compressionMethod) {
      0 => stored,
      8 => stored.transform(ZLibDecoder(raw: true)),
      final method => throw Exception('unsupported zip method $method'),
    };
    final output = target.openWrite();
    try {
      await output.addStream(data);
    } finally {
      await output.close();
    }

    final expected = entry.uncompressedSize;
    final written = await target.length();
    if (expected != null && written != expected) {
      throw Exception('unpacked $written of $expected bytes');
    }
  }

  /// Copies just the translated sentences into a database of their own.
  static Future<void> _copySentences(
      File source, File target, LanguageSource download) async {
    final db = await openDatabase(target.path);
    try {
      await db.execute('''
        CREATE TABLE sentences (
          book_id TEXT NOT NULL,
          para_id INTEGER NOT NULL,
          line_id INTEGER NOT NULL,
          translation TEXT,
          PRIMARY KEY (book_id, para_id, line_id)
        ) WITHOUT ROWID
      ''');
      await db.execute('ATTACH DATABASE ? AS src', [source.path]);
      await db.execute('''
        INSERT INTO sentences (book_id, para_id, line_id, translation)
        SELECT book_id, para_id, line_id,
          ${DataPatches.translationColumn('translation')}
        FROM src.sentences
        WHERE translation IS NOT NULL AND translation <> ''
      ''');
      await db.execute('DETACH DATABASE src');
      await db.execute(
          'PRAGMA user_version = ${DataPatches.languageFileVersion}');
      // Which download this came from, to compare with the one online, and
      // a mark written last that the copy finished.
      await db.execute(
          'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT)');
      await db.transaction((txn) async {
        for (final entry in {
          'source_modified': download.modified,
          'source_size': download.size?.toString(),
          'installed': DateTime.now().toUtc().toIso8601String(),
        }.entries) {
          await txn.rawInsert(
              'INSERT INTO meta (key, value) VALUES (?, ?)',
              [entry.key, entry.value]);
        }
        await txn.rawInsert(
            "INSERT INTO meta (key, value) VALUES ('complete', '1')");
      });
    } finally {
      await db.close();
    }
  }
}

/// A language download as the server describes it: when it was last
/// changed, and its size.
class LanguageSource {
  /// The server's `Last-Modified`, kept as the text it sent so two can be
  /// compared exactly.
  final String? modified;
  final int? size;

  const LanguageSource(this.modified, this.size);

  factory LanguageSource.fromHeaders(Headers headers) => LanguageSource(
        headers.value('last-modified'),
        int.tryParse(headers.value('content-length') ?? ''),
      );

  /// When it was last changed, or null if the server did not say.
  DateTime? get date {
    if (modified == null) return null;
    try {
      return HttpDate.parse(modified!);
    } catch (_) {
      return null;
    }
  }

  /// The same download: same date and, where both are known, same size.
  bool sameAs(LanguageSource other) =>
      modified != null &&
      modified == other.modified &&
      (size == null || other.size == null || size == other.size);
}
