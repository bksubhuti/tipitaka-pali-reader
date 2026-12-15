import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/flex_theme_data.dart';
import '../../data/page_papers.dart';
import '../../providers/font_provider.dart';
import '../../services/prefs.dart';
import '../../services/provider/script_language_provider.dart';
import '../../services/provider/theme_change_notifier.dart';
import '../screens/settings/view_settings_view.dart';
import '../../utils/pali_script_converter.dart';

/// The redesign's appearance panel, for quick changes while reading:
/// typeface, text size, margins and page. Opened from Aa beside the tabs.
/// Each change goes where Settings puts it, so the two agree; the full
/// lists stay in Settings.
Future<void> showAppearancePanel(BuildContext context, {Rect? anchor}) {
  return showDialog(
    context: context,
    barrierColor: Colors.transparent,
    builder: (context) {
      const panel = _AppearancePanel();
      if (anchor == null) return const Center(child: panel);
      // Just above the button, kept on the screen.
      final screen = MediaQuery.sizeOf(context);
      return Stack(children: [
        Positioned(
          left: (anchor.left - 24).clamp(8.0, max(8.0, screen.width - 388)),
          bottom: max(8.0, screen.height - anchor.top + 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: anchor.top - 16),
            child: const SingleChildScrollView(child: panel),
          ),
        ),
      ]);
    },
  );
}

class _AppearancePanel extends StatefulWidget {
  const _AppearancePanel();

  /// The redesign's three typefaces, for a quick choice; the rest are in
  /// Settings.
  static const typefaces = ['Gentium Plus', 'TPR Serif', 'Literata'];

  @override
  State<_AppearancePanel> createState() => _AppearancePanelState();
}

class _AppearancePanelState extends State<_AppearancePanel> {
  /// Whether the typefaces are shown under the Typeface row.
  bool _fonts = false;

  @override
  Widget build(BuildContext context) {
    const typefaces = _AppearancePanel.typefaces;
    final theme = Theme.of(context);
    final fonts = context.watch<ReaderFontProvider>();
    final themes = context.watch<ThemeChangeNotifier>();
    final roman =
        context.watch<ScriptLanguageProvider>().currentScript == Script.roman;
    final label = theme.textTheme.titleMedium;
    Widget row(String name, Widget trailing) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
          decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            Expanded(child: Text(name, style: label)),
            trailing,
          ]),
        );
    Widget stepper(String value, VoidCallback? less, VoidCallback? more) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.remove), onPressed: less),
          SizedBox(
              width: 44,
              child: Text(value, textAlign: TextAlign.center, style: label)),
          IconButton(icon: const Icon(Icons.add), onPressed: more),
        ]);

    final page = Prefs.selectedPageTheme;
    Widget pageChoice(PageTheme which, String name, Color colour, Color ink) {
      final on = page == which;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => themes.toggleTheme(which),
            child: Container(
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colour,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: on ? Look.heading(dark: false) : theme.dividerColor,
                    width: on ? 2 : 1),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Ā',
                    style: TextStyle(
                        fontFamily: 'Gentium Plus', fontSize: 22, color: ink)),
                Text(name, style: TextStyle(color: ink, fontSize: 13)),
              ]),
            ),
          ),
        ),
      );
    }

    final medium = pagePapers.length > 1 &&
            Prefs.instance.getInt(pagePaperPref) != null &&
            (Prefs.instance.getInt(pagePaperPref) ?? 0) > 0
        ? pagePapers[Prefs.instance.getInt(pagePaperPref)!].color
        : null;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        elevation: 6,
        shape: theme.dialogTheme.shape ??
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text('Appearance',
                      style: theme.textTheme.titleLarge?.copyWith(
                          fontFamily: 'Gentium Plus',
                          fontStyle: FontStyle.italic,
                          color: Look.heading(dark: Prefs.darkThemeOn))),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
              const SizedBox(height: 8),
              if (roman)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _fonts = !_fonts),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                        child: Row(children: [
                          Expanded(child: Text('Typeface', style: label)),
                          Text(fonts.selectedFont ?? '',
                              style: TextStyle(
                                  color: theme.iconTheme.color, fontSize: 15)),
                          const SizedBox(width: 8),
                          Icon(_fonts
                              ? Icons.keyboard_arrow_up
                              : Icons.chevron_right),
                        ]),
                      ),
                    ),
                  ),
                ),
              if (roman && _fonts)
                for (final f in typefaces)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: fonts.selectedFont == f
                          ? theme.colorScheme.surfaceContainerHigh
                          : theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => fonts.chooseFont(f),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          child: Row(children: [
                            Expanded(
                              child: Text(f,
                                  style: TextStyle(
                                      fontFamily: f,
                                      fontSize: 17,
                                      color: fonts.selectedFont == f
                                          ? Look.heading(
                                              dark: Prefs.darkThemeOn)
                                          : null)),
                            ),
                            if (fonts.selectedFont == f)
                              Icon(Icons.check,
                                  size: 20,
                                  color:
                                      Look.heading(dark: Prefs.darkThemeOn)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              row(
                  'Text size',
                  stepper(
                      '${fonts.fontSize}',
                      fonts.fontSize <= 10 ? null : fonts.onDecreaseFontSize,
                      fonts.fontSize >= 60 ? null : fonts.onIncreaseFontSize)),
              ValueListenableBuilder<double>(
                valueListenable: Prefs.lineSpacing,
                builder: (context, spacing, _) {
                  void set(double v) => Prefs.lineSpacing.value = double.parse(
                      v.clamp(Prefs.minLineSpacing, Prefs.maxLineSpacing)
                          .toStringAsFixed(2));
                  return row(
                      'Line spacing',
                      stepper(
                          spacing.toStringAsFixed(2),
                          spacing <= Prefs.minLineSpacing + 0.001
                              ? null
                              : () => set(spacing - 0.08),
                          spacing >= Prefs.maxLineSpacing - 0.001
                              ? null
                              : () => set(spacing + 0.08)));
                },
              ),
              ValueListenableBuilder<double>(
                valueListenable: Prefs.pageMargin,
                builder: (context, margin, _) {
                  void set(double v) => Prefs.pageMargin.value =
                      v.clamp(Prefs.minPageMargin, Prefs.maxPageMargin);
                  return row(
                      'Margins',
                      stepper(
                          '${margin.round()}',
                          margin <= Prefs.minPageMargin
                              ? null
                              : () => set(margin - 8),
                          margin >= Prefs.maxPageMargin
                              ? null
                              : () => set(margin + 8)));
                },
              ),
              const SizedBox(height: 4),
              Row(children: [
                pageChoice(PageTheme.light, 'Light', Look.page(dark: false),
                    Look.ink(dark: false)),
                pageChoice(PageTheme.medium, 'Paper',
                    medium ?? Look.parchment(), Look.ink(dark: false)),
                pageChoice(PageTheme.dark, 'Night', Look.page(dark: true),
                    Look.ink(dark: true)),
              ]),
              const SizedBox(height: 8),
              // Everything else about the page: translations, display,
              // the full font lists.
              TextButton(
                onPressed: () {
                  // Opened from the navigator, as this panel is gone.
                  final outer = Navigator.of(context).context;
                  Navigator.pop(context);
                  showDialog(
                    context: outer,
                    builder: (context) => Dialog(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: const SingleChildScrollView(
                          child: ViewSettingsView(isMobilePopup: true),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('More settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
