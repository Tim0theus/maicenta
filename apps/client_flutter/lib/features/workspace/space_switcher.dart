import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import 'motion.dart';
import 'spaces.dart';

/// Value of the menu entry that opens the space settings.
const _manageValue = '\u0000manage';

/// Value of the menu entry that shows every account.
const _allValue = '\u0000all';

/// Pill in the title bar that shows the active space and switches it.
class SpaceSwitcher extends StatefulWidget {
  const SpaceSwitcher({
    super.key,
    required this.spaces,
    required this.activeSpaceId,
    required this.onSelected,
    required this.onManage,
  });

  final List<WorkspaceSpace> spaces;
  final String? activeSpaceId;

  /// Receives the chosen space id, or `null` for "All".
  final ValueChanged<String?> onSelected;
  final VoidCallback onManage;

  @override
  State<SpaceSwitcher> createState() => _SpaceSwitcherState();
}

class _SpaceSwitcherState extends State<SpaceSwitcher> {
  bool hovered = false;

  WorkspaceSpace? get active => widget.spaces
      .where((space) => space.id == widget.activeSpaceId)
      .firstOrNull;

  Future<void> openMenu() async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(box.size.bottomLeft(Offset.zero), ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );
    final l10n = context.l10n;
    final choice = await showMenu<String>(
      context: context,
      position: position,
      items: [
        _entry(
          value: _allValue,
          key: const Key('space-option-all'),
          leading: const Icon(Icons.layers_outlined, size: 16),
          label: l10n.spacesAll,
          selected: widget.activeSpaceId == null,
        ),
        for (final space in widget.spaces)
          _entry(
            value: space.id,
            key: Key('space-option-${space.id}'),
            leading: _Dot(color: spaceColor(space.color)),
            label: space.name,
            selected: space.id == widget.activeSpaceId,
          ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          key: const Key('space-manage'),
          value: _manageValue,
          height: 36,
          child: Row(
            children: [
              const Icon(Icons.tune, size: 16),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  l10n.spacesManage,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (choice == null || !mounted) return;
    if (choice == _manageValue) {
      widget.onManage();
    } else {
      widget.onSelected(choice == _allValue ? null : choice);
    }
  }

  PopupMenuItem<String> _entry({
    required String value,
    required Key key,
    required Widget leading,
    required String label,
    required bool selected,
  }) {
    return PopupMenuItem<String>(
      key: key,
      value: value,
      height: 36,
      child: Row(
        children: [
          SizedBox(width: 16, child: Center(child: leading)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          if (selected) const Icon(Icons.check, size: 16),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final space = active;
    final palette = MaicentaPalette.of(context);
    final accent = space == null ? null : spaceColor(space.color);
    final duration = Motion.of(context, Motion.fast);
    return Tooltip(
      message: l10n.spacesSwitcherTooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: GestureDetector(
          key: const Key('space-switcher'),
          onTap: openMenu,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOut,
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: accent != null
                  ? accent.withValues(alpha: hovered ? 0.28 : 0.18)
                  : hovered
                  ? palette.subtle
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: accent ?? palette.border,
                width: accent == null ? 1 : 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  layoutBuilder: Motion.switcherLayout,
                  duration: duration,
                  child: space == null
                      ? const Icon(
                          Icons.layers_outlined,
                          key: ValueKey('all'),
                          size: 14,
                        )
                      : _Dot(key: ValueKey(space.id), color: accent!),
                ),
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: AnimatedSwitcher(
                    layoutBuilder: Motion.switcherLayout,
                    duration: duration,
                    child: Text(
                      space?.name ?? l10n.spacesAll,
                      key: ValueKey(space?.id ?? 'all'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(Icons.expand_more, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
