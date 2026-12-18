import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../mail/mail_data.dart';
import 'motion.dart';

/// Thin divider between two panes that the user drags to change their
/// widths. It highlights on hover and while dragging; a double click
/// restores the default width.
class PaneResizeHandle extends StatefulWidget {
  const PaneResizeHandle({
    super.key,
    required this.size,
    required this.onResize,
    this.onDragEnd,
    this.onReset,
  });

  /// Width the handle takes in the row, wide enough to grab comfortably.
  static const double width = 7;

  /// Current width of the pane the handle resizes.
  final double size;

  /// Receives the width the pane should get: its width when grabbed plus
  /// the pointer movement since then.
  final ValueChanged<double> onResize;
  final VoidCallback? onDragEnd;
  final VoidCallback? onReset;

  @override
  State<PaneResizeHandle> createState() => _PaneResizeHandleState();
}

class _PaneResizeHandleState extends State<PaneResizeHandle> {
  bool hovered = false;
  bool dragging = false;

  /// Pointer position and pane width when the divider was grabbed.
  double grabbedAt = 0;
  double sizeAtGrab = 0;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final active = hovered || dragging;
    return Tooltip(
      message: context.l10n.paneResizeTooltip,
      waitDuration: const Duration(milliseconds: 700),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // The divider follows the pointer from where it was grabbed.
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: (details) => setState(() {
            dragging = true;
            grabbedAt = details.globalPosition.dx;
            sizeAtGrab = widget.size;
          }),
          // Measured from the grab point, so no movement gets lost while
          // the gesture is recognized or when several arrive in one frame.
          onHorizontalDragUpdate: (details) => widget.onResize(
            sizeAtGrab + details.globalPosition.dx - grabbedAt,
          ),
          onHorizontalDragEnd: (_) {
            setState(() => dragging = false);
            widget.onDragEnd?.call();
          },
          onHorizontalDragCancel: () => setState(() => dragging = false),
          onDoubleTap: widget.onReset,
          child: SizedBox(
            width: PaneResizeHandle.width,
            child: Center(
              child: AnimatedContainer(
                duration: Motion.of(context, Motion.fast),
                curve: Curves.easeOut,
                width: active ? 3 : 1,
                decoration: BoxDecoration(
                  color: active ? maicentaPrimaryBlue : palette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Size limits of the resizable mail panes.
abstract final class PaneLimits {
  static const defaults = MailPaneWidths(folderPane: 244, messageList: 355);
  static const minFolderPane = 160.0;
  static const maxFolderPane = 480.0;
  static const minMessageList = 260.0;
  static const maxMessageList = 1000.0;

  /// The reading pane always keeps at least this much room.
  static const minReadingPane = 320.0;
}

/// Widths the panes get in [available] logical pixels: each stays within
/// its limits, the reading pane keeps its minimum, and the wanted widths
/// give way when the window is too narrow.
MailPaneWidths fitPaneWidths(
  MailPaneWidths wanted, {
  required double available,
  required bool folderPane,
  required bool readingPane,
}) {
  final handles =
      (folderPane ? PaneResizeHandle.width : 0) +
      (readingPane ? PaneResizeHandle.width : 0);
  final reading = readingPane ? PaneLimits.minReadingPane : 0.0;
  double fit(double value, double min, double max) =>
      value.clamp(min, math.max(min, max)).toDouble();
  final folder = folderPane
      ? fit(
          wanted.folderPane,
          PaneLimits.minFolderPane,
          math.min(
            PaneLimits.maxFolderPane,
            available - handles - reading - PaneLimits.minMessageList,
          ),
        )
      : 0.0;
  final list = fit(
    wanted.messageList,
    PaneLimits.minMessageList,
    math.min(PaneLimits.maxMessageList, available - handles - reading - folder),
  );
  return MailPaneWidths(folderPane: folder, messageList: list);
}
