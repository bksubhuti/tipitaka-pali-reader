import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:tipitaka_pali/services/tpr_research.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adds TPR Research (on the web) to Codex, the part of the ChatGPT desktop
/// app (and the codex command) that can use tools. TPR writes the server's
/// address in ~/.codex/config.toml, which the app and the command both read.
class CodexExtensionDialog {
  /// Typed in the script converter: either name opens this.
  static const triggers = ['codex', 'chatgpt'];

  /// The Codex app runs on macOS and Windows; on Linux there is the codex
  /// command (Codex CLI).
  static bool get available =>
      Platform.isMacOS || Platform.isWindows || Platform.isLinux;

  /// Opens a new Codex chat with the question typed in (Codex reads
  /// `prompt` from this link). On Linux (the codex command, no app) the
  /// question is only copied, and this returns false.
  static Future<bool> ask(String question) async {
    final prompt = TprResearch.prompt(question);
    if (Platform.isLinux) {
      await Clipboard.setData(ClipboardData(text: prompt));
      return false;
    }
    return launchUrl(Uri.parse(
        'codex://threads/new?prompt=${Uri.encodeQueryComponent(prompt)}'));
  }

  static Future<void> show(BuildContext context) async {
    final install = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 480),
        title: const Text('TPR Research for ChatGPT'),
        content: SingleChildScrollView(
          child: Text(
            'Adds TPR Research to Codex, the part of the ChatGPT desktop app '
            'that can use tools. It can then research the Tipiṭaka, '
            'commentaries and dictionaries and make papers with Pāḷi quotes '
            'and TPR links.\n\n'
            'TPR Research runs on the web (tpr.americanmonk.org): TPR only '
            'adds its address to Codex\'s settings; nothing is installed. '
            'Papers are kept on the server and may be shared, without '
            'names, in the TPR Research library after review.\n\n'
            '${Platform.isLinux ? 'It needs the codex command (Codex CLI, '
                'chatgpt.com/codex).' : 'It needs the ChatGPT desktop app '
                '(Mac or Windows): open Codex in it.'}'
            '${Platform.isMacOS ? ' macOS opens your home folder next: click '
                'Allow.' : ''}\n\n'
            '${Platform.isLinux ? 'Afterwards start codex again.' : 'Afterwards '
                'quit ChatGPT and open it again.'}',
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.download, size: 18),
            label: const Text('Get ChatGPT'),
            onPressed: () => launchUrl(Uri.parse('https://chatgpt.com/codex'),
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
      final home = await TprResearch.writableHome(say, app: 'ChatGPT');
      if (home == null) return;
      await _register(home);
      // The old local setup's skill told Codex to save papers in ~/TPR.
      final skill = Directory(p.join(home, '.codex', 'skills', 'tpr-research'));
      if (skill.existsSync()) await skill.delete(recursive: true);
      await TprResearch.removeOldLocal(home);
      await TprResearch.markSetUp('codex');
      if (Platform.isLinux) {
        say('TPR Research is added to Codex. Start codex again and ask, '
            'with "TPR" in the question.');
        return;
      }
      say('TPR Research is added to ChatGPT (Codex). Quit ChatGPT and open '
          'it again.');
      if (context.mounted) await _howToUse(context);
    } catch (e) {
      say('Could not set up TPR Research for ChatGPT: $e');
    }
  }

  /// Adds (or replaces) the tpr-research server in ~/.codex/config.toml.
  /// Other settings are kept; the first change keeps a backup copy.
  static Future<void> _register(String home) async {
    final file = File(p.join(home, '.codex', 'config.toml'));
    await file.parent.create(recursive: true);
    var text = file.existsSync() ? await file.readAsString() : '';
    final backup = File('${file.path}.before-tpr');
    if (text.isNotEmpty && !backup.existsSync()) {
      await backup.writeAsString(text);
    }
    text = withoutOurServer(text).trimRight();
    const block = '''
# TPR Research, added by Tipitaka Pali Reader (Settings › AI › ChatGPT (Codex) setup).
[mcp_servers.tpr-research]
url = '${TprResearch.url}'
''';
    await file.writeAsString(text.isEmpty ? block : '$text\n\n$block',
        flush: true);
  }

  /// [text] without the tpr-research tables (and our comment above them),
  /// so setting up again replaces them, the old local setup's included.
  @visibleForTesting
  static String withoutOurServer(String text) {
    final out = <String>[];
    var skipping = false;
    for (final line in text.split('\n')) {
      final t = line.trim();
      if (t.startsWith('[')) {
        skipping = RegExp(r'^\[\s*mcp_servers\.("?)tpr-research\1\s*(\]|\.)')
            .hasMatch(t);
      }
      if (t.startsWith('# TPR Research, added by Tipitaka Pali Reader')) {
        continue;
      }
      if (!skipping) out.add(line);
    }
    return out.join('\n');
  }

  static Future<void> _howToUse(BuildContext context) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          constraints: const BoxConstraints(maxWidth: 480),
          title: const Text('How to use it'),
          content: const SingleChildScrollView(
            child: Text(
              'TPR Research is added to Codex in the ChatGPT app. If ChatGPT '
              'is open, quit it completely first; then press Open ChatGPT for '
              'a first test.\n\n'
              'Then start a new chat and just ask, with "TPR" in the '
              'question, for example:\n'
              '• Using TPR, where do the suttas compare the mind to a '
              'monkey? Make a paper with quotes.\n\n'
              'Or type your question in TPR\'s AI search and press ChatGPT.\n\n'
              'Codex may ask before it runs a TPR tool; you can allow them '
              'all. Each paper comes back as three links: PDF, web page and '
              'Markdown.',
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
                launchUrl(Uri.parse('codex://threads/new?prompt='
                    '${Uri.encodeQueryComponent('Using TPR Research, find where the suttas compare the mind to a monkey and quote one passage.')}'));
              },
              child: const Text('Open ChatGPT'),
            ),
          ],
        ),
      );
}
