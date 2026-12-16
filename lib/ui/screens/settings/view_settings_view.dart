import 'package:tipitaka_pali/data/flex_theme_data.dart';
import 'package:flutter/material.dart';
import 'package:tipitaka_pali/ui/screens/dictionary/widget/dict_content_view.dart';
import 'package:tipitaka_pali/ui/widgets/xray_icon.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:tipitaka_pali/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:streaming_shared_preferences/streaming_shared_preferences.dart';
import 'package:tipitaka_pali/providers/font_provider.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/services/tts/tts_service.dart';
import 'package:tipitaka_pali/services/language_installer.dart';
import 'package:tipitaka_pali/services/provider/shown_languages_provider.dart';
import 'package:tipitaka_pali/services/provider/theme_change_notifier.dart';
import 'package:tipitaka_pali/ui/screens/home/openning_books_provider.dart';
import 'package:tipitaka_pali/ui/screens/reader/mobile_reader_container.dart';
import 'package:tipitaka_pali/ui/screens/settings/language_settings.dart';
import 'package:tipitaka_pali/utils/platform_info.dart';

class ViewSettingsView extends StatefulWidget {
  final bool isMobilePopup;

  // Default to false so your main settings page stays exactly the same
  const ViewSettingsView({super.key, this.isMobilePopup = false});
  @override
  State<ViewSettingsView> createState() => _ViewSettingsViewState();
}

class _ViewSettingsViewState extends State<ViewSettingsView> {
  late bool _hideScrollbar;
  late bool _hideTtsControls;
  late final StreamingSharedPreferences rxPrefs;

  @override
  void initState() {
    super.initState();
    rxPrefs = Provider.of<StreamingSharedPreferences>(context, listen: false);
    _hideScrollbar = rxPrefs
        .getBool(hideScrollbarPref, defaultValue: defaultHideScrollbar)
        .getValue();
    _hideTtsControls = rxPrefs
        .getBool(hideTtsControlsPref, defaultValue: defaultHideTtsControls)
        .getValue();
  }

  @override
  @override
  Widget build(BuildContext context) {
    final List<Widget> settingWidgets = [
      if (!widget.isMobilePopup) ...[
        _getUiFontSizeSlider(),
        const Divider(),
        _getDictionaryFontSizeSlider(),
        const Divider(),
      ],
      // Up and down or side to side, from the phone's reader, whose top bar
      // now holds the tabs instead of a button for it.
      if (widget.isMobilePopup && Mobile.isPhone(context)) ...[
        // A− and A+, which the phone's control bar no longer has room for;
        // the text can also be pinched.
        _getTextSize(),
        _getScrollDirection(),
        const Divider(),
      ],
      _getTextDisplayModeRadio(),
      const Divider(),
      _getPaliTextColorSetting(),
      const Divider(),
      _getTranslationColorSetting(),
      const Divider(),
      _getHideScrollbarSwitch(),
      _getHideTtsControlsSwitch(),
      // Books side by side, here and in the reader's quick view settings,
      // so they can be laid out from where they are read. Only where there
      // is room for more than one: computers and tablets.
      if (PlatformInfo.isDesktop || Mobile.isTablet(context)) ...[
        const Divider(),
        _getMultiTabsModeSwitch(),
        const Divider(),
        _getNewTabAtEndSwitch(),
      ],
      if (!widget.isMobilePopup) ...[
        const Divider(),
        _getExpandedBookListSwitch(),
        const SizedBox(height: 10),
      ],
    ];

    if (widget.isMobilePopup) {
      return SizedBox(
        width:
            450, // <-- This forces the Dialog to be a normal width on Desktop!
        child: Theme(
          data: Theme.of(context).copyWith(
            visualDensity: VisualDensity.compact,
            listTileTheme: const ListTileThemeData(
              dense: true,
              minVerticalPadding: 0,
            ),
            dividerTheme: const DividerThemeData(
              space: 10,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: settingWidgets,
            ),
          ),
        ),
      );
    }
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.visibility),
        title: Text(
          AppLocalizations.of(context)!.viewSettings,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        children: settingWidgets,
      ),
    );
  }

  Widget _getTextSize() {
    final l10n = AppLocalizations.of(context)!;
    final fonts = context.watch<ReaderFontProvider>();
    return ListTile(
      title: Text(l10n.textSize),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            tooltip: l10n.decreaseFontSize,
            onPressed: fonts.onDecreaseFontSize,
          ),
          Text('${fonts.fontSize}'),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: l10n.increaseFontSize,
            onPressed: fonts.onIncreaseFontSize,
          ),
        ],
      ),
    );
  }

  Widget _getScrollDirection() {
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder<BookViewMode>(
      valueListenable: MobileReaderContainer.bookViewMode,
      builder: (context, mode, _) => ListTile(
        title: Text(l10n.scrolling),
        trailing: SegmentedButton<BookViewMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
                value: BookViewMode.vertical,
                icon: const Icon(Icons.swap_vert),
                tooltip: l10n.scrollUpDown),
            ButtonSegment(
                value: BookViewMode.horizontal,
                icon: const Icon(Icons.swap_horiz),
                tooltip: l10n.scrollSideways),
          ],
          selected: {mode},
          onSelectionChanged: (selected) {
            MobileReaderContainer.bookViewMode.value = selected.first;
            Prefs.bookViewModeIndex = selected.first.index;
          },
        ),
      ),
    );
  }

  /// One switch for the Pali and one for each installed translation.
  ///
  /// Switching off keeps the language on the device; removing one is in
  /// Settings › Translations, not here. Something always stays on, so the
  /// switch for the last thing showing is disabled rather than leaving an
  /// empty page.
  Widget _getTextDisplayModeRadio() {
    final shown = context.watch<ShownLanguagesProvider>();
    // Bold depends on the theme notifier, which the switches also move.
    final isPaliBold = context.watch<ThemeChangeNotifier>().isPaliBold;
    final installed = shown.installed;

    return Padding(
      padding: const EdgeInsets.only(left: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16.0, top: 8.0, bottom: 8.0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.of(context)!.textDisplayMode,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.translate_outlined, size: 20),
                  tooltip: AppLocalizations.of(context)!.translations,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const LanguageSettings()),
                  ),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: const Text('Pāḷi'),
            value: shown.paliShown,
            onChanged: shown.paliShown && !shown.canHidePali
                ? null
                : (on) => shown.setPaliShown(on),
          ),
          for (final code in installed)
            SwitchListTile(
              title: Text(LanguageInstaller.nameOf(code)),
              value: shown.isShown(code),
              onChanged: shown.isShown(code) && !shown.canHide(code)
                  ? null
                  : (on) => shown.setLanguageShown(code, on),
            ),
          if (installed.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                AppLocalizations.of(context)!.noTranslationsInstalled,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),

          // Only with both the Pali and a translation on screen. Beside the
          // Pali goes the first translation shown, the one at the top here.
          if (shown.paliShown && shown.shownLanguages.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 16.0),
              child: CheckboxListTile(
                title: Text(AppLocalizations.of(context)!.sideBySide),
                subtitle: Text(AppLocalizations.of(context)!.paliBeside(
                    LanguageInstaller.nameOf(shown.shownLanguages.first))),
                value: context.watch<ThemeChangeNotifier>().sideBySide,
                onChanged: (bool? value) {
                  if (value != null) {
                    context
                        .read<ThemeChangeNotifier>()
                        .onChangeSideBySide(value);
                  }
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ),

          // The commentary under the Pali it explains. Left out of the quick
          // view: the control bar has its own button for it.
          if (shown.paliShown && !widget.isMobilePopup)
            Padding(
              padding: const EdgeInsets.only(left: 16.0),
              child: CheckboxListTile(
                title: Text(AppLocalizations.of(context)!.xray),
                subtitle: Text(AppLocalizations.of(context)!.xraySubtitle),
                secondary: const XrayIcon(),
                value: context.watch<ThemeChangeNotifier>().xray,
                onChanged: (bool? value) {
                  if (value != null) {
                    context.read<ThemeChangeNotifier>().onChangeXray(value);
                  }
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ),

          // Only when the Pali is actually on screen.
          if (shown.paliShown)
            Padding(
              padding: const EdgeInsets.only(left: 16.0),
              child: CheckboxListTile(
                title: Text(AppLocalizations.of(context)!.boldPaliText),
                value: isPaliBold,
                onChanged: (bool? value) {
                  if (value != null) {
                    context
                        .read<ThemeChangeNotifier>()
                        .onChangeIsPaliBold(value);
                  }
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ),

          // With a translation on screen, on this page only: the quick view
          // keeps to the common switches.
          if (shown.shownLanguages.isNotEmpty && !widget.isMobilePopup)
            Padding(
              padding: const EdgeInsets.only(left: 16.0),
              child: CheckboxListTile(
                title: Text(AppLocalizations.of(context)!.italicTranslation),
                value: context.watch<ThemeChangeNotifier>().isTranslationItalic,
                onChanged: (bool? value) {
                  if (value != null) {
                    context
                        .read<ThemeChangeNotifier>()
                        .onChangeIsTranslationItalic(value);
                  }
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ),
        ],
      ),
    );
  }

  Widget _getPaliTextColorSetting() {
    // WATCH: Rebuilds the little color circle so it changes instantly
    final currentPaliColor = context.watch<ThemeChangeNotifier>().paliTextColor;

    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: ListTile(
        title: Text(AppLocalizations.of(context)!.paliTextColor),
        // The colour the page shows: the look's ink until one is chosen.
        trailing: _colorIndicator(currentPaliColor == defaultPaliTextColor
            ? Look.ink(dark: Prefs.pageIsDark)
            : Color(currentPaliColor)),
        onTap: () => _openColorPicker(
          AppLocalizations.of(context)!.paliTextColor,
          currentPaliColor,
          (colorValue) {
            // READ: Saves the color and notifies listeners
            context
                .read<ThemeChangeNotifier>()
                .onChangePaliTextColor(colorValue);
          },
          defaultColor: defaultPaliTextColor,
          themeColor: Look.ink(dark: Prefs.pageIsDark),
        ),
      ),
    );
  }

  Widget _getTranslationColorSetting() {
    // WATCH, as the Pāḷi colour does, so the circle follows a new choice.
    final current = context.watch<ThemeChangeNotifier>().translationColor;
    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: ListTile(
        title: Text(AppLocalizations.of(context)!.translationColor),
        // The colour the page shows: the look's until one is chosen.
        trailing: _colorIndicator(current == defaultTranslationColor
            ? Look.translation(dark: Prefs.pageIsDark)
            : Color(current)),
        onTap: () => _openColorPicker(
          AppLocalizations.of(context)!.translationColor,
          current,
          (colorValue) {
            // READ: Saves the color and notifies listeners
            context
                .read<ThemeChangeNotifier>()
                .onChangeTranslationColor(colorValue);
          },
          defaultColor: defaultTranslationColor,
          themeColor: Look.translation(dark: Prefs.pageIsDark),
        ),
      ),
    );
  }

  Widget _getUiFontSizeSlider() {
    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: Column(
        children: [
          Slider(
            value: Prefs.uiFontSize,
            min: 8,
            max: 24,
            divisions: 16,
            label: Prefs.uiFontSize.round().toString(),
            onChanged: (double value) {
              context.read<ThemeChangeNotifier>().onChangeFontSize(value);
            },
          ),
          Text(AppLocalizations.of(context)!.uiFontSize),
        ],
      ),
    );
  }

  Widget _getDictionaryFontSizeSlider() {
    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: Column(
        children: [
          Slider(
            value: Prefs.dictionaryFontSize.toDouble(),
            min: 8,
            max: maxDictionaryFontSize.toDouble(),
            divisions: maxDictionaryFontSize - 8,
            label: Prefs.dictionaryFontSize.toString(),
            onChanged: (double value) {
              setState(() {
                setDictionaryFontSize(value.toInt());
              });
            },
          ),
          Text(AppLocalizations.of(context)!.dictionaryFontSize),
        ],
      ),
    );
  }

  Widget _colorIndicator(Color color) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.grey.withOpacity(0.5), width: 2),
      ),
    );
  }

  Widget _getHideScrollbarSwitch() {
    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: ListTile(
        title: Text(AppLocalizations.of(context)!.hidescrollbars),
        trailing: Switch(
          onChanged: (value) async {
            setState(() => _hideScrollbar = value);
            await rxPrefs.setBool(hideScrollbarPref, _hideScrollbar);
          },
          value: _hideScrollbar,
        ),
      ),
    );
  }

  /// Hides the read aloud buttons, on phones over the text and on desktop in
  /// the control bar. Reading under way stops, since its stop button goes.
  Widget _getHideTtsControlsSwitch() {
    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: ListTile(
        title: const Text('Hide TTS controls'),
        trailing: Switch(
          onChanged: (value) async {
            setState(() => _hideTtsControls = value);
            if (value) context.read<TtsService>().stop();
            await rxPrefs.setBool(hideTtsControlsPref, _hideTtsControls);
          },
          value: _hideTtsControls,
        ),
      ),
    );
  }

  Widget _getMultiTabsModeSwitch() {
    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: Column(
        children: [
          ListTile(
            title: Text(AppLocalizations.of(context)!.multiViewsMode),
            trailing: Switch(
              onChanged: (value) {
                setState(() => Prefs.multiTabMode = value);
                context.read<OpenningBooksProvider>().layoutChanged();
              },
              value: Prefs.multiTabMode,
            ),
          ),
          if (Prefs.multiTabMode) _getNumTabsVisibleWidget(),
        ],
      ),
    );
  }

  Widget _getNumTabsVisibleWidget() {
    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: Text(AppLocalizations.of(context)!.numVisibleViews),
        ),
        const Spacer(),
        IconButton(
          onPressed: () => setState(() {
            if (Prefs.tabsVisible > 2) Prefs.tabsVisible--;
            context.read<OpenningBooksProvider>().layoutChanged();
          }),
          icon: const Icon(Icons.remove),
        ),
        Text(Prefs.tabsVisible.toString()),
        IconButton(
          onPressed: () => setState(() {
            if (Prefs.tabsVisible < 5) Prefs.tabsVisible++;
            context.read<OpenningBooksProvider>().layoutChanged();
          }),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }

  Widget _getNewTabAtEndSwitch() {
    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: ListTile(
        title: Text(AppLocalizations.of(context)!.newTabAtEnd),
        trailing: Switch(
          onChanged: (value) => setState(() => Prefs.isNewTabAtEnd = value),
          value: Prefs.isNewTabAtEnd,
        ),
      ),
    );
  }

  Widget _getExpandedBookListSwitch() {
    return Padding(
      padding: const EdgeInsets.only(left: 32.0),
      child: ListTile(
        title: const Text("Expanded Booklist"),
        trailing: Switch(
          onChanged: (value) => setState(() => Prefs.expandedBookList = value),
          value: Prefs.expandedBookList,
        ),
      ),
    );
  }

  /// [currentColor] is the saved value; [defaultColor], the value that
  /// means "the theme's colour", which is [themeColor] on this page. The
  /// picker opens on the colour the page shows, and OK with nothing moved
  /// leaves the theme's colour followed.
  void _openColorPicker(String title, int currentColor, Function(int) onSave,
      {required int defaultColor, required Color themeColor}) {
    final String cancelText = AppLocalizations.of(context)!.cancel;
    final String okText = AppLocalizations.of(context)!.ok;

    final followsTheme = currentColor == defaultColor;
    final int shown = followsTheme ? themeColor.toARGB32() : currentColor;
    int tempSelectedColor = shown;

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: Color(shown),
              onColorChanged: (Color color) {
                tempSelectedColor = color.value;
              },
              pickerAreaHeightPercent: 0.8,
              enableAlpha: false,
            ),
          ),
          actions: [
            // Back to the theme's colour, which then follows the theme.
            TextButton(
              child: const Text('Theme colour'),
              onPressed: () {
                onSave(defaultColor);
                Navigator.of(dialogContext).pop();
              },
            ),
            TextButton(
              child: Text(cancelText),
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
            ),
            TextButton(
              child: Text(okText),
              onPressed: () {
                if (!(followsTheme && tempSelectedColor == shown)) {
                  onSave(tempSelectedColor);
                }
                Navigator.of(dialogContext).pop();
              },
            ),
          ],
        );
      },
    );
  }
}
