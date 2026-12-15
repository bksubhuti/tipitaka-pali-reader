import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/data/flex_theme_data.dart';
import 'package:tipitaka_pali/ui/widgets/colored_text.dart';
import 'package:tipitaka_pali/utils/font_utils.dart';

import '../../services/prefs.dart';
import '../../services/provider/script_language_provider.dart';
import '../../utils/pali_script.dart';
import '../../utils/pali_script_converter.dart';
import 'book.dart';
import 'category.dart';

abstract class ListItem {
  Widget build(BuildContext context);
}

/// The library's text a sixth larger than the menus', as in the redesign.
double get _librarySize => (Prefs.uiFontSize + 4) * 1.15;

/// A name in the library as it is read: "suttantapiṭaka (dīghanikāya)" is
/// "Dīghanikāya", Vinaya and Abhidhamma (whose names carry
/// "khuddakanikāya") their piṭaka, and in Roman a capital to begin. Other
/// scripts are left uncapitalized: they have no capitals.
String libraryName(String name, Script script) {
  var shown = name;
  final inner = RegExp(r'^(\S+piṭaka)\s*\(([^)]+)\)\s*$').firstMatch(name);
  if (inner != null) {
    shown = inner[2] == 'khuddakanikāya' && !inner[1]!.startsWith('suttanta')
        ? inner[1]!
        : inner[2]!;
  }
  if (script != Script.roman || shown.isEmpty) return shown;
  return shown[0].toUpperCase() + shown.substring(1);
}

/// A ListItem that contains data to display a heading.
class CategoryItem implements ListItem {
  final Category category;

  CategoryItem(this.category);

  @override
  Widget build(BuildContext context) {
    final script = context.read<ScriptLanguageProvider>().currentScript;
    // On one line, made smaller where it would not fit: a narrow panel
    // broke "saṃyuttanikāya" in the middle of the word.
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: ColoredText(
            PaliScript.getScriptOf(
                script: script, romanText: libraryName(category.name, script)),
            style: TextStyle(
                fontSize: _librarySize,
                fontWeight: FontWeight.w600,
                color: Look.heading(dark: Prefs.darkThemeOn),
                fontFamily: FontUtils.libraryFont(
                    script:
                        context.read<ScriptLanguageProvider>().currentScript)),
          ),
        ));
  }
}

/// A ListItem that contains data to display a message.
class BookItem implements ListItem {
  final Book book;

  /// For one of the books inside a volume that holds several (see
  /// VolumeParts): its name, and the pages of [book] it covers, [toPage]
  /// null for the last. The volume itself is what opens.
  final String? part;
  final int? fromPage;
  final int? toPage;

  BookItem(this.book, {this.part, this.fromPage, this.toPage});

  /// Whether [page] of [book] is in this item: any page, for a whole book.
  bool covers(int page) =>
      (fromPage == null || page >= fromPage!) &&
      (toPage == null || page <= toPage!);

  @override
  Widget build(BuildContext context) => Card(
        shadowColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: ColoredText(
              PaliScript.getScriptOf(
                  script: context.read<ScriptLanguageProvider>().currentScript,
                  romanText: libraryName(part ?? book.name,
                      context.read<ScriptLanguageProvider>().currentScript)),
              style: TextStyle(
                  fontSize: _librarySize,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColor,
                  fontFamily: FontUtils.libraryFont(
                      script: context
                          .read<ScriptLanguageProvider>()
                          .currentScript))),
        ),
      );
}
