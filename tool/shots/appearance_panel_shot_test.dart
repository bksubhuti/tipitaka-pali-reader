// A picture of the Appearance panel, to look at: run with
// flutter test --update-goldens tool/shots/appearance_panel_shot_test.dart
// The pictures land in tool/shots/shots/ (not kept in git).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tipitaka_pali/providers/font_provider.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/services/provider/script_language_provider.dart';
import 'package:tipitaka_pali/services/provider/theme_change_notifier.dart';
import 'package:tipitaka_pali/ui/widgets/appearance_panel.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(
        ByteData.view(File('assets/fonts/$f').readAsBytesSync().buffer)));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefs.init();
  });
  for (final (name, values) in [
    ('parchment', <String, Object>{'selectedPageColor': 1, 'darkThemeOn': false}),
    ('night', <String, Object>{'selectedPageColor': 2, 'darkThemeOn': true}),
  ]) {
    testWidgets('appearance panel, $name', (tester) async {
      for (final e in values.entries) {
        final v = e.value;
        if (v is bool) await Prefs.instance.setBool(e.key, v);
        if (v is int) await Prefs.instance.setInt(e.key, v);
      }
      await tester.runAsync(() async {
        await _font('Inter', ['Inter.ttf']);
        await _font('Gentium Plus', ['GentiumPlus-Regular.ttf']);
        await _font('TPR Serif', ['TPRSerif.ttf', 'TPRSerif-Italic.ttf']);
        await _font('Literata', ['Literata.ttf']);
        await _font('MaterialIcons', []);
      });
      final icons = File(
          '${Platform.environment['FLUTTER_ROOT'] ?? '/Users/bhantesubhuti/development/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (icons.existsSync()) {
        await tester.runAsync(() async {
          final l = FontLoader('MaterialIcons')
            ..addFont(Future.value(
                ByteData.view(icons.readAsBytesSync().buffer)));
          await l.load();
        });
      }
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.5;
      final themes = ThemeChangeNotifier();
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: themes),
          ChangeNotifierProvider(create: (_) => ReaderFontProvider()),
          ChangeNotifierProvider(create: (_) => ScriptLanguageProvider()),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: themes.isDarkMode ? themes.darkTheme : themes.themeData,
          home: Builder(
              builder: (context) => Scaffold(
                  body: Center(
                      child: TextButton(
                          onPressed: () => showAppearancePanel(context),
                          child: const Text('open'))))),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('shots/appearance_$name.png'));
    });
  }
}
