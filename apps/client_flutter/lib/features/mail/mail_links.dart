import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../workspace/motion.dart';

/// Schemes a click in a mail opens in the system's browser or app.
const externalLinkSchemes = {'http', 'https', 'tel'};

/// What a click on a link in a mail does.
class MailLinkActions {
  const MailLinkActions({
    required this.composeTo,
    this.launch = openExternally,
  });

  /// Opens a new mail to the address of a `mailto:` link.
  final Future<void> Function(String to, String? subject) composeTo;

  /// Opens web and phone links outside the app.
  final Future<bool> Function(Uri uri) launch;
}

Future<bool> openExternally(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// The address of a `mailto:` link, or `null` for other links.
String? mailtoAddress(Uri uri) {
  if (uri.scheme.toLowerCase() != 'mailto') return null;
  final address = Uri.decodeComponent(uri.path).trim();
  return address.isEmpty ? null : address;
}

/// Opens [url] from a mail: web and phone links outside the app, `mailto:`
/// links in a new mail. Other schemes stay blocked and a notice says so.
///
/// Returns `false` for links to an anchor in the same mail, so the viewer
/// scrolls there itself.
Future<bool> openMailLink(
  BuildContext context,
  String url,
  MailLinkActions? actions,
) async {
  if (url.startsWith('#')) return false;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = context.l10n;
  void notify(String text) =>
      messenger?.showSnackBar(SnackBar(content: Text(text)));

  final uri = Uri.tryParse(url.trim());
  if (uri == null) {
    notify(l10n.mailLinkInvalid(url));
    return true;
  }
  final scheme = uri.scheme.toLowerCase();
  if (scheme == 'mailto') {
    final address = mailtoAddress(uri);
    if (actions != null && address != null) {
      await actions.composeTo(address, uri.queryParameters['subject']);
      return true;
    }
  }
  if (!externalLinkSchemes.contains(scheme) && scheme != 'mailto') {
    notify(l10n.mailLinkBlocked(url));
    return true;
  }
  final opened = await (actions?.launch ?? openExternally)(uri);
  if (!opened) notify(l10n.mailLinkNotOpened(url));
  return true;
}

/// The context menu of a link in a mail: open it or copy it.
Future<void> showMailLinkMenu(
  BuildContext context, {
  required String url,
  required Offset position,
  required MailLinkActions? actions,
}) async {
  final l10n = context.l10n;
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  final address = switch (Uri.tryParse(url)) {
    final uri? => mailtoAddress(uri),
    null => null,
  };
  final choice = await showMenu<String>(
    context: context,
    position: RelativeRect.fromRect(
      Rect.fromPoints(position, position),
      Offset.zero & overlay.size,
    ),
    items: [
      PopupMenuItem(
        key: const Key('mail-link-open'),
        value: 'open',
        child: _MenuRow(icon: Icons.open_in_new, label: l10n.mailLinkOpen),
      ),
      PopupMenuItem(
        key: const Key('mail-link-copy'),
        value: 'copy',
        child: _MenuRow(
          icon: Icons.link,
          label: address == null ? l10n.mailLinkCopy : l10n.mailLinkCopyAddress,
        ),
      ),
    ],
  );
  if (!context.mounted) return;
  switch (choice) {
    case 'open':
      await openMailLink(context, url, actions);
    case 'copy':
      await Clipboard.setData(ClipboardData(text: address ?? url));
      if (!context.mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            address == null ? l10n.mailLinkCopied : l10n.mailLinkAddressCopied,
          ),
        ),
      );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18),
      const SizedBox(width: 10),
      Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
    ],
  );
}

/// The target of the link under the mouse; `null` off links.
///
/// The mouse can leave a link only after its mail was closed, so changes
/// after [dispose] are ignored.
class HoveredLink extends ValueNotifier<String?> {
  HoveredLink() : super(null);

  bool _disposed = false;

  @override
  set value(String? newValue) {
    if (!_disposed) super.value = newValue;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Shows where the link under the mouse leads, at the bottom left like a
/// browser's status line, so a link whose text names another site stands
/// out before the click.
class LinkTargetBar extends StatelessWidget {
  const LinkTargetBar({super.key, required this.hoveredLink});

  final ValueListenable<String?> hoveredLink;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return ValueListenableBuilder<String?>(
      valueListenable: hoveredLink,
      builder: (context, url, _) => IgnorePointer(
        child: AnimatedSwitcher(
          layoutBuilder: Motion.switcherLayout,
          duration: Motion.of(context, Motion.fast),
          child: url == null
              ? const SizedBox.shrink()
              : Container(
                  key: const Key('mail-link-target'),
                  constraints: const BoxConstraints(maxWidth: 560),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.chrome,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: palette.border),
                    boxShadow: const [
                      BoxShadow(blurRadius: 6, color: Color(0x33000000)),
                    ],
                  ),
                  child: Text(
                    url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
        ),
      ),
    );
  }
}
