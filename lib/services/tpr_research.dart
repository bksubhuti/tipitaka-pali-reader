import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:tipitaka_pali/app.dart';
import 'package:tipitaka_pali/services/prefs.dart';

/// TPR Research, the Pāḷi research tools for AI apps, runs on a web server
/// (tpr.americanmonk.org). Setting it up in an app only gives that app the
/// server's address: nothing is installed or copied on the computer.
class TprResearch {
  static const url = 'https://tpr.americanmonk.org/mcp';
  static const privacy =
      'https://americanmonk.org/privacy-policy-for-tpr-research/';

  /// The Flathub build: sandboxed, with no way into other apps' settings in
  /// the home folder, so the Codex and Gemini setups ask the AI app to add
  /// TPR Research itself.
  static bool get inFlatpak => Platform.environment.containsKey('FLATPAK_ID');

  /// Where a setup sends the reader for [app] ('claude', 'chatgpt'): a page
  /// on the server that goes on to TPR Research's listing in the app's
  /// directory once it is listed, and to the custom-connector settings until
  /// then.
  static String connectPage(String app) =>
      'https://tpr.americanmonk.org/connect/$app';

  /// Asks an AI app that can change its own settings (Codex, Antigravity)
  /// to add TPR Research; [how] says where its settings are.
  static String setupPrompt(String how) =>
      'Please add the MCP server "tpr-research" at $url to your own '
      'settings, so you can use it in later chats: $how It needs no sign-in. '
      'Then tell me to restart you.';

  /// Whether the reader set TPR Research up in [app] ('claude', 'codex',
  /// 'antigravity') from TPR, so its button shows in the AI search.
  static bool isSetUp(String app) =>
      Prefs.instance.getBool('tprResearchSetUp_$app') ?? false;

  static Future<void> markSetUp(String app) =>
      Prefs.instance.setBool('tprResearchSetUp_$app', true);

  /// What the AI is asked when a question is sent to it from TPR.
  static String prompt(String question) =>
      'Using TPR Research (the tpr-research tools), answer: $question\n\n'
      'Make a paper with Pāḷi quotes, their translation and TPR links.';

  /// The reader's real home folder; in the Mac sandbox HOME is the container.
  static String get realHome {
    if (Platform.isWindows) return Platform.environment['USERPROFILE'] ?? '';
    final home = Platform.environment['HOME'] ?? '';
    final i = home.indexOf('/Library/Containers/');
    return i > 0 ? home.substring(0, i) : home;
  }

  /// Removes what the old setups (before TPR Research moved to the web)
  /// left in ~/TPR: the copy of the books (1.5 GB on Windows), the server
  /// folders and their notes. Saved papers are kept.
  static Future<void> removeOldLocal(String home) async {
    final tpr = p.join(home, 'TPR');
    for (final name in ['db', 'codex', 'antigravity']) {
      final dir = Directory(p.join(tpr, name));
      try {
        if (dir.existsSync()) await dir.delete(recursive: true);
      } catch (e) {
        myLogger.e('TPR Research: could not remove $dir: $e');
      }
    }
    for (final name in [
      'tpr-research.mcpb',
      '.tpr-research',
      '.tpr-research-codex',
      '.tpr-research-antigravity',
    ]) {
      final f = File(p.join(tpr, name));
      try {
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
  }
}
