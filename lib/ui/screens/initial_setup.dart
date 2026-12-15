import 'dart:io';

import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:tipitaka_pali/ui/screens/language_choice.dart';
import 'package:flutter/services.dart';
import 'package:tipitaka_pali/l10n/app_localizations.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';
import 'package:tipitaka_pali/business_logic/view_models/initial_setup_service.dart';
import 'package:tipitaka_pali/providers/initial_setup_notifier.dart';
import 'package:tipitaka_pali/services/database/database_helper.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/ui/screens/settings/download_service.dart';
import 'package:tipitaka_pali/ui/dialogs/extension_prompt_dialog.dart';
import 'package:tipitaka_pali/ui/screens/settings/download_view.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../dialogs/reset_dialog.dart';
import 'package:tipitaka_pali/ui/widgets/step_progress.dart';

class InitialSetup extends StatefulWidget {
  final bool isUpdateMode;
  const InitialSetup({super.key, this.isUpdateMode = false});

  @override
  State<InitialSetup> createState() => _InitialSetupState();
}

class _InitialSetupState extends State<InitialSetup> {
  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    // Started once, here. Started from build(), as it was, any rebuild of
    // this screen (a theme or locale change, a resize) began a second setup
    // over the first, deleting and copying the database again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      InitialSetupService(
              context,
              Provider.of<InitialSetupNotifier>(context, listen: false),
              widget.isUpdateMode)
          .setUp(widget.isUpdateMode);
    });
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final initialSetupNotifier =
        Provider.of<InitialSetupNotifier>(context, listen: false);
    return Material(
      // NOTE by Rydmike: Annotated region example for
      // Android: No AppBar status scrim and no sys nav scrim.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: FlexColorScheme.themedSystemNavigationBar(
          context,
          noAppBar: true,
          systemNavBarStyle: FlexSystemNavBarStyle.transparent,
          useDivider: false,
        ),
        child: ChangeNotifierProvider.value(
          value: initialSetupNotifier,
          child: Center(
            child: _buildHomeView(context, initialSetupNotifier),
          ),
        ),
      ),
    );
  }

  Widget _buildHomeView(BuildContext context, InitialSetupNotifier notifier) {
    if (notifier.setupIsFinished) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        concludeTheSetup(context);
      });
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Quiet, outlined: it is there for a setup that has stuck, not the
        // first thing to press.
        OutlinedButton(
          style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              side: BorderSide(color: Theme.of(context).dividerColor),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8))),
          child: Text(AppLocalizations.of(context)!.resetData),
          onPressed: () {
            doResetDialog(context);
          },
        ),
        const SizedBox(height: 20),
        Ink.image(
          height: 100,
          width: 100,
          image: const AssetImage('assets/icon/icon.png'),
          fit: BoxFit.scaleDown,
        ),
        const SizedBox(height: 20),
/*        const Text(
          "Set Language \nသင်၏ဘာသာစကားကိုရွေးပါ\nඔබේ භාෂාව තෝරන්න\n选择你的语言\nChọn ngôn ngữ\nभाषा चयन करें\n",
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        SelectLanguageWidget(),
        const SizedBox(height: 20),
        const SelectScriptLanguageWidget(),
        const SizedBox(height: 20),
        */
        const CircularProgressIndicator(),
        const SizedBox(height: 10),
        widget.isUpdateMode
            ? Text(
                AppLocalizations.of(context)!.updatingStatus,
                textAlign: TextAlign.center,
              )
            : Text(
                AppLocalizations.of(context)!.copyingStatus,
                textAlign: TextAlign.center,
              ),
        const SizedBox(height: 10),
        Consumer<InitialSetupNotifier>(
          builder: (context, notifier, child) {
            return _buildVerticalStepProgress(context, notifier);
          },
        ),
        const SizedBox(height: 20),
        Consumer<InitialSetupNotifier>(
          builder: (context, notifier, _) {
            if (notifier.setupIsFinished) {
              notifier.setupIsFinished = false;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                concludeTheSetup(context);
              });
            }
            return const SizedBox.shrink();
          },
        ),
      ],
    );
  }

  Widget _buildVerticalStepProgress(
      BuildContext context, InitialSetupNotifier notifier) {
    return StepProgress(
      titles: const [
        'Copying Core Database',
        'Building Word List Index',
        'Building Book Indexes',
      ],
      completed: notifier.stepsCompleted,
      finished: notifier.setupIsFinished,
      status: notifier.status,
    );
  }

  void concludeTheSetup(BuildContext context) async {
    // With the sentence data present, translations are installed as language
    // files rather than as prebuilt extensions, so offer that instead.
    // Asked whether languages are on the device or not: after a reset they
    // are, and the reader is still asked, and told which ones are there.
    //
    // Asked before the extensions below, not after. Choosing to restore
    // extensions used to skip this and leave the offer to the home screen,
    // and after a restore that offer did not appear.
    if (DatabaseHelper.sentenceDataAvailable &&
        !Prefs.languageChoiceMade &&
        context.mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LanguageChoiceScreen()),
      );
      if (!context.mounted) return;
    }

    List<File> extensions = getExtensionFiles();

    // --- THE GATEKEEPER ---
    // Check if the JSON mapping cache exists
    final cacheFile = File('${Prefs.databaseDirPath}/download_list_cache.json');
    final hasJsonCache = await cacheFile.exists();

    if (extensions.isNotEmpty && hasJsonCache) {
      String exlist = "";
      for (final file in extensions) {
        final fileName = path.basename(file.path);
        exlist += "$fileName\n";
      }

      final message =
          "${AppLocalizations.of(context)!.folloingExtensions}\n$exlist \n ${AppLocalizations.of(context)!.wouldYouLikeToInstall}";

      // Prompt the user to install extensions
      final shouldInstall = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) {
          return ExtensionPromptDialog(message: message);
        },
      );

      if (shouldInstall ?? false) {
        // User selected Yes
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const DownloadView(showLocalRestores: true),
          ),
        ).then((_) {
          _openHomePage(context);
        });
        return;
      }
    }

    // Prompt user for English Translation Extension if not installed
    final isInstalled = await _isEnglishExtensionInstalled();
    if (!isInstalled && context.mounted) {
      final shouldInstall = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title:
                Text(AppLocalizations.of(context)!.installEnglishTranslations),
            content: Text(
                AppLocalizations.of(context)!.installTranslationInstructions),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Later'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Install Now'),
              ),
            ],
          );
        },
      );

      if ((shouldInstall ?? false) && context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const DownloadView(autoInstallEnglish: true),
          ),
        ).then((_) {
          _openHomePage(context);
        });
        return;
      }
    }

    _openHomePage(context);
  }

  // With the sentence data, translations are language files chosen in
  // Settings › Translations; the old English extension is not offered.
  Future<bool> _isEnglishExtensionInstalled() async =>
      DatabaseHelper.sentenceDataAvailable ||
      await DatabaseHelper.hasTranslations();

  /// Home replaces everything under it. Pushed on top, it left the splash
  /// route below, and the splash, rebuilt by anything that rebuilds the app
  /// (a theme or size change, a rotation), now found the database there and
  /// built a second Home. The two then fought over the side pane's
  /// navigator keys, and Search, Settings and AI went blank until a restart
  /// (#259).
  void _openHomePage(context) {
    Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
  }

  List<File> getExtensionFiles() {
    final directory = Directory(Prefs.databaseDirPath);
    if (!directory.existsSync()) return [];
    final files = directory.listSync().whereType<File>().toList();
    List<File> extensions = [];

    for (final file in files) {
      final name = path.basename(file.path);
      if (name.toLowerCase().endsWith('.zip') &&
          !isRetiredExtensionZip(name) &&
          _isZip(file)) {
        extensions.add(file);
      }
    }
    return extensions;
  }

  /// Whether [file] really is a zip: a download cut off, or a web page saved
  /// under a .zip name, cannot be installed again, so it is not offered.
  static bool _isZip(File file) {
    try {
      final raf = file.openSync();
      try {
        final head = raf.readSync(2);
        return head.length == 2 && head[0] == 0x50 && head[1] == 0x4B; // PK
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return false;
    }
  }
}
