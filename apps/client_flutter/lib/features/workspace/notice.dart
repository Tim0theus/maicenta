import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// What a short notice at the bottom of the window reports.
enum NoticeTone { info, success, warning }

/// Icon and text of a notice; the icon pops in when the notice appears.
class NoticeContent extends StatelessWidget {
  const NoticeContent(this.message, {super.key, this.tone = NoticeTone.info});

  final String message;
  final NoticeTone tone;

  @override
  Widget build(BuildContext context) {
    // Snack bars use the inverted surface: dark in light mode, light in dark
    // mode. The icon colors are picked for contrast on that background.
    final onDark = Theme.of(context).brightness == Brightness.light;
    final (icon, color) = switch (tone) {
      NoticeTone.info => (
        Icons.info_outline,
        onDark ? const Color(0xFF8AC5F5) : const Color(0xFF0F6CBD),
      ),
      NoticeTone.success => (
        Icons.check_circle_outline,
        onDark ? const Color(0xFF6CCB5F) : const Color(0xFF107C10),
      ),
      NoticeTone.warning => (
        Icons.error_outline,
        onDark ? const Color(0xFFFCE100) : const Color(0xFF9D5D00),
      ),
    };
    return Row(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.4, end: 1),
          duration: Motion.of(context, const Duration(milliseconds: 320)),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Icon(
            icon,
            key: Key('notice-icon-${tone.name}'),
            size: 18,
            color: color,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ],
    );
  }
}
