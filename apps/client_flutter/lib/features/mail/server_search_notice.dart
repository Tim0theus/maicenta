import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';

/// The strip above search results while the mail servers are searched for
/// mail whose text is not stored locally, and afterwards when they found
/// more matches than were downloaded.
class ServerSearchNotice extends StatelessWidget {
  const ServerSearchNotice({
    super.key,
    required this.running,
    required this.remaining,
    required this.onLoadMore,
  });

  final bool running;

  /// Matches whose text is still only on the server.
  final int remaining;

  /// Downloads the next matches.
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final textStyle = TextStyle(fontSize: 11, color: palette.mutedText);
    return Container(
      // Distinct keys let the list's switcher fade between the two states.
      key: Key(running ? 'server-search-running' : 'server-search-more'),
      height: 30,
      padding: const EdgeInsets.only(left: 13, right: 4),
      decoration: BoxDecoration(
        color: palette.subtle,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          if (running)
            const SizedBox.square(
              dimension: 12,
              child: CircularProgressIndicator(strokeWidth: 1.6),
            )
          else
            Icon(Icons.cloud_outlined, size: 15, color: palette.mutedText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              running
                  ? l10n.searchServerRunning
                  : l10n.searchServerMore(remaining),
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
          ),
          if (!running)
            Tooltip(
              message: l10n.searchServerLoadMoreTooltip,
              child: TextButton(
                key: const Key('server-search-load-more'),
                onPressed: onLoadMore,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(fontSize: 11),
                ),
                child: Text(l10n.searchServerLoadMore),
              ),
            ),
        ],
      ),
    );
  }
}
