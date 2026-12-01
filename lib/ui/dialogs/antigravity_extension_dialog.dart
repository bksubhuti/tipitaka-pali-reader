import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:tipitaka_pali/services/tpr_research.dart';
import 'package:tipitaka_pali/ui/dialogs/codex_extension_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adds TPR Research (on the web) to Google Antigravity, as
/// [CodexExtensionDialog] does for Codex: TPR writes the server's address in
/// ~/.gemini/config/mcp_config.json, which the Antigravity app and its agy
/// command both read.
class AntigravityExtensionDialog {
  /// Typed in the script converter: any of these opens this. Readers know
  /// Gemini, so TPR calls it "Gemini (Antigravity)".
  static const triggers = ['gemini', 'antigravity', 'agy'];

  static bool get available =>
      Platform.isMacOS || Platform.isWindows || Platform.isLinux;

  /// Opens a new Antigravity chat with the question typed in
  /// (antigravity://open?prompt=…, Antigravity 2.29+). The question is also
  /// copied, for an older Antigravity that only opens. False if it did not
  /// open.
  static Future<bool> ask(String question) async {
    final prompt = TprResearch.prompt(question);
    await Clipboard.setData(ClipboardData(text: prompt));
    return _open('open?prompt=${Uri.encodeQueryComponent(prompt)}');
  }

  /// Opens antigravity://[link]. On Windows a link that starts Antigravity
  /// (even a bare antigravity://) opens two windows, the empty one in front;
  /// so when it is not running its program is started as from the Start
  /// menu, and the link follows once its window is up (an open Antigravity
  /// takes the link in its own window).
  static Future<bool> _open(String link) async {
    if (Platform.isWindows && !await _running()) {
      final exe = _windowsApps().firstWhereOrNull((e) => File(e).existsSync());
      try {
        if (exe != null) {
          await Process.start(exe, [], mode: ProcessStartMode.detached);
        } else {
          // Installed elsewhere: by name, as Windows finds it from Run or
          // PowerShell.
          await Process.run('powershell.exe', [
            '-NoProfile',
            '-Command',
            'Start-Process antigravity',
          ]);
        }
        for (var i = 0; i < 40 && !await _running(); i++) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
        // Running is not yet ready for links: give its window time to load.
        if (await _running()) {
          await Future.delayed(const Duration(seconds: 6));
        }
      } catch (_) {
        // could not start it: the link alone starts it
      }
    }
    return launchUrl(Uri.parse('antigravity://$link'));
  }

  /// Where Antigravity's program is on Windows.
  static List<String> _windowsApps() => [
        p.join(Platform.environment['LOCALAPPDATA'] ?? '', 'Programs',
            'Antigravity', 'Antigravity.exe'),
        p.join(Platform.environment['ProgramFiles'] ?? r'C:\Program Files',
            'Antigravity', 'Antigravity.exe'),
      ];

  static Future<bool> _running() async {
    try {
      final r = await Process.run(
          'tasklist', ['/FI', 'IMAGENAME eq Antigravity.exe', '/NH']);
      return '${r.stdout}'.toLowerCase().contains('antigravity.exe');
    } catch (_) {
      return true; // cannot tell: just send the link
    }
  }

  static Future<void> show(BuildContext context) async {
    final install = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 480),
        title: const Text('TPR Research for Gemini'),
        content: SingleChildScrollView(
          child: Text(
            'Adds TPR Research to Gemini in Google Antigravity, Google\'s '
            'desktop app where Gemini can use tools. It can then research '
            'the Tipiṭaka, commentaries and dictionaries and make papers '
            'with Pāḷi quotes and TPR links.\n\n'
            'TPR Research runs on the web (tpr.americanmonk.org): TPR only '
            'adds its address to Antigravity\'s settings; nothing is '
            'installed. Papers are kept on the server and may be shared, '
            'without names, in the TPR Research library after review.\n\n'
            'It needs the Antigravity app. Ordinary Gemini chats, on the web '
            'or a phone, cannot use TPR Research.'
            '${Platform.isMacOS ? ' macOS opens your home folder next: click '
                'Allow.' : ''}\n\n'
            'Afterwards quit Antigravity and open it again.',
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.download, size: 18),
            label: const Text('Get Antigravity'),
            onPressed: () => launchUrl(Uri.parse('https://antigravity.google'),
                mode: LaunchMode.externalApplication),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Set up'),
          ),
        ],
      ),
    );
    if (install != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 6)));
    try {
      final home = await TprResearch.writableHome(say, app: 'Antigravity');
      if (home == null) return;
      final config = p.join(home, '.gemini', 'config');
      await _register(p.join(config, 'mcp_config.json'));
      // The old local setup's skill told Gemini to save papers in ~/TPR.
      final skill = Directory(p.join(config, 'skills', 'tpr-research'));
      if (skill.existsSync()) await skill.delete(recursive: true);
      await TprResearch.removeOldLocal(home);
      await TprResearch.markSetUp('antigravity');
      say('TPR Research is added to Gemini (Antigravity). Quit Antigravity '
          'and open it again.');
      if (context.mounted) await _howToUse(context);
    } catch (e) {
      say('Could not set up TPR Research for Gemini: $e');
    }
  }

  /// Adds (or replaces) tpr-research in mcp_config.json as a web server,
  /// keeping the other servers; the first change keeps a backup copy.
  static Future<void> _register(String path) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final text = file.existsSync() ? await file.readAsString() : '';
    final backup = File('$path.before-tpr');
    if (text.trim().isNotEmpty && !backup.existsSync()) {
      await backup.writeAsString(text);
    }
    final config = text.trim().isEmpty
        ? <String, dynamic>{}
        : jsonDecode(text) as Map<String, dynamic>;
    final servers =
        (config['mcpServers'] as Map?)?.cast<String, dynamic>() ?? {};
    servers['tpr-research'] = {'serverUrl': TprResearch.url};
    config['mcpServers'] = servers;
    await file.writeAsString(
        const JsonEncoder.withIndent('    ').convert(config),
        flush: true);
  }

  static Future<void> _howToUse(BuildContext context) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          constraints: const BoxConstraints(maxWidth: 480),
          title: const Text('How to use it'),
          content: const SingleChildScrollView(
            child: Text(
              'TPR Research is added to Gemini in Antigravity. If Antigravity '
              'is open, '
              'quit it completely first, then open it again.\n\n'
              'Start a new chat and ask, with "TPR" in the question, for '
              'example:\n'
              '• Using TPR, where do the suttas compare the mind to a '
              'monkey? Make a paper with quotes.\n'
              '\n'
              'Or type your question in TPR\'s AI search and press '
              'Gemini.\n\n'
              'Antigravity may ask before it runs a TPR tool; you can allow '
              'them all. Each paper comes back as three links: PDF, web page '
              'and Markdown.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                _open('open?prompt='
                    '${Uri.encodeQueryComponent('Using TPR Research, find where the suttas compare the mind to a monkey and quote one passage.')}');
              },
              child: const Text('Open Antigravity'),
            ),
          ],
        ),
      );
}
