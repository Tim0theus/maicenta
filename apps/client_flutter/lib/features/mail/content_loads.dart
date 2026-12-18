import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';

/// Messages whose text is being fetched from the server right now, so the
/// reading pane can show that it is on its way instead of an empty mail.
class ContentLoads extends ChangeNotifier {
  final _ids = <String>{};

  bool contains(String messageId) => _ids.contains(messageId);

  /// Marks [messageId] as loading; `false` when it already is.
  bool add(String messageId) {
    if (!_ids.add(messageId)) return false;
    notifyListeners();
    return true;
  }

  void remove(String messageId) {
    if (_ids.remove(messageId)) notifyListeners();
  }
}

/// A small spinner with [label], shown where the text of a mail appears
/// while it is loaded from the server.
class ContentLoadingLine extends StatelessWidget {
  const ContentLoadingLine({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final muted = MaicentaPalette.of(context).mutedText;
    return Row(
      children: [
        const SizedBox.square(
          dimension: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 12, color: muted)),
        ),
      ],
    );
  }
}
