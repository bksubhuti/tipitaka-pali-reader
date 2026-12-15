import 'package:flutter/material.dart';
import 'package:tipitaka_pali/ui/screens/settings/language_settings.dart';
import 'package:tipitaka_pali/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/services/provider/bookmark_provider.dart';
import 'package:tipitaka_pali/services/provider/theme_change_notifier.dart';
import 'package:tipitaka_pali/ui/screens/settings/sync_settings.dart';
import 'package:tipitaka_pali/ui/screens/settings/theme_settings_view.dart';
import 'package:tipitaka_pali/ui/screens/settings/tools_settings.dart';
import 'package:tipitaka_pali/ui/screens/settings/view_settings_view.dart';
import 'package:tipitaka_pali/ui/widgets/select_dictionary_widget.dart';
import 'package:tipitaka_pali/ui/widgets/select_language_widget.dart';
import 'package:tipitaka_pali/ui/widgets/select_paper_widget.dart';
import 'package:tipitaka_pali/ui/screens/settings/dpd_settings_view.dart';
import 'package:tipitaka_pali/ui/screens/settings/ai_settings_view.dart';

import 'general_settings_view.dart';
import 'help_about.dart';
import 'script_setting_view.dart';

class SettingPage extends StatelessWidget {
  const SettingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final sc = ScrollController(); // for auto scroll

    return Scaffold(
        extendBody: true,
        appBar: AppBar(
          title: Text(AppLocalizations.of(context)!.settings),
          actions: const [],
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: ListView(
            controller: sc, // Attach the ScrollController to ListVie
            children: <Widget>[
              const SizedBox(height: 16),
              const DictionarySettingView(),
              const DPDSettingsView(),
              const ThemeSettingView(),
              const LanguageSettingView(),
              const TranslationSettingsView(),
              const ScriptSettingView(),
              const GeneralSettingsView(),
              const ViewSettingsView(),
              const HelpAboutView(),
              ChangeNotifierProvider<BookmarkNotifier>(
                create: (context) => BookmarkNotifier(),
                child: const SyncSettingsView(),
              ),
              const AiSettingsView(),
              ToolsSettingsView(scrollController: sc),
            ],
          ),
        ));
  }
}

class DarkModeSettingView extends StatelessWidget {
  const DarkModeSettingView({super.key});

  @override
  Widget build(BuildContext context) {
    // The medium and the dark page can each have a paper.
    final isMedium = !context.watch<ThemeChangeNotifier>().isSelected[0];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The buttons under the name, as the paper and the colour: beside
        // it, a narrow panel broke the name ("Pag e").
        ListTile(
          subtitle: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Consumer<ThemeChangeNotifier>(
              builder: ((context, themeChangeNotifier, child) => ToggleButtons(
                    onPressed: (int index) {
                      final themeNotifier = Provider.of<ThemeChangeNotifier>(
                          context,
                          listen: false);
                      themeNotifier.toggleTheme(PageTheme.values[index]);
                    },
                    isSelected: context.read<ThemeChangeNotifier>().isSelected,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 36),
                    children: const <Widget>[
                      Icon(Icons.wb_sunny, size: 20),
                      Icon(Icons.color_lens, size: 20),
                      Icon(Icons.bedtime, size: 20),
                    ],
                  ))),
            ),
          ),
          title: Text(
            AppLocalizations.of(context)!.darkMode,
          ),
        ),
        // The paper, for the medium and the dark page.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            axis: Axis.vertical,
            child: child,
          ),
          child: isMedium
              ? ListTile(
                  title: Text(AppLocalizations.of(context)!.paper),
                  // Under the name, not beside it: a narrow panel left the name a
                  // letter to a line.
                  subtitle: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: const SelectPaperWidget()),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class LanguageSettingView extends StatelessWidget {
  const LanguageSettingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.language_outlined),
        title: Text(
          AppLocalizations.of(context)!.language,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        // Under the name, as the chosen translation is under Translations:
        // beside it, a narrow panel left the name a letter to a line.
        subtitle: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SelectLanguageWidget()),
      ),
    );
  }
}

class DictionarySettingView extends StatelessWidget {
  const DictionarySettingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.sort_by_alpha_outlined),
        title: Text(AppLocalizations.of(context)!.dictionaries,
            style: Theme.of(context).textTheme.titleLarge),
        children: const [SelectDictionaryWidget()],
      ),
    );
  }
}
