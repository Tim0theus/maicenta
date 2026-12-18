import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../workspace/motion.dart';
import 'recipient_suggestions.dart';

/// An address field of the composer that suggests recipients while the user
/// types: addresses they wrote to before and their contacts.
///
/// Arrow keys move through the list, Enter or Tab takes the marked
/// suggestion, Escape closes the list. Addresses the user wrote to before
/// carry an X that removes them from the suggestions.
class RecipientField extends StatefulWidget {
  const RecipientField({
    super.key,
    required this.controller,
    required this.suggestions,
    this.onForget,
    this.fieldKey,
    this.hintText,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final List<RecipientSuggestion> suggestions;

  /// Removes an address the user wrote to before from the suggestions.
  final ValueChanged<RecipientSuggestion>? onForget;
  final Key? fieldKey;
  final String? hintText;
  final bool autofocus;

  @override
  State<RecipientField> createState() => _RecipientFieldState();
}

class _RecipientFieldState extends State<RecipientField> {
  final FocusNode focusNode = FocusNode();
  final OverlayPortalController portal = OverlayPortalController();
  final LayerLink link = LayerLink();
  final ScrollController listScroll = ScrollController();
  List<RecipientSuggestion> options = const [];
  int highlighted = 0;
  bool dismissed = false;
  String lastText = '';

  static const rowHeight = 48.0;
  static const maxVisibleRows = 6;

  @override
  void initState() {
    super.initState();
    lastText = widget.controller.text;
    widget.controller.addListener(_onTextChanged);
    focusNode.addListener(_onFocusChanged);
    focusNode.onKeyEvent = _onKey;
  }

  @override
  void didUpdateWidget(RecipientField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
    if (oldWidget.suggestions != widget.suggestions) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    focusNode.dispose();
    listScroll.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.controller.text;
    if (text != lastText) {
      lastText = text;
      dismissed = false;
    }
    _refresh();
  }

  void _onFocusChanged() {
    if (!focusNode.hasFocus) {
      dismissed = false;
    }
    _refresh();
  }

  void _refresh() {
    final value = widget.controller.value;
    final cursor = value.selection.isValid
        ? value.selection.baseOffset
        : value.text.length;
    final token = recipientTokenAt(value.text, cursor);
    final next = focusNode.hasFocus && !dismissed
        ? matchRecipientSuggestions(
            widget.suggestions,
            token.query,
            exclude: recipientsOutsideToken(value.text, cursor),
          )
        : const <RecipientSuggestion>[];
    final changed = !_sameOptions(next, options);
    if (changed) {
      setState(() {
        options = next;
        highlighted = 0;
      });
      if (listScroll.hasClients) listScroll.jumpTo(0);
    }
    if (options.isEmpty) {
      if (portal.isShowing) portal.hide();
    } else if (!portal.isShowing) {
      portal.show();
    }
  }

  static bool _sameOptions(
    List<RecipientSuggestion> a,
    List<RecipientSuggestion> b,
  ) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (options.isEmpty || event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _highlight((highlighted + 1) % options.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _highlight((highlighted - 1 + options.length) % options.length);
      return KeyEventResult.handled;
    }
    if (event is KeyRepeatEvent) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.tab) {
      _select(options[highlighted]);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      dismissed = true;
      _refresh();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _highlight(int index) {
    setState(() => highlighted = index);
    if (!listScroll.hasClients) return;
    final top = index * rowHeight;
    final bottom = top + rowHeight;
    final position = listScroll.position;
    if (top < position.pixels) {
      listScroll.jumpTo(top);
    } else if (bottom > position.pixels + position.viewportDimension) {
      listScroll.jumpTo(bottom - position.viewportDimension);
    }
  }

  void _select(RecipientSuggestion suggestion) {
    final value = widget.controller.value;
    final cursor = value.selection.isValid
        ? value.selection.baseOffset
        : value.text.length;
    final replaced = replaceRecipientToken(
      value.text,
      cursor,
      suggestion.recipient,
    );
    widget.controller.value = TextEditingValue(
      text: replaced.text,
      selection: TextSelection.collapsed(offset: replaced.cursor),
    );
    focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    // No LayoutBuilder here: the composer's header sizes its rows by their
    // intrinsic height, which a LayoutBuilder cannot report.
    return CompositedTransformTarget(
      link: link,
      child: OverlayPortal(
        controller: portal,
        overlayChildBuilder: _buildOptions,
        child: TextField(
          key: widget.fieldKey,
          controller: widget.controller,
          focusNode: focusNode,
          autofocus: widget.autofocus,
          decoration: InputDecoration(hintText: widget.hintText),
        ),
      ),
    );
  }

  /// As wide as the field, within limits; measured from the last layout.
  double get listWidth {
    final box = context.findRenderObject();
    final width = box is RenderBox && box.hasSize ? box.size.width : 360.0;
    return width.clamp(320.0, 560.0);
  }

  Widget _buildOptions(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final l10n = context.l10n;
    final visibleRows = options.length.clamp(1, maxVisibleRows);
    return CompositedTransformFollower(
      link: link,
      showWhenUnlinked: false,
      targetAnchor: Alignment.bottomLeft,
      offset: const Offset(-4, 4),
      child: Align(
        alignment: Alignment.topLeft,
        child: TextFieldTapRegion(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Motion.of(context, Motion.fast),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * -6),
                child: child,
              ),
            ),
            child: Semantics(
              label: l10n.composeSuggestionsLabel,
              container: true,
              child: Material(
                key: const Key('recipient-suggestions'),
                elevation: 8,
                color: palette.window,
                shadowColor: Colors.black38,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: palette.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  width: listWidth,
                  height: visibleRows * rowHeight + 8,
                  child: ListView.builder(
                    controller: listScroll,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemExtent: rowHeight,
                    itemCount: options.length,
                    itemBuilder: (context, index) => _SuggestionRow(
                      suggestion: options[index],
                      highlighted: index == highlighted,
                      onHover: () {
                        if (highlighted != index) {
                          setState(() => highlighted = index);
                        }
                      },
                      onSelect: () => _select(options[index]),
                      onForget: widget.onForget == null
                          ? null
                          : () {
                              widget.onForget!(options[index]);
                              focusNode.requestFocus();
                            },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.suggestion,
    required this.highlighted,
    required this.onHover,
    required this.onSelect,
    required this.onForget,
  });

  final RecipientSuggestion suggestion;
  final bool highlighted;
  final VoidCallback onHover;
  final VoidCallback onSelect;
  final VoidCallback? onForget;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final l10n = context.l10n;
    final hasName = suggestion.name.trim().isNotEmpty;
    final title = hasName ? suggestion.name.trim() : suggestion.address;
    final initial = title.characters.first.toUpperCase();
    final canForget = suggestion.remembered && !suggestion.fromContacts;
    return MouseRegion(
      onEnter: (_) => onHover(),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: Key('recipient-suggestion-${suggestion.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: onSelect,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.fast),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.only(left: 8, right: 4),
          decoration: BoxDecoration(
            color: highlighted ? palette.selected : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: palette.selectedStrong,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (hasName)
                      Text(
                        suggestion.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.mutedText,
                        ),
                      ),
                  ],
                ),
              ),
              Tooltip(
                message: suggestion.fromContacts
                    ? l10n.composeSuggestionContact
                    : l10n.composeSuggestionRecent,
                child: Icon(
                  suggestion.fromContacts
                      ? Icons.contacts_outlined
                      : Icons.history,
                  size: 16,
                  color: palette.mutedText,
                ),
              ),
              SizedBox(
                width: 32,
                child: canForget && onForget != null
                    ? _ForgetButton(
                        key: Key('recipient-forget-${suggestion.key}'),
                        onPressed: onForget!,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The X that removes an address from the suggestions; it turns red under
/// the pointer as it deletes something.
class _ForgetButton extends StatefulWidget {
  const _ForgetButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_ForgetButton> createState() => _ForgetButtonState();
}

class _ForgetButtonState extends State<_ForgetButton> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return Tooltip(
      message: context.l10n.composeSuggestionRemove,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
              color: hovered ? palette.dangerTint : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.close,
              size: 15,
              color: hovered ? palette.danger : palette.mutedText,
            ),
          ),
        ),
      ),
    );
  }
}
