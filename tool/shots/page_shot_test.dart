// A block of the reader's page as TPR draws it, to compare by eye with the
// redesign: flutter test --update-goldens tool/shots/page_shot_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tipitaka_pali/business_logic/models/book.dart';
import 'package:tipitaka_pali/providers/font_provider.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/services/provider/script_language_provider.dart';
import 'package:tipitaka_pali/services/provider/shown_languages_provider.dart';
import 'package:tipitaka_pali/services/provider/theme_change_notifier.dart';
import 'package:tipitaka_pali/services/repositories/book_repo.dart';
import 'package:tipitaka_pali/services/repositories/bookmark_repo.dart';
import 'package:tipitaka_pali/services/repositories/page_content_repo.dart';
import 'package:tipitaka_pali/services/tts/tts_service.dart';
import 'package:tipitaka_pali/ui/screens/reader/controller/reader_view_controller.dart';
import 'package:tipitaka_pali/ui/screens/reader/widgets/pali_page_widget.dart';
import 'package:tipitaka_pali/utils/page_composer.dart';
import 'package:tipitaka_pali/utils/pali_script_converter.dart';

class _Pages extends Fake implements PageContentRepository {}

class _Books extends Fake implements BookRepository {}

class _Marks extends Fake implements BookmarkRepository {}

class _Voice extends Fake implements TtsEngine {
  @override
  void Function(String text, int start)? onWord;
}

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(
        ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await loader.load();
}

// Composed as the reader composes a page: a section heading with its
// translation, then a paragraph of two sentences.
final _block = PageComposer.compose([
  const PageSentence(
      paraId: 10,
      lineId: 1,
      pali: 'majjhimasīlaṃ',
      headingLevel: 3,
      translations: ['The Middle Morality']),
  const PageSentence(
      paraId: 11,
      lineId: 1,
      paraNum: '11',
      pali: '11. “yathā vā paneke bhonto samaṇabrāhmaṇā saddhādeyyāni '
          'bhojanāni bhuñjitvā te evarūpaṃ bījagāmabhūtagāmasamārambhaṃ '
          'anuyuttā viharanti;',
      translations: [
        '‘Whereas some honourable recluses and brahmins, while living on '
            'food offered by the faithful, continuously cause damage to seed '
            'and plant life—’'
      ]),
  const PageSentence(
      paraId: 11,
      lineId: 2,
      pali: 'iti evarūpā bījagāmabhūtagāmasamārambhā paṭivirato samaṇo '
          'gotamo’ti.',
      translations: ['‘the recluse Gotama abstains from damaging seed and plant life.’']),
], languages: ['en']);

void main() {
  testWidgets('page block', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'selectedPageColor': 1, 'fontSize': 22, 'translationFont_en': 'Noto Serif'});
    await Prefs.init();
    await tester.runAsync(() async {
      await _font('Gentium Plus', [
        'assets/fonts/GentiumPlus-Regular.ttf',
        'assets/fonts/GentiumPlus-Italic.ttf'
      ]);
      await _font('TPR Serif',
          ['assets/fonts/TPRSerif.ttf', 'assets/fonts/TPRSerif-Italic.ttf']);
      await _font('Inter', ['assets/fonts/Inter.ttf']);
      await _font('Noto Serif',
          ['assets/fonts/NotoSerif-VariableFont_wdth,wght.ttf']);
    });
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 2;
    final themes = ThemeChangeNotifier();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themes),
        ChangeNotifierProvider(create: (_) => ReaderFontProvider()),
        ChangeNotifierProvider(create: (_) => ScriptLanguageProvider()),
        ChangeNotifierProvider(create: (_) => TtsService(engine: _Voice())),
        ChangeNotifierProvider(
            create: (c) => ShownLanguagesProvider(c.read<ThemeChangeNotifier>())),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: themes.themeData,
        home: Builder(builder: (context) {
          final vc = ReaderViewController(
              context: context,
              pageContentRepository: _Pages(),
              bookRepository: _Books(),
              bookmarkRepository: _Marks(),
              book: Book(id: 'dn2', name: 'DN 2'),
              bookUuid: 'shot')
            ..bookmarks = [];
          return ChangeNotifierProvider.value(
            value: vc,
            child: Scaffold(
              backgroundColor: Theme.of(context).colorScheme.surface,
              // One widget a block, as the reader's list draws a page.
              body: SingleChildScrollView(
                child: Column(children: [
                  for (final (i, b) in PageComposer.blocksOf(_block).indexed)
                    PaliPageWidget(
                        pageNumber: 1,
                        htmlContent: b,
                        script: Script.roman,
                        blockIndex: i,
                        isFirstChunkOfPage: i == 0),
                ]),
              ),
            ),
          );
        }),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(
        find.byType(Scaffold), matchesGoldenFile('shots/page.png'));
  });
}
