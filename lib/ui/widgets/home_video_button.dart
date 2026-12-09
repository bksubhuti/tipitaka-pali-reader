import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/update_check.dart';

/// On the home screen, a button to the video that messages.json names
/// (`general.video`: url and title), opened on YouTube; nothing when there
/// is none. The bin puts it away until another video is named.
class HomeVideoButton extends StatefulWidget {
  const HomeVideoButton({super.key});

  @override
  State<HomeVideoButton> createState() => _HomeVideoButtonState();
}

class _HomeVideoButtonState extends State<HomeVideoButton> {
  @override
  void initState() {
    super.initState();
    UpdateCheck.start();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<(String, String)?>(
      valueListenable: UpdateCheck.video,
      builder: (context, video, _) {
        if (video == null) return const SizedBox.shrink();
        final (url, title) = video;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 16, right: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.play_circle_outline),
                  label: Text(title.isEmpty ? 'Watch the video' : title,
                      textAlign: TextAlign.center),
                  onPressed: () => launchUrl(Uri.parse(url),
                      mode: LaunchMode.externalApplication),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                tooltip: 'Remove',
                visualDensity: VisualDensity.compact,
                onPressed: UpdateCheck.dismissVideo,
              ),
            ],
          ),
        );
      },
    );
  }
}
