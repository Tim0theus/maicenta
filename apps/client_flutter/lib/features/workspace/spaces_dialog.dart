import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import 'motion.dart';
import 'spaces.dart';

/// An account that can be assigned to a space.
class SpaceAccountOption {
  const SpaceAccountOption({
    required this.id,
    required this.label,
    required this.detail,
    required this.icon,
  });

  final String id;
  final String label;
  final String detail;
  final IconData icon;
}

/// Lets the user create, rename, color, delete spaces and assign accounts.
/// Returns the complete new list, or `null` when cancelled.
Future<List<WorkspaceSpace>?> showSpacesDialog(
  BuildContext context, {
  required List<WorkspaceSpace> spaces,
  required List<SpaceAccountOption> accounts,
  String? initialSpaceId,
}) {
  return showMaicentaDialog<List<WorkspaceSpace>>(
    context: context,
    builder: (_) => SpacesDialog(
      spaces: spaces,
      accounts: accounts,
      initialSpaceId: initialSpaceId,
    ),
  );
}

class SpacesDialog extends StatefulWidget {
  const SpacesDialog({
    super.key,
    required this.spaces,
    required this.accounts,
    this.initialSpaceId,
  });

  final List<WorkspaceSpace> spaces;
  final List<SpaceAccountOption> accounts;
  final String? initialSpaceId;

  @override
  State<SpacesDialog> createState() => _SpacesDialogState();
}

class _SpacesDialogState extends State<SpacesDialog> {
  late final List<WorkspaceSpace> spaces = [...widget.spaces];
  late String? selectedId =
      widget.spaces.any((space) => space.id == widget.initialSpaceId)
      ? widget.initialSpaceId
      : widget.spaces.firstOrNull?.id;
  final nameController = TextEditingController();
  bool showNameError = false;

  int get selectedIndex => spaces.indexWhere((space) => space.id == selectedId);

  WorkspaceSpace? get selected =>
      selectedIndex < 0 ? null : spaces[selectedIndex];

  @override
  void initState() {
    super.initState();
    nameController.text = selected?.name ?? '';
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  void select(String id) {
    setState(() {
      selectedId = id;
      nameController.text = selected?.name ?? '';
    });
  }

  /// Changes the selected space. Reads the current entry, so a change never
  /// undoes an earlier one made since the last build.
  void update(WorkspaceSpace Function(WorkspaceSpace space) change) {
    final index = selectedIndex;
    if (index < 0) return;
    setState(() => spaces[index] = change(spaces[index]));
  }

  void add() {
    final space = WorkspaceSpace(
      id: newSpaceId(spaces),
      name: context.l10n.spacesDefaultName,
      color: spaces.length % spaceColors.length,
    );
    setState(() {
      spaces.add(space);
      selectedId = space.id;
      nameController.text = space.name;
      nameController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: space.name.length,
      );
    });
  }

  void delete() {
    final index = selectedIndex;
    if (index < 0) return;
    setState(() {
      spaces.removeAt(index);
      final next = spaces.isEmpty
          ? null
          : spaces[index.clamp(0, spaces.length - 1)];
      selectedId = next?.id;
      nameController.text = next?.name ?? '';
    });
  }

  void save() {
    if (spaces.any((space) => space.name.trim().isEmpty)) {
      setState(() => showNameError = true);
      return;
    }
    closeDialog(context, [
      for (final space in spaces) space.copyWith(name: space.name.trim()),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    return Dialog(
      child: SizedBox(
        width: 720,
        // Tall enough for several accounts, but never taller than the window.
        height: (MediaQuery.sizeOf(context).height * 0.85).clamp(360, 620),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.layers_outlined, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    l10n.spacesDialogTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l10n.spacesDialogIntro,
                style: TextStyle(fontSize: 12, color: palette.mutedText),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 210, child: spaceList(context)),
                    VerticalDivider(width: 25, color: palette.border),
                    Expanded(
                      child: AnimatedSwitcher(
                        layoutBuilder: Motion.switcherLayout,
                        duration: Motion.of(context, Motion.fast),
                        child: selected == null
                            ? Center(
                                key: const ValueKey('empty'),
                                child: Text(
                                  l10n.spacesEmpty,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: palette.mutedText),
                                ),
                              )
                            : editor(context, selected!),
                      ),
                    ),
                  ],
                ),
              ),
              if (showNameError)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l10n.spacesNameRequired,
                    key: const Key('spaces-name-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Spacer(),
                  TextButton(
                    key: const Key('spaces-cancel'),
                    onPressed: () => closeDialog(context),
                    child: Text(l10n.workspaceCancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('spaces-save'),
                    onPressed: save,
                    child: Text(l10n.workspaceSave),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget spaceList(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              for (final space in spaces)
                AnimatedContainer(
                  duration: Motion.of(context, Motion.fast),
                  margin: const EdgeInsets.only(bottom: 2),
                  decoration: BoxDecoration(
                    color: space.id == selectedId
                        ? palette.selected
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: InkWell(
                    key: Key('space-entry-${space.id}'),
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => select(space.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: spaceColor(space.color),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              space.name.trim().isEmpty ? '—' : space.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Text(
                            '${space.accountIds.length}',
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          key: const Key('spaces-add'),
          onPressed: add,
          icon: const Icon(Icons.add, size: 16),
          label: Text(context.l10n.spacesAdd),
        ),
      ],
    );
  }

  Widget editor(BuildContext context, WorkspaceSpace space) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    return Column(
      key: ValueKey(space.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('space-name'),
          controller: nameController,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            labelText: l10n.spacesName,
            counterText: '',
          ),
          onChanged: (value) {
            update((current) => current.copyWith(name: value));
            if (showNameError && value.trim().isNotEmpty) {
              setState(() => showNameError = false);
            }
          },
        ),
        const SizedBox(height: 4),
        Text(l10n.spacesColor, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            for (var index = 0; index < spaceColors.length; index++)
              _ColorChoice(
                key: Key('space-color-$index'),
                color: spaceColors[index],
                selected: space.color == index,
                onTap: () =>
                    update((current) => current.copyWith(color: index)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l10n.spacesAccounts, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        if (widget.accounts.isEmpty)
          Text(
            l10n.spacesNoAccounts,
            style: TextStyle(fontSize: 12, color: palette.mutedText),
          ),
        Expanded(
          child: ListView(
            children: [
              for (final account in widget.accounts)
                CheckboxListTile(
                  key: Key('space-account-${account.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: space.contains(account.id),
                  onChanged: (checked) => update(
                    (current) => current.copyWith(
                      accountIds: [
                        ...current.accountIds.where((id) => id != account.id),
                        if (checked ?? false) account.id,
                      ],
                    ),
                  ),
                  secondary: Icon(account.icon, size: 18),
                  title: Text(
                    account.label,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  subtitle: Text(
                    account.detail,
                    style: TextStyle(fontSize: 11, color: palette.mutedText),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('space-delete'),
            onPressed: delete,
            style: TextButton.styleFrom(foregroundColor: palette.danger),
            icon: const Icon(Icons.delete_outline, size: 16),
            label: Text(l10n.spacesDelete),
          ),
        ),
      ],
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 16,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.fast),
        curve: Curves.easeOutBack,
        width: selected ? 26 : 22,
        height: selected ? 26 : 22,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.onSurface
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: selected
            ? const Icon(Icons.check, size: 14, color: Colors.white)
            : null,
      ),
    );
  }
}
