import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tipitaka_pali/services/tpr_research.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adds TPR Research (on the web) to Claude. Claude keeps its connectors in
/// the reader's Claude account, with no file TPR could write, so TPR copies
/// the address and opens Claude's connector page: the reader pastes it and
/// clicks Add. It then works in Claude Desktop, on claude.ai and in the
/// phone app alike.
class ClaudeExtensionDialog {
  /// Typed in the script converter: opens this.
  static const trigger = 'skill';

  /// Claude's connectors are in the account: on every platform.
  static bool get available => true;

  static Future<void> show(BuildContext context) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 480),
        title: const Text('TPR Research for Claude'),
        content: const SingleChildScrollView(
          child: Text(
            'Adds TPR Research to Claude. Claude can then research the '
            'Tipiṭaka, commentaries and dictionaries and make papers with '
            'Pāḷi quotes and TPR links, in Claude Desktop, on claude.ai and '
            'in the phone app.\n\n'
            'TPR Research runs on the web (tpr.americanmonk.org); nothing is '
            'installed. Papers are kept on the server and may be shared, '
            'without names, in the TPR Research library after review.\n\n'
            'TPR copies the address and opens Claude\'s Plugins page. If '
            'Claude shows TPR Research with a Connect button, press '
            'Connect. Otherwise: Add (top right) › Add custom connector, '
            'give it a name (TPR Research), paste the address, Add. No '
            'sign-in is needed; free accounts work too.\n\n'
            'If you installed the older TPR Research extension in Claude '
            'Desktop, remove it: Claude › Settings › Extensions.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Copy and open Claude'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(const ClipboardData(text: TprResearch.url));
    await TprResearch.markSetUp('claude');
    // The old setup's copy of the books in ~/TPR (Windows: 1.5 GB). The
    // Mac app cannot reach it without asking; there it is a clone taking no
    // space.
    if (Platform.isWindows || Platform.isLinux) {
      await TprResearch.removeOldLocal(TprResearch.realHome);
    }
    await launchUrl(Uri.parse(TprResearch.connectPage('claude')),
        mode: LaunchMode.externalApplication);
    messenger.showSnackBar(const SnackBar(
        duration: Duration(seconds: 8),
        content: Text('Address copied. In Claude: Connect, or Add › Add '
            'custom connector and paste it.')));
  }
}
