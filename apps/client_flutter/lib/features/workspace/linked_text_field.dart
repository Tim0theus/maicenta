import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';
import 'web_links.dart';

export 'web_links.dart';

/// Opens [url] in the system's browser.
Future<bool> openWebLink(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// A multi-line text field whose web addresses can be clicked.
///
/// While the field is not being edited and its text holds addresses, it
/// shows the text with the addresses as blue, underlined links; a click on
/// one opens it in the browser. A click anywhere else, or on the pencil,
/// starts editing. Without addresses it is a plain text field.
class LinkedTextField extends StatefulWidget {
  const LinkedTextField({
    super.key,
    required this.fieldKey,
    required this.controller,
    required this.labelText,
    this.minLines = 4,
    this.maxLines = 10,
    this.onOpenLink = openWebLink,
  });

  /// Key of the editable field; the link view is `<key>-links`.
  final ValueKey<String> fieldKey;
  final TextEditingController controller;
  final String labelText;
  final int minLines;
  final int maxLines;
  final Future<bool> Function(String url) onOpenLink;

  @override
  State<LinkedTextField> createState() => _LinkedTextFieldState();
}

class _LinkedTextFieldState extends State<LinkedTextField> {
  final focusNode = FocusNode();
  final recognizers = <TapGestureRecognizer>[];

  @override
  void initState() {
    super.initState();
    focusNode.addListener(_rebuild);
    widget.controller.addListener(_rebuild);
  }

  @override
  void didUpdateWidget(covariant LinkedTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_rebuild);
      widget.controller.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_rebuild);
    focusNode.dispose();
    _disposeRecognizers();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _disposeRecognizers() {
    for (final recognizer in recognizers) {
      recognizer.dispose();
    }
    recognizers.clear();
  }

  void startEditing() {
    final text = widget.controller.text;
    widget.controller.selection = TextSelection.collapsed(offset: text.length);
    focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    final links = focusNode.hasFocus ? const <TextLink>[] : findWebLinks(text);
    final field = TextFormField(
      key: widget.fieldKey,
      controller: widget.controller,
      focusNode: focusNode,
      decoration: InputDecoration(
        labelText: widget.labelText,
        alignLabelWithHint: true,
      ),
      minLines: widget.minLines,
      maxLines: widget.maxLines,
    );
    if (links.isEmpty) {
      _disposeRecognizers();
      return field;
    }
    return Stack(
      children: [
        // Keeps the field, its focus and its form state while the links
        // are shown on top.
        Offstage(child: field),
        _linkView(context, text, links),
      ],
    );
  }

  Widget _linkView(BuildContext context, String text, List<TextLink> links) {
    _disposeRecognizers();
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyLarge ?? const TextStyle(fontSize: 14);
    final linkStyle = style.copyWith(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: theme.colorScheme.primary,
    );
    final spans = <InlineSpan>[];
    var position = 0;
    for (final link in links) {
      if (link.start > position) {
        spans.add(TextSpan(text: text.substring(position, link.start)));
      }
      final recognizer = TapGestureRecognizer()
        ..onTap = () => widget.onOpenLink(link.url);
      recognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: text.substring(link.start, link.end),
          style: linkStyle,
          recognizer: recognizer,
          mouseCursor: SystemMouseCursors.click,
        ),
      );
      position = link.end;
    }
    if (position < text.length) {
      spans.add(TextSpan(text: text.substring(position)));
    }
    final lineHeight = (style.fontSize ?? 14) * (style.height ?? 1.4);
    return MouseRegion(
      cursor: SystemMouseCursors.text,
      child: GestureDetector(
        key: ValueKey('${widget.fieldKey.value}-links'),
        behavior: HitTestBehavior.opaque,
        onTap: startEditing,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: widget.labelText,
            alignLabelWithHint: true,
            suffixIcon: Align(
              alignment: Alignment.topCenter,
              widthFactor: 1,
              heightFactor: 1,
              child: IconButton(
                key: ValueKey('${widget.fieldKey.value}-edit'),
                tooltip: context.l10n.linkedTextEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: startEditing,
              ),
            ),
          ),
          isEmpty: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: lineHeight * widget.minLines,
            ),
            child: Text.rich(TextSpan(style: style, children: spans)),
          ),
        ),
      ),
    );
  }
}
