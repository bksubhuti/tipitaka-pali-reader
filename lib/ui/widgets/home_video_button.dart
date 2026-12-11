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
        final theme = Theme.of(context);
        void open() =>
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        // A card like the TPR Research one below it.
        return Padding(
          padding: const EdgeInsets.only(bottom: 16, left: 16, right: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: open,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // YouTube's red play button.
                          const Icon(Icons.smart_display,
                              color: Color(0xFFFF0000), size: 28),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(title.isEmpty ? 'New video' : title,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20),
                            tooltip: 'Remove',
                            visualDensity: VisualDensity.compact,
                            onPressed: UpdateCheck.dismissVideo,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FilledButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Watch on YouTube'),
                        onPressed: open,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
