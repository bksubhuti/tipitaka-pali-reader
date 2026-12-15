import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:tipitaka_pali/services/language_installer.dart';
import 'package:tipitaka_pali/data/flex_theme_data.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/services/provider/shown_languages_provider.dart';
import 'package:tipitaka_pali/services/tts/tts_plan.dart';
import 'package:tipitaka_pali/services/tts/tts_service.dart';
import 'package:tipitaka_pali/ui/screens/reader/controller/reader_view_controller.dart';

/// Read aloud: play and stop, and which languages to hear.
///
/// The choices are the Pali and each translation shown on the page. Pali is
/// always offered, even when it is hidden on screen. At least one stays
/// chosen.
class TtsControls extends StatelessWidget {
  /// Plain buttons for the desktop control bar, rather than the floating
  /// pill shown over the text on phones and tablets.
  final bool inBar;

  const TtsControls({super.key, this.inBar = false});

  /// What can be read: the Pali, then the translations in the order shown.
  static List<String> options(ShownLanguagesProvider shown) =>
      [TtsPlan.pali, ...shown.shownLanguages];

  /// What the reader chose, narrowed to what can be read now. Everything,
  /// until they first choose.
  static Set<String> chosen(List<String> options) {
    final saved = Prefs.ttsLanguages;
    if (saved.isEmpty) return options.toSet();
    final kept = options.where(saved.contains).toSet();
    return kept.isEmpty ? {TtsPlan.pali} : kept;
  }

  static String _voiceName(String language) => language == TtsPlan.pali
      ? 'Pāḷi (it needs a ${TtsPlan.paliVoice.name} voice)'
      : nameOf(language);

  /// What reads the Pali unless Sinhala is chosen: Hindi on Windows, which
  /// has no Kannada voice, and Kannada everywhere else.
  static String get _defaultPaliVoice =>
      !kIsWeb && Platform.isWindows ? 'hi' : 'kn';

  /// Puts the reader's choice of Pali voice into effect, falling back to
  /// the default if the voice chosen is not on this device, say after a
  /// Sinhala voice was removed. Returns whether Sinhala can be offered.
  static Future<bool> _settlePaliVoice(TtsService tts) async {
    final sinhala =
        await tts.hasVoice(TtsPlan.paliVoices['si']!.engineLanguage);
    TtsPlan.paliVoiceKey =
        Prefs.ttsPaliVoice == 'si' && sinhala ? 'si' : _defaultPaliVoice;
    return sinhala;
  }

  static String nameOf(String language) =>
      language == TtsPlan.pali ? 'Pāḷi' : LanguageInstaller.nameOf(language);

  @override
  Widget build(BuildContext context) {
    if (!TtsService.isSupported) return const SizedBox.shrink();
    final reader = context.read<ReaderViewController>();
    // A book that only exists in the old page table has no sentences.
    if (reader.pages.isEmpty || reader.pages.first.sentences == null) {
      return const SizedBox.shrink();
    }
    final tts = context.watch<TtsService>();
    final playingHere = tts.isPlaying && tts.bookUuid == reader.bookUuid;
    final theme = Theme.of(context);

    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(playingHere ? Icons.stop : Icons.play_arrow),
          tooltip: playingHere ? 'Stop reading' : 'Read aloud',
          onPressed: playingHere ? tts.stop : () => _play(context),
        ),
        IconButton(
          icon: const Icon(Icons.record_voice_over_outlined),
          tooltip: 'Read aloud: languages and speed',
          onPressed: () => _showOptions(context),
        ),
      ],
    );
    if (inBar) return buttons;

    // A dark pill in the band's colour, with gold tools, as the
    // redesign's floating player.
    return Material(
      elevation: 4,
      shape: const StadiumBorder(),
      color: Look.bar(dark: Prefs.darkThemeOn),
      child: IconButtonTheme(
          data: IconButtonThemeData(
              style: IconButton.styleFrom(
                  foregroundColor: Look.barAccent(),
                  hoverColor: Colors.white.withValues(alpha: 0.10))),
          child: IconTheme.merge(
              data: IconThemeData(color: Look.barAccent()), child: buttons)),
    );
  }

  static Future<void> _play(BuildContext context,
      {int? page, String? sentence}) async {
    final reader = context.read<ReaderViewController>();
    final tts = context.read<TtsService>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    await _settlePaliVoice(tts);
    if (!context.mounted) return;
    final offered = options(context.read<ShownLanguagesProvider>());
    final voiced = await tts.speakable(offered);
    if (voiced.isEmpty) {
      _tell(
          messenger,
          'There is no voice on this device for these languages. '
          '${TtsService.addVoicesHint}');
      return;
    }
    // A language the reader wants but has no voice for is named, once a
    // run, rather than silently left out: on Windows the Pali needs a Hindi
    // voice that is often not installed.
    final missing = chosen(offered)
        .where((l) => !voiced.contains(l) && _toldMissing.add(l))
        .toList();
    final note = await reader.readAloud(tts,
        languages: chosen(voiced.toList()),
        speed: Prefs.ttsSpeed,
        paliSpeed: Prefs.ttsPaliSpeed,
        page: page,
        sentence: sentence);
    if (note != null) {
      _tell(messenger, note);
    } else if (missing.isNotEmpty) {
      _tell(
          messenger,
          'No voice on this device for ${missing.map(_voiceName).join(', ')}, '
          'so it is skipped. ${TtsService.addVoicesHint}');
    }
  }

  /// Languages already named as having no voice, so it is said once a run
  /// and not at every play.
  static final Set<String> _toldMissing = {};

  /// Opens the system's speech settings, where the app can.
  static void _openSpeechSettings() {
    final settings = TtsService.speechSettings;
    if (settings != null) launchUrl(settings);
  }

  static void _tell(ScaffoldMessengerState? messenger, String message) {
    messenger?.showSnackBar(SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 10),
        action: TtsService.speechSettings == null
            ? null
            : SnackBarAction(
                label: 'Open settings', onPressed: _openSpeechSettings)));
  }

  Future<void> _showOptions(BuildContext context) async {
    final shown = context.read<ShownLanguagesProvider>();
    final offered = options(shown);
    final sinhalaVoice = await _settlePaliVoice(context.read<TtsService>());
    if (!context.mounted) return;
    // Only languages this device can speak are offered; the rest are named
    // underneath, so a missing one is explained rather than silently absent.
    final voiced = await context.read<TtsService>().speakable(offered);
    if (!context.mounted) return;
    final all = offered.where(voiced.contains).toList();
    final unvoiced = offered.where((l) => !voiced.contains(l)).toList();
    final before = chosen(all);
    final speedBefore = Prefs.ttsSpeed;
    var selection = {...before};
    var speed = speedBefore;
    // The speed the reading is actually going at, which moves when a live
    // change is applied, so closing the panel does not restart it again.
    var speedApplied = speedBefore;
    var paliSpeed = Prefs.ttsPaliSpeed;
    var paliSpeedApplied = paliSpeed;
    var selectionApplied = {...before};
    var paliVoice = TtsPlan.paliVoiceKey;
    var paliVoiceApplied = paliVoice;
    Timer? settle;

    /// Restarts the reading from the sentence being read, so a change is
    /// heard at once rather than when the panel closes.
    Future<void> restartHere() async {
      if (!context.mounted) return;
      final tts = context.read<TtsService>();
      final reader = context.read<ReaderViewController>();
      final position = tts.position.value;
      if (!tts.isPlaying ||
          tts.bookUuid != reader.bookUuid ||
          position == null) {
        return;
      }
      await _play(context, page: position.page, sentence: position.sentence);
    }

    /// Heard straight away, once the controls have been left alone for a
    /// moment: not at every step of a drag, each of which would restart the
    /// sentence.
    void applyLive() {
      settle?.cancel();
      settle = Timer(const Duration(milliseconds: 500), () {
        selectionApplied = {...selection};
        speedApplied = speed;
        paliSpeedApplied = paliSpeed;
        paliVoiceApplied = paliVoice;
        restartHere();
      });
    }

    /// A speed slider: 0.5 to 2 times the voice's normal pace.
    Widget speedSlider(
            String label, double value, ValueChanged<double> onChanged) =>
        Row(
          children: [
            Text(label),
            Expanded(
              child: Slider(
                value: value,
                min: 0.5,
                max: 2.0,
                divisions: 6,
                label: '${value.toStringAsFixed(2)}×',
                onChanged: onChanged,
              ),
            ),
          ],
        );

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      // As tall as its contents, past the usual nine-sixteenths of the
      // screen: with two languages the speed sliders were cut off.
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Read aloud',
                    style: Theme.of(sheetContext).textTheme.titleMedium),
                const SizedBox(height: 4),
                // The Pali voice is named only where there is one; on
                // Windows there is no Kannada voice, and the Pali is
                // explained below with the other missing voices.
                Text('Each sentence is read in every language chosen, '
                    'in this order, before the next.'
                    '${all.contains(TtsPlan.pali) ? ' Pāḷi is read by a '
                        '${TtsPlan.paliVoice.name} voice.' : ''}'),
                const SizedBox(height: 12),
                for (final language in all)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(nameOf(language)),
                    value: selection.contains(language),
                    // At least one stays on.
                    onChanged:
                        selection.contains(language) && selection.length == 1
                            ? null
                            : (on) => setState(() {
                                  on
                                      ? selection.add(language)
                                      : selection.remove(language);
                                  Prefs.ttsLanguages =
                                      all.where(selection.contains).toList();
                                  applyLive();
                                }),
                  ),
                // Only where the device has a Sinhala voice: then the Pali
                // can be read the way Sri Lankan listeners hear it.
                if (sinhalaVoice)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Read Pāḷi in Sinhala'),
                    subtitle:
                        Text('Sinhala script and a Sinhala voice, instead of '
                            '${TtsPlan.paliVoices[_defaultPaliVoice]!.name}'),
                    value: paliVoice == 'si',
                    onChanged: (on) => setState(() {
                      paliVoice = on ? 'si' : _defaultPaliVoice;
                      Prefs.ttsPaliVoice = paliVoice;
                      TtsPlan.paliVoiceKey = paliVoice;
                      applyLive();
                    }),
                  ),
                if (all.isEmpty)
                  const Text('No voice on this device can read these '
                      'languages.'),
                if (unvoiced.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'No voice on this device for '
                      '${unvoiced.map(_voiceName).join(', ')}. '
                      '${TtsService.addVoicesHint}',
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                    ),
                  ),
                if ((all.isEmpty || unvoiced.isNotEmpty) &&
                    TtsService.speechSettings != null)
                  const TextButton(
                    onPressed: _openSpeechSettings,
                    child: Text('Open speech settings'),
                  ),
                const SizedBox(height: 12),
                // The Pali has a voice of its own, so a speed of its own:
                // on Windows the Hindi voice runs well ahead of the English.
                if (all.contains(TtsPlan.pali))
                  speedSlider(
                      all.length > 1 ? 'Pāḷi speed' : 'Speed',
                      paliSpeed,
                      (value) => setState(() {
                            paliSpeed = value;
                            Prefs.ttsPaliSpeed = value;
                            applyLive();
                          })),
                if (all.any((l) => l != TtsPlan.pali))
                  speedSlider(
                      all.contains(TtsPlan.pali)
                          ? 'Translation speed'
                          : 'Speed',
                      speed,
                      (value) => setState(() {
                            speed = value;
                            Prefs.ttsSpeed = value;
                            applyLive();
                          })),
              ],
            ),
          ),
        ),
      ),
    );

    // A change made while reading takes effect from the sentence being read,
    // rather than waiting for the next start. A change already applied live
    // is not applied a second time.
    settle?.cancel();
    if (!context.mounted) return;
    final changed = speed != speedApplied ||
        paliSpeed != paliSpeedApplied ||
        paliVoice != paliVoiceApplied ||
        selection.length != selectionApplied.length ||
        !selection.containsAll(selectionApplied);
    if (changed) await restartHere();
  }
}
