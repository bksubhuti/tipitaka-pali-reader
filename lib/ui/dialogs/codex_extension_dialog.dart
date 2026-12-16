import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tipitaka_pali/services/tpr_research.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adds TPR Research (on the web) to Codex, the part of the ChatGPT desktop
/// app (and the codex command) that can use tools. TPR cannot (Flatpak, Mac
/// sandbox) or should not write another app's settings, so it asks Codex to
/// add the server to its own settings (~/.codex/config.toml).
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
    final linux = Platform.isLinux;
    final go = await showDialog<bool>(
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
            'TPR Research runs on the web (tpr.americanmonk.org); nothing is '
            'installed. Papers are private: only people with their links can '
            'open them. A Publish button on a paper\'s page offers it to the '
            'TPR Research library, checked first and without your name.\n\n'
            '${linux ? 'TPR copies a request for the codex command (Codex '
                'CLI, chatgpt.com/codex) to add TPR Research to its own '
                'settings. Paste it into codex, allow the change, then start '
                'codex again.' : 'TPR opens Codex with a request to add TPR '
                'Research to its own settings. Send it and allow the change, '
                'then quit ChatGPT and open it again.'}\n\n'
            'Then ask, with "TPR" in the question, for example: Using TPR, '
            'where do the suttas compare the mind to a monkey? Make a paper.',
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
            child: Text(linux ? 'Copy the request' : 'Open Codex'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final request = TprResearch.setupPrompt(
        'run `codex mcp add tpr-research --url ${TprResearch.url}`, or add '
        'a [mcp_servers.tpr-research] table with url = \'${TprResearch.url}\' '
        'to ~/.codex/config.toml, keeping the other settings.');
    await Clipboard.setData(ClipboardData(text: request));
    await TprResearch.markSetUp('codex');
    if (Platform.isWindows || (linux && !TprResearch.inFlatpak)) {
      await TprResearch.removeOldLocal(TprResearch.realHome);
    }
    final opened = !linux &&
        await launchUrl(Uri.parse(
            'codex://threads/new?prompt=${Uri.encodeQueryComponent(request)}'));
    messenger.showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(opened
            ? 'Send the request in Codex and allow the change; then quit '
                'ChatGPT and open it again.'
            : 'Request copied. Paste it into codex, allow the change, then '
                'start codex again.')));
  }
}
