import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tipitaka_pali/services/tpr_research.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adds TPR Research (on the web) to ChatGPT where there is no Codex app to
/// write settings into: phones. ChatGPT keeps connectors in the account, so,
/// as for Claude, TPR copies the address and opens ChatGPT's settings; the
/// reader adds it there. It then works in the ChatGPT app and on the web.
class ChatGptWebDialog {
  /// Opens ChatGPT with the question typed in (chatgpt.com/?q=…); the ChatGPT
  /// app takes the link where it is installed.
  static Future<bool> ask(String question) => launchUrl(
      Uri.parse(
          'https://chatgpt.com/?q=${Uri.encodeQueryComponent(TprResearch.prompt(question))}'),
      mode: LaunchMode.externalApplication);

  static Future<void> show(BuildContext context) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 480),
        title: const Text('TPR Research for ChatGPT'),
        content: const SingleChildScrollView(
          child: Text(
            'Adds TPR Research to ChatGPT. ChatGPT can then research the '
            'Tipiṭaka, commentaries and dictionaries and make papers with '
            'Pāḷi quotes and TPR links, in the ChatGPT app and on the web.\n\n'
            'TPR Research runs on the web (tpr.americanmonk.org); nothing is '
            'installed. Papers are private: only people with their links can '
            'open them. A Publish button on a paper\'s page offers it to the '
            'TPR Research library, checked first and without your name.\n\n'
            'TPR copies the address and opens ChatGPT. If ChatGPT shows '
            'the TPR Research app with a Connect button, press Connect. '
            'Otherwise, in Settings: Apps & Connectors › Advanced settings › '
            'turn on Developer mode, then Create: name TPR Research, paste '
            'the address, authentication None, Create. Developer mode may '
            'need a paid ChatGPT plan.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Copy and open ChatGPT'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(const ClipboardData(text: TprResearch.url));
    await TprResearch.markSetUp('chatgpt');
    await launchUrl(Uri.parse(TprResearch.connectPage('chatgpt')),
        mode: LaunchMode.externalApplication);
    messenger.showSnackBar(const SnackBar(
        duration: Duration(seconds: 8),
        content: Text('Address copied. In ChatGPT: Connect, or Apps & '
            'Connectors › Developer mode › Create, and paste it.')));
  }
}
