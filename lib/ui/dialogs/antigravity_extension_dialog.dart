import 'dart:io';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:tipitaka_pali/services/tpr_research.dart';
import 'package:tipitaka_pali/ui/dialogs/codex_extension_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adds TPR Research (on the web) to Google Antigravity, as
/// [CodexExtensionDialog] does for Codex: TPR asks Antigravity to add the
/// server to its own settings (~/.gemini/config/mcp_config.json).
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
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 480),
        title: const Text('TPR Research for Gemini'),
        content: const SingleChildScrollView(
          child: Text(
            'Adds TPR Research to Gemini in Google Antigravity, Google\'s '
            'desktop app where Gemini can use tools. It can then research '
            'the Tipiṭaka, commentaries and dictionaries and make papers '
            'with Pāḷi quotes and TPR links.\n\n'
            'TPR Research runs on the web (tpr.americanmonk.org); nothing is '
            'installed. Papers are private: only people with their links can '
            'open them. A Publish button on a paper\'s page offers it to the '
            'TPR Research library, checked first and without your name.\n\n'
            'It needs the Antigravity app. Ordinary Gemini chats, on the web '
            'or a phone, cannot use TPR Research.\n\n'
            'TPR opens Antigravity with a request to add TPR Research to its '
            'own settings (it is also copied). Send it and allow the change, '
            'then quit Antigravity and open it again.\n\n'
            'Then ask, with "TPR" in the question, for example: Using TPR, '
            'where do the suttas compare the mind to a monkey? Make a paper.',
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
            child: const Text('Open Antigravity'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final request = TprResearch.setupPrompt(
        'in ~/.gemini/config/mcp_config.json, under "mcpServers", add '
        '"tpr-research": {"serverUrl": "${TprResearch.url}"}, keeping the '
        'other servers.');
    await Clipboard.setData(ClipboardData(text: request));
    await TprResearch.markSetUp('antigravity');
    if (Platform.isWindows || (Platform.isLinux && !TprResearch.inFlatpak)) {
      await TprResearch.removeOldLocal(TprResearch.realHome);
    }
    final opened =
        await _open('open?prompt=${Uri.encodeQueryComponent(request)}');
    messenger.showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(opened
            ? 'Send the request in Antigravity and allow the change; then '
                'quit Antigravity and open it again.'
            : 'Request copied. Open Antigravity, paste it, allow the change, '
                'then open Antigravity again.')));
  }
}
