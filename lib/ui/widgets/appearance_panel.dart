import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/flex_theme_data.dart';
import '../../data/page_papers.dart';
import '../../providers/font_provider.dart';
import '../../services/prefs.dart';
import '../../services/provider/script_language_provider.dart';
import '../../services/provider/theme_change_notifier.dart';
import '../../utils/pali_script_converter.dart';
import '../screens/settings/view_settings_view.dart';

/// Iuliu Pop's Appearance menu from the redesign (reader_menus.dart), its
/// rows, steps and page samples drawn as his are, on TPR's own settings:
/// each change goes where Settings puts it. Opened from Aa on the control
/// bar, just above it.
Future<void> showAppearancePanel(BuildContext context,
    {Rect? anchor, bool fromTop = false}) {
  return showDialog(
    context: context,
    barrierColor: Colors.transparent,
    builder: (context) {
      final media = MediaQuery.of(context);
      final compact = media.size.width < 600;
      const panel = SizedBox(width: 390, child: _AppearancePanel());
      // From Aa on the tab strip: under it at the right, as in the redesign.
      if (fromTop && !compact) {
        return const Padding(
          padding: EdgeInsets.fromLTRB(12, 44, 12, 12),
          child: Align(alignment: Alignment.topRight, child: panel),
        );
      }
      // On a phone at the bottom, within reach; else above the anchor.
      if (compact || anchor == null) {
        return const Padding(
          padding: EdgeInsets.all(12),
          child: Align(alignment: Alignment.bottomCenter, child: panel),
        );
      }
      return Stack(children: [
        Positioned(
          left: (anchor.left - 24)
              .clamp(12.0, max(12.0, media.size.width - 402)),
          bottom: max(12.0, media.size.height - anchor.top + 10),
          top: 12,
          child: const Align(alignment: Alignment.bottomLeft, child: panel),
        ),
      ]);
    },
  );
}

/// The redesign's colours, from the page the reader has chosen.
class _Paper {
  _Paper(BuildContext context)
      : dark = Prefs.darkThemeOn,
        page = Theme.of(context).colorScheme.surface,
        selected = Theme.of(context).colorScheme.surfaceContainerHigh,
        rule = Theme.of(context).dividerColor;
  final bool dark;
  final Color page, selected, rule;
  Color get note => Look.note(dark: dark);
  Color get ink => Look.ink(dark: dark);
  Color get muted => Look.muted(dark: dark);
  Color get action => Look.heading(dark: dark);

  // His type: ui/body, ui/label and ui/tab.
  TextStyle body(Color c) => TextStyle(
      fontFamily: 'Inter', fontSize: 14, height: 22 / 14, color: c);
  TextStyle label(Color c) => TextStyle(
      fontFamily: 'Inter',
      fontSize: 13,
      height: 20 / 13,
      fontWeight: FontWeight.w500,
      color: c);
}

class _AppearancePanel extends StatefulWidget {
  const _AppearancePanel();

  @override
  State<_AppearancePanel> createState() => _AppearancePanelState();
}

class _AppearancePanelState extends State<_AppearancePanel> {
  bool _fonts = false;
  bool _scripts = false;

  @override
  Widget build(BuildContext context) {
    final p = _Paper(context);
    final fonts = context.watch<ReaderFontProvider>();
    final themes = context.watch<ThemeChangeNotifier>();
    final scripts = context.watch<ScriptLanguageProvider>();
    final roman = scripts.currentScript == Script.roman;
    final font = fonts.selectedFont ?? 'Gentium Plus';

    Widget row(String label, VoidCallback tap,
        {String? value, bool selected = false, String? face, IconData? icon}) {
      return Material(
        color: selected ? p.selected : p.page,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.fromLTRB(16, 9, 14, 9),
            child: Row(children: [
              Expanded(
                child: Text(label,
                    style: p
                        .body(selected ? p.action : p.ink)
                        .copyWith(fontWeight: FontWeight.w500, fontFamily: face)),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 145),
                  child: Text(value,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: p.body(p.muted)),
                ),
              ],
              const SizedBox(width: 10),
              Icon(selected ? Icons.check : icon ?? Icons.chevron_right,
                  size: 16, color: p.action),
            ]),
          ),
        ),
      );
    }

    Widget step(String name, String value, VoidCallback? less,
        VoidCallback? more) {
      Widget tool(IconData icon, String tip, VoidCallback? tap) => IconButton(
            icon: Icon(icon, size: 20),
            color: p.action,
            disabledColor: p.muted.withValues(alpha: 0.4),
            tooltip: tip,
            onPressed: tap,
          );
      return Material(
        color: p.page,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
          child: Row(children: [
            Expanded(child: Text(name, style: p.body(p.ink))),
            tool(Icons.remove, 'Decrease $name', less),
            Text(value, style: p.label(p.action)),
            tool(Icons.add, 'Increase $name', more),
          ]),
        ),
      );
    }

    final page = Prefs.selectedPageTheme;
    final paperIndex = Prefs.instance.getInt(pagePaperPref) ?? 0;
    Widget sample(PageTheme which, String name, Color colour, Color ink) {
      final active = page == which;
      return Expanded(
        child: Material(
          color: colour,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                  color: active ? p.action : p.muted, width: active ? 2 : 1)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => themes.toggleTheme(which),
            child: Container(
              constraints: const BoxConstraints(minHeight: 72),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Ā',
                    style: TextStyle(
                        fontFamily: 'Gentium Plus',
                        fontSize: 23,
                        height: 34 / 23,
                        color: ink)),
                Text(name, style: p.label(ink), textAlign: TextAlign.center),
              ]),
            ),
          ),
        ),
      );
    }

    final children = <Widget>[
      if (roman) ...[
        row('Typeface', () => setState(() => _fonts = !_fonts),
            value: font,
            icon: _fonts ? Icons.keyboard_arrow_up : Icons.chevron_right),
        if (_fonts)
          for (final face in {'Gentium Plus', 'TPR Serif', 'Literata', font})
            row(face, () {
              fonts.chooseFont(face);
              setState(() => _fonts = false);
            }, selected: face == font, face: face),
      ],
      row('Script', () => setState(() => _scripts = !_scripts),
          value: scripts.currentScriptInfo.nameInLocale,
          icon: _scripts ? Icons.keyboard_arrow_up : Icons.chevron_right),
      if (_scripts)
        for (final info in listOfScripts)
          row(info.nameInLocale, () {
            scripts.onLanguageChage(info);
            setState(() => _scripts = false);
          }, selected: info.script == scripts.currentScript),
      step(
          'Text size',
          '${fonts.fontSize}',
          fonts.fontSize <= 16 ? null : fonts.onDecreaseFontSize,
          fonts.fontSize >= 56 ? null : fonts.onIncreaseFontSize),
      ValueListenableBuilder<double>(
        valueListenable: Prefs.lineSpacing,
        builder: (context, v, _) {
          void set(double x) => Prefs.lineSpacing.value = double.parse(x
              .clamp(Prefs.minLineSpacing, Prefs.maxLineSpacing)
              .toStringAsFixed(2));
          return step(
              'Line spacing',
              v.toStringAsFixed(2),
              v <= Prefs.minLineSpacing + .0001 ? null : () => set(v - .05),
              v >= Prefs.maxLineSpacing - .0001 ? null : () => set(v + .05));
        },
      ),
      ValueListenableBuilder<double>(
        valueListenable: Prefs.pageMargin,
        builder: (context, v, _) {
          void set(double x) => Prefs.pageMargin.value =
              x.clamp(Prefs.minPageMargin, Prefs.maxPageMargin);
          return step(
              'Margins',
              '${v.round()}',
              v <= Prefs.minPageMargin ? null : () => set(v - 4),
              v >= Prefs.maxPageMargin ? null : () => set(v + 4));
        },
      ),
      Divider(height: 1, color: p.rule),
      Row(children: [
        sample(PageTheme.light, 'Paper', Look.page(dark: false),
            Look.ink(dark: false)),
        const SizedBox(width: 8),
        sample(
            PageTheme.medium,
            paperIndex == 0 ? 'Parchment' : 'Your paper',
            paperIndex == 0
                ? Look.parchment()
                : pagePapers[paperIndex].color ?? Look.parchment(),
            Look.ink(dark: false)),
        const SizedBox(width: 8),
        sample(PageTheme.dark, 'Night', Look.page(dark: true),
            Look.ink(dark: true)),
      ]),
      row('Show textual variants',
          () => themes.onChangeShowAlternatePali(!themes.showAlternatePali),
          selected: themes.showAlternatePali,
          value: themes.showAlternatePali ? 'On' : 'Off'),
      row('More settings', () {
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
      }),
      FilledButton(
        onPressed: () => Navigator.pop(context),
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          backgroundColor: p.action,
          foregroundColor: p.page,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: p.body(p.page).copyWith(fontWeight: FontWeight.w500),
        ),
        child: const Text('Done'),
      ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
              color: Color(0x24352a20), blurRadius: 24, offset: Offset(0, 7)),
          BoxShadow(
              color: Color(0x10352a20), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Material(
        color: p.note,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: p.rule)),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text('Appearance',
                      style: TextStyle(
                          fontFamily: 'TPR Serif',
                          fontStyle: FontStyle.italic,
                          fontSize: 20,
                          height: 1.3,
                          color: p.ink)),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  color: p.action,
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: children,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
