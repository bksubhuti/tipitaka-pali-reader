import 'dart:io';

import 'package:flutter/services.dart';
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

  static const _channel = MethodChannel('tpr/folder_access');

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

  /// The home folder, writable: the Mac app is sandboxed and may write there
  /// only after the reader picks it once (until TPR quits). Null if they did
  /// not pick it.
  static Future<String?> writableHome(void Function(String) say,
      {required String app}) async {
    final home = realHome;
    if (!Platform.isMacOS) return home;
    final picked = await _channel.invokeMethod<String>('pick', {
      'directory': home,
      'button': 'Allow',
      'message': 'TPR will add TPR Research to $app\'s settings, '
          'which are in your home folder.',
    });
    if (picked == null) return null;
    if (p.normalize(picked) != p.normalize(home)) {
      say('Please choose your home folder, ${p.basename(home)}, which holds '
          'Documents and Downloads.');
      return null;
    }
    return home;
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
