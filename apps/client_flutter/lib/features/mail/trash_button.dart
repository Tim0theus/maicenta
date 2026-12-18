import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';

/// The red trash can on a message row.
///
/// On hover it fills, grows a little, gets a soft red background and gives a
/// short wiggle, so the destructive action is obvious before the click. The
/// wiggle is left out when the system asks to reduce motion.
class TrashButton extends StatefulWidget {
  const TrashButton({
    super.key,
    required this.tooltip,
    required this.onTap,
    this.size = 15,
  });

  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  State<TrashButton> createState() => _TrashButtonState();
}

class _TrashButtonState extends State<TrashButton>
    with SingleTickerProviderStateMixin {
  static const _hoverDuration = Duration(milliseconds: 150);

  late final AnimationController wiggle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  /// Turns of a damped shake: left, right, left, rest.
  late final Animation<double> turns = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: -0.035), weight: 1),
    TweenSequenceItem(tween: Tween(begin: -0.035, end: 0.03), weight: 2),
    TweenSequenceItem(tween: Tween(begin: 0.03, end: -0.015), weight: 2),
    TweenSequenceItem(tween: Tween(begin: -0.015, end: 0), weight: 1),
  ]).animate(CurvedAnimation(parent: wiggle, curve: Curves.easeOut));

  bool hovered = false;

  void setHovered(bool value) {
    if (hovered == value) return;
    setState(() => hovered = value);
    if (value && !MediaQuery.disableAnimationsOf(context)) {
      wiggle.forward(from: 0);
    }
  }

  @override
  void dispose() {
    wiggle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setHovered(true),
        onExit: (_) => setHovered(false),
        child: GestureDetector(
          onTap: widget.onTap,
          // Scaling the whole badge grows the red circle with the icon
          // without changing the row's layout.
          child: AnimatedScale(
            scale: hovered ? 1.18 : 1,
            duration: _hoverDuration,
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: _hoverDuration,
              curve: Curves.easeOut,
              padding: const EdgeInsets.all(1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hovered ? palette.dangerTint : Colors.transparent,
              ),
              child: RotationTransition(
                turns: turns,
                child: Icon(
                  hovered ? Icons.delete : Icons.delete_outline,
                  key: const Key('trash-button-icon'),
                  size: widget.size,
                  color: palette.danger,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
