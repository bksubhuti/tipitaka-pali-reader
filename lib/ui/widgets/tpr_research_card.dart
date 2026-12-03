import 'package:flutter/material.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/ui/dialogs/antigravity_extension_dialog.dart';
import 'package:tipitaka_pali/ui/dialogs/chatgpt_web_dialog.dart';
import 'package:tipitaka_pali/ui/dialogs/claude_extension_dialog.dart';
import 'package:tipitaka_pali/ui/dialogs/codex_extension_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

/// On the home screen, above today's quote: TPR Research, the AI research
/// tools on the web, with its library and the setups. Shown until the
/// reader puts it in the bin.
class TprResearchCard extends StatefulWidget {
  const TprResearchCard({super.key});

  static const _dismissedPref = 'tprResearchCardDismissed';
  static const library = 'https://tpr.americanmonk.org/library';

  /// A short video about TPR Research, once there is one.
  static const String? video = null;

  @override
  State<TprResearchCard> createState() => _TprResearchCardState();
}

class _TprResearchCardState extends State<TprResearchCard> {
  bool get _dismissed =>
      Prefs.instance.getBool(TprResearchCard._dismissedPref) ?? false;

  Future<void> _dismiss() async {
    await Prefs.instance.setBool(TprResearchCard._dismissedPref, true);
    if (mounted) setState(() {});
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  /// Which AI app to set it up in; on a phone only Claude has it.
  Future<void> _setUp() async {
    final apps = <(String, Future<void> Function(BuildContext))>[
      ('Claude', ClaudeExtensionDialog.show),
      if (CodexExtensionDialog.available)
        ('ChatGPT (Codex)', CodexExtensionDialog.show)
      else
        ('ChatGPT', ChatGptWebDialog.show),
      if (AntigravityExtensionDialog.available)
        ('Gemini (Antigravity)', AntigravityExtensionDialog.show),
    ];
    if (apps.length == 1) return apps.first.$2(context);
    final chosen = await showDialog<Future<void> Function(BuildContext)>(
      context: context,
      builder: (context) => SimpleDialog(
        constraints: const BoxConstraints(maxWidth: 420),
        title: const Text('Set up TPR Research in'),
        children: [
          for (final (name, show) in apps)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, show),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(name, style: const TextStyle(fontSize: 16)),
              ),
            ),
        ],
      ),
    );
    if (chosen != null && mounted) await chosen(context);
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 16, right: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_stories_outlined,
                        color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('New: TPR Research',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20),
                      tooltip: 'Remove',
                      visualDensity: VisualDensity.compact,
                      onPressed: _dismiss,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    'Ask Claude or ChatGPT about the Tipiṭaka and get a paper '
                    'with Pāḷi quotes and TPR links. Free, nothing to install.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => _open(TprResearchCard.library),
                      child: const Text('See the library'),
                    ),
                    FilledButton(
                      onPressed: _setUp,
                      child: const Text('Set up'),
                    ),
                    if (TprResearchCard.video != null)
                      TextButton.icon(
                        icon: const Icon(Icons.play_circle_outline, size: 18),
                        label: const Text('Video'),
                        onPressed: () => _open(TprResearchCard.video!),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
