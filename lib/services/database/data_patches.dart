import 'package:sqflite/sqflite.dart';
import 'package:tipitaka_pali/app.dart';

/// DATA PATCHES — corrections the app makes to the shipped databases.
///
/// A database version bump makes every reader download and install the data
/// again, so a mistake found in the data is patched here in code, on the
/// reader's device, and fixed at its source in the next data release that
/// happens anyway.
///
/// Every patch is listed in this file, including the ones that live in code
/// elsewhere, with what is wrong in the data and when the patch comes out.
///
/// WHEN MAKING A NEW DATA RELEASE: fix each entry below in the databases
/// (tpr_extension.db / epitaka.db), then delete the entry and its code. A
/// patch must stay harmless on fixed data until then: each one matches only
/// the wrong rows, so on a corrected database it changes nothing.
///
/// Database version 64 fixed in the data what was patched here: the five
/// second volumes whose page 1 began at paragraph 1, the page_break position
/// index (#345), tika_sa_05's stray page and the doubled pages, and books'
/// page ranges (tools/epitaka_migration/data_fixes.sql).
///
/// Patches in code elsewhere, to remove when the data is fixed:
///
/// * X-ray link terms. The shipped `book_links` leaves out the word ePitaka
///   records with each link, so the term is read from the bold that opens
///   the commentary sentence (`XrayRepo.termOf`). Fix: ship the word with
///   each link.
/// * End of a volume. A TPR book that is one volume of a longer ePitaka book
///   has no break after its last page, so the reader stops that page where
///   the next volume begins (`SentencePageContentRepository
///   ._nextVolumeStart`). page_break has no way to mark an end, so this
///   stays until it has one.
/// * "Q " before translations (ePitaka's data, not ours). 678,156 of the
///   1,265,938 Hindi sentences (127 of 286 books, epitaka_hi.zip of
///   2026-11-06) begin with a literal "Q ", which the reader showed. A
///   language is copied without it ([translationColumn]), and a file
///   installed before this is cleaned once in the background
///   (`DatabaseHelper.cleanLanguageFiles`, marked by `user_version`).
///   Fix: ask ePitaka to drop it; the code can stay while any language
///   file could still hold it.
///
/// Faults in ePitaka's text that the shipped epitaka.db is cleaned of
/// (tools/epitaka_migration/build_shipping_db.py, clean_text):
///
/// * The Sīhaḷa-collection books (VRI e12xx) carry their printed page
///   numbers glued to the words, "DasādoO0.7 sarā". To report to ePitaka.
class DataPatches {
  DataPatches._();

  /// The `user_version` of a language file that has had the fixes below.
  /// An older file is cleaned once, then marked with it.
  static const languageFileVersion = 1;

  /// A translation column as it should be shown: without the "Q " that
  /// begins half the Hindi sentences.
  static String translationColumn(String column) =>
      "CASE WHEN $column GLOB 'Q *' THEN substr($column, 3) ELSE $column END";

  /// Cleans an attached language file installed before the fixes, once.
  /// Returns the rows changed.
  static Future<int> cleanLanguage(Database db, String code) async {
    final schema = 'lang_$code';
    final version = await db.rawQuery('PRAGMA $schema.user_version');
    if ((version.first.values.first as int? ?? 0) >= languageFileVersion) {
      return 0;
    }
    final n = await db.rawUpdate(
        'UPDATE $schema.sentences '
        "SET translation = substr(translation, 3) "
        "WHERE translation GLOB 'Q *'");
    await db.execute('PRAGMA $schema.user_version = $languageFileVersion');
    if (n > 0) myLogger.i('data patch: $code translations lost "Q " ($n rows)');
    return n;
  }
}
