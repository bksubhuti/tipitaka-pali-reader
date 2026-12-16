import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/update_check.dart';

const _channel = 'https://www.youtube.com/channel/UCMKjBJT7vMjyWt8RU4lpiDg';

/// On the home screen, a card for each video in messages.json
/// (`general.videos`, newest first: url and title), opened on YouTube;
/// nothing when there is none. A card's bin puts that video away.
///
/// To add a video: put {url, title} first in `general.videos`, and set
/// `general.video` to the same for builds older than the list.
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
    return ValueListenableBuilder<List<(String, String)>>(
      valueListenable: UpdateCheck.shown,
      builder: (context, videos, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (final v in videos) _card(context, v)],
      ),
    );
  }

  Widget _card(BuildContext context, (String, String) video) {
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
                            onPressed: () => UpdateCheck.dismissVideo(url),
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
  }
}

/// Every video in messages.json, newest first, each opened on YouTube,
/// and a link to the channel.
Future<void> showVideoList(BuildContext context) {
  final videos = UpdateCheck.videos;
  void open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  return showDialog(
    context: context,
    builder: (context) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Videos',
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: MaterialLocalizations.of(context)
                        .closeButtonTooltip,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (url, title) in videos)
                    ListTile(
                      leading: const Icon(Icons.smart_display,
                          color: Color(0xFFFF0000)),
                      title: Text(title.isEmpty ? url : title),
                      onTap: () => open(url),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('YouTube channel'),
              onTap: () => open(_channel),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}
