import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../workspace/motion.dart';
import 'mail_rules.dart';

/// A mail account a rule can watch.
class RuleAccountOption {
  const RuleAccountOption({required this.id, required this.label});

  final String id;
  final String label;
}

/// A folder a rule can move mail into, in folder-tree order.
class RuleFolderOption {
  const RuleFolderOption({
    required this.id,
    required this.accountId,
    required this.label,
    this.depth = 0,
    this.role = 'custom',
  });

  final String id;
  final String accountId;
  final String label;
  final int depth;
  final String role;
}

/// What the rules dialog hands back: the complete rule list, and the rule
/// to run right away when the user chose "Save and run now".
class MailRulesDialogResult {
  const MailRulesDialogResult(this.rules, {this.runRuleId});

  final List<MailRule> rules;
  final String? runRuleId;
}

/// Lets the user create, edit, order, switch off and delete mail rules.
/// [initialRule] is added and selected, for "Create rule" on a mail.
Future<MailRulesDialogResult?> showMailRulesDialog(
  BuildContext context, {
  required List<MailRule> rules,
  required List<RuleAccountOption> accounts,
  required List<RuleFolderOption> folders,
  MailRule? initialRule,
}) {
  return showMaicentaDialog<MailRulesDialogResult>(
    context: context,
    builder: (_) => MailRulesDialog(
      rules: rules,
      accounts: accounts,
      folders: folders,
      initialRule: initialRule,
    ),
  );
}

class MailRulesDialog extends StatefulWidget {
  const MailRulesDialog({
    super.key,
    required this.rules,
    required this.accounts,
    required this.folders,
    this.initialRule,
  });

  final List<MailRule> rules;
  final List<RuleAccountOption> accounts;
  final List<RuleFolderOption> folders;
  final MailRule? initialRule;

  @override
  State<MailRulesDialog> createState() => _MailRulesDialogState();
}

class _MailRulesDialogState extends State<MailRulesDialog> {
  late final List<MailRule> rules = [...widget.rules, ?widget.initialRule];
  late String? selectedId = widget.initialRule?.id ?? rules.firstOrNull?.id;
  final nameController = TextEditingController();
  RuleProblem? shownProblem;

  int get selectedIndex => rules.indexWhere((rule) => rule.id == selectedId);

  MailRule? get selected => selectedIndex < 0 ? null : rules[selectedIndex];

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
      shownProblem = null;
    });
  }

  /// Changes the selected rule, reading the current entry so changes made
  /// since the last build are kept.
  void update(MailRule Function(MailRule rule) change) {
    final index = selectedIndex;
    if (index < 0) return;
    setState(() {
      rules[index] = change(rules[index]);
      if (shownProblem != null) shownProblem = rules[index].problem;
    });
  }

  void add() {
    final rule = MailRule(
      id: newRuleId(rules),
      name: context.l10n.rulesDefaultName,
      accountId: widget.accounts.length == 1 ? widget.accounts.first.id : null,
    );
    setState(() {
      rules.add(rule);
      selectedId = rule.id;
      shownProblem = null;
      nameController.text = rule.name;
      nameController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: rule.name.length,
      );
    });
  }

  void delete() {
    final index = selectedIndex;
    if (index < 0) return;
    setState(() {
      rules.removeAt(index);
      final next = rules.isEmpty
          ? null
          : rules[index.clamp(0, rules.length - 1)];
      selectedId = next?.id;
      nameController.text = next?.name ?? '';
      shownProblem = null;
    });
  }

  void shift(int offset) {
    final index = selectedIndex;
    final target = index + offset;
    if (index < 0 || target < 0 || target >= rules.length) return;
    setState(() => rules.insert(target, rules.removeAt(index)));
  }

  void save({bool runNow = false}) {
    for (final rule in rules) {
      final problem = rule.problem;
      if (problem != null) {
        setState(() {
          selectedId = rule.id;
          nameController.text = rule.name;
          shownProblem = problem;
        });
        return;
      }
    }
    closeDialog(
      context,
      MailRulesDialogResult([
        for (final rule in rules) rule.copyWith(name: rule.name.trim()),
      ], runRuleId: runNow ? selectedId : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    return Dialog(
      child: SizedBox(
        width: 940,
        height: (MediaQuery.sizeOf(context).height * 0.88).clamp(420, 760),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.rule, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    l10n.rulesTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l10n.rulesIntro,
                style: TextStyle(fontSize: 12, color: palette.mutedText),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 250, child: ruleList(context)),
                    VerticalDivider(width: 25, color: palette.border),
                    Expanded(
                      child: AnimatedSwitcher(
                        layoutBuilder: Motion.switcherLayout,
                        duration: Motion.of(context, Motion.fast),
                        child: selected == null
                            ? Center(
                                key: const ValueKey('empty'),
                                child: Text(
                                  l10n.rulesEmpty,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: palette.mutedText),
                                ),
                              )
                            : _RuleEditor(
                                key: ValueKey(selected!.id),
                                rule: selected!,
                                accounts: widget.accounts,
                                folders: widget.folders,
                                nameController: nameController,
                                onChanged: update,
                                onDelete: delete,
                                onRunNow: () => save(runNow: true),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: Motion.of(context, Motion.fast),
                child: shownProblem == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 16,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              ruleProblemText(l10n, shownProblem!),
                              key: const Key('rules-problem'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Spacer(),
                  TextButton(
                    key: const Key('rules-cancel'),
                    onPressed: () => closeDialog(context),
                    child: Text(l10n.workspaceCancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('rules-save'),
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

  Widget ruleList(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    String accountLabel(String? id) => id == null
        ? l10n.rulesAllAccounts
        : widget.accounts
                  .where((account) => account.id == id)
                  .firstOrNull
                  ?.label ??
              id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              for (final rule in rules)
                AnimatedContainer(
                  duration: Motion.of(context, Motion.fast),
                  margin: const EdgeInsets.only(bottom: 2),
                  decoration: BoxDecoration(
                    color: rule.id == selectedId
                        ? palette.selected
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: InkWell(
                    key: Key('rule-entry-${rule.id}'),
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => select(rule.id),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 2, 8, 2),
                      child: Row(
                        children: [
                          Tooltip(
                            message: l10n.rulesEnabled,
                            child: Checkbox(
                              key: Key('rule-enabled-${rule.id}'),
                              value: rule.enabled,
                              visualDensity: VisualDensity.compact,
                              onChanged: (value) {
                                final index = rules.indexOf(rule);
                                setState(
                                  () => rules[index] = rule.copyWith(
                                    enabled: value ?? false,
                                  ),
                                );
                              },
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  rule.name.trim().isEmpty ? '—' : rule.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: rule.enabled
                                        ? null
                                        : palette.mutedText,
                                  ),
                                ),
                                Text(
                                  accountLabel(rule.accountId),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: palette.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (rule.problem != null)
                            Icon(
                              Icons.error_outline,
                              size: 15,
                              color: Theme.of(context).colorScheme.error,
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
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('rules-add'),
                onPressed: add,
                icon: const Icon(Icons.add, size: 16),
                label: Text(l10n.rulesAdd),
              ),
            ),
            IconButton(
              key: const Key('rules-move-up'),
              tooltip: l10n.rulesMoveUp,
              onPressed: selectedIndex > 0 ? () => shift(-1) : null,
              icon: const Icon(Icons.arrow_upward, size: 18),
            ),
            IconButton(
              key: const Key('rules-move-down'),
              tooltip: l10n.rulesMoveDown,
              onPressed: selectedIndex >= 0 && selectedIndex < rules.length - 1
                  ? () => shift(1)
                  : null,
              icon: const Icon(Icons.arrow_downward, size: 18),
            ),
          ],
        ),
      ],
    );
  }
}

String ruleProblemText(AppLocalizations l10n, RuleProblem problem) =>
    switch (problem) {
      RuleProblem.name => l10n.rulesProblemName,
      RuleProblem.noAction => l10n.rulesProblemNoAction,
      RuleProblem.emptyValue => l10n.rulesProblemEmptyValue,
      RuleProblem.size => l10n.rulesProblemSize,
      RuleProblem.moveNeedsAccount => l10n.rulesProblemMoveNeedsAccount,
      RuleProblem.moveTarget => l10n.rulesProblemMoveTarget,
      RuleProblem.forwardAddress => l10n.rulesProblemForwardAddress,
    };

String ruleFieldLabel(AppLocalizations l10n, RuleField field) =>
    switch (field) {
      RuleField.sender => l10n.rulesFieldSender,
      RuleField.recipients => l10n.rulesFieldRecipients,
      RuleField.subject => l10n.rulesFieldSubject,
      RuleField.body => l10n.rulesFieldBody,
      RuleField.subjectOrBody => l10n.rulesFieldSubjectOrBody,
    };

String textMatchLabel(AppLocalizations l10n, TextMatch matching) =>
    switch (matching) {
      TextMatch.contains => l10n.rulesMatchContains,
      TextMatch.word => l10n.rulesMatchWord,
      TextMatch.equals => l10n.rulesMatchEquals,
    };

String ruleActionLabel(AppLocalizations l10n, RuleActionKind kind) =>
    switch (kind) {
      RuleActionKind.move => l10n.rulesActionMove,
      RuleActionKind.delete => l10n.rulesActionDelete,
      RuleActionKind.forward => l10n.rulesActionForward,
      RuleActionKind.markRead => l10n.rulesActionMarkRead,
      RuleActionKind.flag => l10n.rulesActionFlag,
    };

/// A condition a user can add, with its menu label and icon.
class _ConditionChoice {
  const _ConditionChoice(this.key, this.condition, this.icon);

  final String key;
  final RuleCondition condition;
  final IconData icon;
}

const _conditionChoices = [
  _ConditionChoice(
    'sender',
    RuleCondition.text(RuleField.sender),
    Icons.person_outline,
  ),
  _ConditionChoice(
    'recipients',
    RuleCondition.text(RuleField.recipients),
    Icons.group_outlined,
  ),
  _ConditionChoice(
    'subject',
    RuleCondition.text(RuleField.subject),
    Icons.subject,
  ),
  _ConditionChoice(
    'body',
    RuleCondition.text(RuleField.body),
    Icons.notes_outlined,
  ),
  _ConditionChoice(
    'subject_or_body',
    RuleCondition.text(RuleField.subjectOrBody),
    Icons.text_snippet_outlined,
  ),
  _ConditionChoice(
    'attachment',
    RuleCondition(kind: RuleConditionKind.attachment),
    Icons.attach_file,
  ),
  _ConditionChoice(
    'to_me',
    RuleCondition(kind: RuleConditionKind.toMe),
    Icons.alternate_email,
  ),
  _ConditionChoice(
    'only_to_me',
    RuleCondition(kind: RuleConditionKind.onlyToMe),
    Icons.person_pin_outlined,
  ),
  _ConditionChoice(
    'larger_than',
    RuleCondition(kind: RuleConditionKind.largerThan),
    Icons.straighten,
  ),
];

IconData _conditionIcon(RuleCondition condition) => _conditionChoices
    .firstWhere(
      (choice) =>
          choice.condition.kind == condition.kind &&
          (condition.kind != RuleConditionKind.text ||
              choice.condition.field == condition.field),
    )
    .icon;

String _conditionLabel(AppLocalizations l10n, RuleCondition condition) =>
    switch (condition.kind) {
      RuleConditionKind.text => ruleFieldLabel(l10n, condition.field),
      RuleConditionKind.attachment => l10n.rulesConditionAttachment,
      RuleConditionKind.toMe => l10n.rulesConditionToMe,
      RuleConditionKind.onlyToMe => l10n.rulesConditionOnlyToMe,
      RuleConditionKind.largerThan => l10n.rulesConditionLargerThan,
    };

IconData _actionIcon(RuleActionKind kind) => switch (kind) {
  RuleActionKind.move => Icons.drive_file_move_outlined,
  RuleActionKind.delete => Icons.delete_outline,
  RuleActionKind.forward => Icons.forward_to_inbox_outlined,
  RuleActionKind.markRead => Icons.mark_email_read_outlined,
  RuleActionKind.flag => Icons.flag_outlined,
};

class _RuleEditor extends StatelessWidget {
  const _RuleEditor({
    super.key,
    required this.rule,
    required this.accounts,
    required this.folders,
    required this.nameController,
    required this.onChanged,
    required this.onDelete,
    required this.onRunNow,
  });

  final MailRule rule;
  final List<RuleAccountOption> accounts;
  final List<RuleFolderOption> folders;
  final TextEditingController nameController;
  final ValueChanged<MailRule Function(MailRule rule)> onChanged;
  final VoidCallback onDelete;
  final VoidCallback onRunNow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const Key('rule-editor'),
            padding: const EdgeInsets.only(right: 6),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      key: const Key('rule-name'),
                      controller: nameController,
                      maxLength: 120,
                      decoration: InputDecoration(
                        labelText: l10n.rulesName,
                        counterText: '',
                      ),
                      onChanged: (value) =>
                          onChanged((current) => current.copyWith(name: value)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String?>(
                      key: const Key('rule-account'),
                      initialValue: rule.accountId,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: l10n.rulesAccount),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(l10n.rulesAllAccounts),
                        ),
                        for (final account in accounts)
                          DropdownMenuItem<String?>(
                            value: account.id,
                            child: Text(
                              account.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (accountId) => onChanged(
                        (current) => current.copyWith(
                          accountId: () => accountId,
                          // Folders belong to one account; a new account
                          // needs a new target.
                          actions: [
                            for (final action in current.actions)
                              action.kind == RuleActionKind.move &&
                                      accountId != current.accountId
                                  ? action.copyWith(mailboxId: '')
                                  : action,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                key: const Key('rule-enabled'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: rule.enabled,
                title: Text(
                  l10n.rulesEnabled,
                  style: const TextStyle(fontSize: 12.5),
                ),
                onChanged: (value) =>
                    onChanged((current) => current.copyWith(enabled: value)),
              ),
              _RuleSection(
                title: l10n.rulesConditions,
                icon: Icons.filter_alt_outlined,
                emptyText: l10n.rulesNoConditions,
                addKey: const Key('rule-add-condition'),
                addLabel: l10n.rulesAddCondition,
                addItems: _conditionMenu(context),
                onAdd: (key) => onChanged(
                  (current) => current.copyWith(
                    conditions: [...current.conditions, _newCondition(key)],
                  ),
                ),
                children: [
                  for (final (index, condition) in rule.conditions.indexed)
                    _ConditionRow(
                      key: ValueKey('condition-$index-${condition.kind}'),
                      keyPrefix: 'rule-condition-$index',
                      condition: condition,
                      onChanged: (updated) => onChanged(
                        (current) => current.copyWith(
                          conditions: [...current.conditions]
                            ..[index] = updated,
                        ),
                      ),
                      onRemove: () => onChanged(
                        (current) => current.copyWith(
                          conditions: [...current.conditions]..removeAt(index),
                        ),
                      ),
                    ),
                ],
              ),
              _RuleSection(
                title: l10n.rulesExceptions,
                icon: Icons.block_outlined,
                emptyText: l10n.rulesNoExceptions,
                addKey: const Key('rule-add-exception'),
                addLabel: l10n.rulesAddException,
                addItems: _conditionMenu(context),
                onAdd: (key) => onChanged(
                  (current) => current.copyWith(
                    exceptions: [...current.exceptions, _newCondition(key)],
                  ),
                ),
                children: [
                  for (final (index, condition) in rule.exceptions.indexed)
                    _ConditionRow(
                      key: ValueKey('exception-$index-${condition.kind}'),
                      keyPrefix: 'rule-exception-$index',
                      condition: condition,
                      onChanged: (updated) => onChanged(
                        (current) => current.copyWith(
                          exceptions: [...current.exceptions]
                            ..[index] = updated,
                        ),
                      ),
                      onRemove: () => onChanged(
                        (current) => current.copyWith(
                          exceptions: [...current.exceptions]..removeAt(index),
                        ),
                      ),
                    ),
                ],
              ),
              _RuleSection(
                title: l10n.rulesActions,
                icon: Icons.bolt_outlined,
                emptyText: l10n.rulesNoActions,
                addKey: const Key('rule-add-action'),
                addLabel: l10n.rulesAddAction,
                addItems: [
                  for (final kind in RuleActionKind.values)
                    if (!rule.actions.any((action) => action.kind == kind))
                      PopupMenuItem(
                        key: Key('rule-add-action-${kind.wire}'),
                        value: kind.wire,
                        child: _MenuLabel(
                          icon: _actionIcon(kind),
                          label: ruleActionLabel(l10n, kind),
                        ),
                      ),
                ],
                onAdd: (wire) => onChanged(
                  (current) => current.copyWith(
                    actions: [
                      ...current.actions,
                      RuleAction(kind: RuleActionKind.fromWire(wire)),
                    ],
                  ),
                ),
                children: [
                  for (final (index, action) in rule.actions.indexed)
                    _ActionRow(
                      key: ValueKey('action-${action.kind}'),
                      keyPrefix: 'rule-action-${action.kind.wire}',
                      action: action,
                      accountId: rule.accountId,
                      folders: folders,
                      onChanged: (updated) => onChanged(
                        (current) => current.copyWith(
                          actions: [...current.actions]..[index] = updated,
                        ),
                      ),
                      onRemove: () => onChanged(
                        (current) => current.copyWith(
                          actions: [...current.actions]..removeAt(index),
                        ),
                      ),
                    ),
                ],
              ),
              CheckboxListTile(
                key: const Key('rule-stop-processing'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: rule.stopProcessing,
                title: Text(
                  l10n.rulesStopProcessing,
                  style: const TextStyle(fontSize: 12.5),
                ),
                onChanged: (value) => onChanged(
                  (current) => current.copyWith(stopProcessing: value ?? false),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Flexible(
              child: TextButton.icon(
                key: const Key('rule-delete'),
                onPressed: onDelete,
                style: TextButton.styleFrom(foregroundColor: palette.danger),
                icon: const Icon(Icons.delete_outline, size: 16),
                label: Text(l10n.rulesDelete, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: OutlinedButton.icon(
                key: const Key('rule-run-now'),
                onPressed: onRunNow,
                icon: const Icon(Icons.play_arrow_outlined, size: 18),
                label: Text(l10n.rulesRunNow, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ],
    );
  }

  List<PopupMenuEntry<String>> _conditionMenu(BuildContext context) {
    final l10n = context.l10n;
    return [
      for (final choice in _conditionChoices)
        PopupMenuItem(
          key: Key('rule-add-condition-${choice.key}'),
          value: choice.key,
          child: _MenuLabel(
            icon: choice.icon,
            label: _conditionLabel(l10n, choice.condition),
          ),
        ),
    ];
  }

  static RuleCondition _newCondition(String key) =>
      _conditionChoices.firstWhere((choice) => choice.key == key).condition;
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13),
        ),
      ),
    ],
  );
}

/// A titled block of rows with an "add" menu.
class _RuleSection extends StatelessWidget {
  const _RuleSection({
    required this.title,
    required this.icon,
    required this.emptyText,
    required this.addKey,
    required this.addLabel,
    required this.addItems,
    required this.onAdd,
    required this.children,
  });

  final String title;
  final IconData icon;
  final String emptyText;
  final Key addKey;
  final String addLabel;
  final List<PopupMenuEntry<String>> addItems;
  final ValueChanged<String> onAdd;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: maicentaPrimaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                key: addKey,
                tooltip: addLabel,
                enabled: addItems.isNotEmpty,
                onSelected: onAdd,
                itemBuilder: (_) => addItems,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add,
                        size: 16,
                        color: addItems.isEmpty
                            ? palette.mutedText
                            : maicentaPrimaryBlue,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        addLabel,
                        style: TextStyle(
                          fontSize: 12,
                          color: addItems.isEmpty
                              ? palette.mutedText
                              : maicentaPrimaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: Motion.of(context, Motion.fast),
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 24),
                        child: Text(
                          emptyText,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.mutedText,
                          ),
                        ),
                      ),
                    ]
                  : children,
            ),
          ),
        ],
      ),
    );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.buttonKey, required this.onPressed});

  final Key buttonKey;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    key: buttonKey,
    tooltip: context.l10n.rulesRemove,
    visualDensity: VisualDensity.compact,
    color: MaicentaPalette.of(context).danger,
    onPressed: onPressed,
    icon: const Icon(Icons.close, size: 17),
  );
}

class _ConditionRow extends StatelessWidget {
  const _ConditionRow({
    super.key,
    required this.keyPrefix,
    required this.condition,
    required this.onChanged,
    required this.onRemove,
  });

  final String keyPrefix;
  final RuleCondition condition;
  final ValueChanged<RuleCondition> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Icon(_conditionIcon(condition), size: 16),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 150,
            child: Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(
                _conditionLabel(l10n, condition),
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ),
          if (condition.kind == RuleConditionKind.text) ...[
            SizedBox(
              width: 140,
              child: DropdownButton<TextMatch>(
                key: Key('$keyPrefix-match'),
                value: condition.matching,
                isExpanded: true,
                isDense: true,
                underline: const SizedBox.shrink(),
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                items: [
                  for (final matching in TextMatch.values)
                    DropdownMenuItem(
                      value: matching,
                      child: Text(textMatchLabel(l10n, matching)),
                    ),
                ],
                onChanged: (matching) =>
                    onChanged(condition.copyWith(matching: matching)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: RuleValuesField(
                fieldKey: Key('$keyPrefix-values'),
                values: condition.values,
                hint: l10n.rulesValuesHint,
                onChanged: (values) =>
                    onChanged(condition.copyWith(values: values)),
              ),
            ),
          ] else if (condition.kind == RuleConditionKind.largerThan) ...[
            SizedBox(
              width: 110,
              child: TextFormField(
                key: Key('$keyPrefix-kilobytes'),
                initialValue: '${condition.kilobytes}',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  isDense: true,
                  suffixText: l10n.rulesKilobytes,
                ),
                onChanged: (value) => onChanged(
                  condition.copyWith(kilobytes: int.tryParse(value) ?? 0),
                ),
              ),
            ),
            const Spacer(),
          ] else
            const Spacer(),
          _RemoveButton(
            buttonKey: Key('$keyPrefix-remove'),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    super.key,
    required this.keyPrefix,
    required this.action,
    required this.accountId,
    required this.folders,
    required this.onChanged,
    required this.onRemove,
  });

  final String keyPrefix;
  final RuleAction action;
  final String? accountId;
  final List<RuleFolderOption> folders;
  final ValueChanged<RuleAction> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final accountFolders = [
      for (final folder in folders)
        if (folder.accountId == accountId) folder,
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Icon(
              _actionIcon(action.kind),
              size: 16,
              color: action.kind == RuleActionKind.delete
                  ? palette.danger
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 170,
            child: Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(
                ruleActionLabel(l10n, action.kind),
                style: TextStyle(
                  fontSize: 12.5,
                  color: action.kind == RuleActionKind.delete
                      ? palette.danger
                      : null,
                ),
              ),
            ),
          ),
          if (action.kind == RuleActionKind.move)
            Expanded(
              child: accountId == null
                  ? Padding(
                      padding: const EdgeInsets.only(top: 9),
                      child: Text(
                        l10n.rulesMoveNeedsAccount,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.mutedText,
                        ),
                      ),
                    )
                  : DropdownButton<String>(
                      key: Key('$keyPrefix-folder'),
                      value:
                          accountFolders.any(
                            (folder) => folder.id == action.mailboxId,
                          )
                          ? action.mailboxId
                          : null,
                      hint: Text(
                        l10n.rulesChooseFolder,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      isExpanded: true,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      items: [
                        for (final folder in accountFolders)
                          DropdownMenuItem(
                            key: Key('$keyPrefix-folder-${folder.id}'),
                            value: folder.id,
                            child: Padding(
                              padding: EdgeInsets.only(
                                left: folder.depth * 14.0,
                              ),
                              child: Text(
                                folder.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (mailboxId) =>
                          onChanged(action.copyWith(mailboxId: mailboxId)),
                    ),
            )
          else if (action.kind == RuleActionKind.forward)
            Expanded(
              child: RuleValuesField(
                fieldKey: Key('$keyPrefix-addresses'),
                values: action.addresses,
                hint: l10n.rulesAddressesHint,
                keyboardType: TextInputType.emailAddress,
                isValid: isPlainAddress,
                onChanged: (addresses) =>
                    onChanged(action.copyWith(addresses: addresses)),
              ),
            )
          else
            const Spacer(),
          _RemoveButton(
            buttonKey: Key('$keyPrefix-remove'),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

/// Values as removable chips plus a field for the next one. Enter or `;`
/// adds the typed value; the typed text counts as a value before that too,
/// so saving never drops it.
class RuleValuesField extends StatefulWidget {
  const RuleValuesField({
    super.key,
    required this.fieldKey,
    required this.values,
    required this.hint,
    required this.onChanged,
    this.keyboardType,
    this.isValid,
  });

  final Key fieldKey;
  final List<String> values;
  final String hint;
  final ValueChanged<List<String>> onChanged;
  final TextInputType? keyboardType;

  /// Marks chips whose value is not valid, such as a malformed address.
  final bool Function(String value)? isValid;

  @override
  State<RuleValuesField> createState() => _RuleValuesFieldState();
}

class _RuleValuesFieldState extends State<RuleValuesField> {
  late final List<String> committed = [
    for (final value in widget.values)
      if (value.trim().isNotEmpty) value.trim(),
  ];
  final controller = TextEditingController();
  final focusNode = FocusNode();

  @override
  void dispose() {
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }

  void emit() {
    final pending = controller.text.trim();
    widget.onChanged([...committed, if (pending.isNotEmpty) pending]);
  }

  void commit() {
    final pending = controller.text.trim();
    if (pending.isEmpty) return;
    setState(() {
      if (!committed.contains(pending)) committed.add(pending);
      controller.clear();
    });
    emit();
  }

  void typed(String text) {
    if (!text.contains(';')) {
      emit();
      return;
    }
    final parts = text.split(';');
    setState(() {
      for (final part in parts.take(parts.length - 1)) {
        final value = part.trim();
        if (value.isNotEmpty && !committed.contains(value)) {
          committed.add(value);
        }
      }
      controller.text = parts.last;
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
    });
    emit();
  }

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final value in committed)
          InputChip(
            label: Text(value, style: const TextStyle(fontSize: 12)),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            side: widget.isValid == null || widget.isValid!(value)
                ? null
                : BorderSide(color: palette.danger),
            deleteButtonTooltipMessage: context.l10n.rulesRemove,
            onDeleted: () {
              setState(() => committed.remove(value));
              emit();
            },
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 160, maxWidth: 320),
          child: IntrinsicWidth(
            child: TextField(
              key: widget.fieldKey,
              controller: controller,
              focusNode: focusNode,
              keyboardType: widget.keyboardType,
              style: const TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: widget.hint,
                hintStyle: TextStyle(fontSize: 12, color: palette.mutedText),
              ),
              onChanged: typed,
              onSubmitted: (_) {
                commit();
                focusNode.requestFocus();
              },
              onTapOutside: (_) => commit(),
            ),
          ),
        ),
      ],
    );
  }
}

/// Lets the user pick a folder, shows how many of its mails the rule
/// matches, and runs it there.
Future<MailRuleRunResult?> showRunRuleDialog(
  BuildContext context, {
  required MailRule rule,
  required List<RuleFolderOption> folders,
  required String? initialFolderId,
  required Future<MailRuleRunResult> Function(String folderId, bool dryRun) run,
}) {
  return showMaicentaDialog<MailRuleRunResult>(
    context: context,
    builder: (_) => _RunRuleDialog(
      rule: rule,
      folders: folders,
      initialFolderId: initialFolderId,
      run: run,
    ),
  );
}

class _RunRuleDialog extends StatefulWidget {
  const _RunRuleDialog({
    required this.rule,
    required this.folders,
    required this.initialFolderId,
    required this.run,
  });

  final MailRule rule;
  final List<RuleFolderOption> folders;
  final String? initialFolderId;
  final Future<MailRuleRunResult> Function(String folderId, bool dryRun) run;

  @override
  State<_RunRuleDialog> createState() => _RunRuleDialogState();
}

class _RunRuleDialogState extends State<_RunRuleDialog> {
  late String? folderId = widget.initialFolderId;
  MailRuleRunResult? preview;
  Object? error;
  bool busy = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    if (folderId != null) count();
  }

  Future<void> count() async {
    final id = folderId;
    if (id == null) return;
    final current = ++generation;
    setState(() {
      preview = null;
      error = null;
    });
    try {
      final result = await widget.run(id, true);
      if (!mounted || current != generation) return;
      setState(() => preview = result);
    } on Object catch (caught) {
      if (!mounted || current != generation) return;
      setState(() => error = caught);
    }
  }

  Future<void> apply() async {
    final id = folderId;
    if (id == null) return;
    setState(() => busy = true);
    try {
      final result = await widget.run(id, false);
      if (mounted) closeDialog(context, result);
    } on Object catch (caught) {
      if (mounted) {
        setState(() {
          busy = false;
          error = caught;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final forwards = widget.rule.actions.any(
      (action) => action.kind == RuleActionKind.forward,
    );
    final matches = preview?.matched ?? 0;
    return AlertDialog(
      title: Text(l10n.rulesRunTitle(widget.rule.name)),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.rulesRunIntro,
              style: TextStyle(fontSize: 12, color: palette.mutedText),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('rule-run-folder'),
              initialValue: folderId,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.rulesRunFolder),
              items: [
                for (final folder in widget.folders)
                  DropdownMenuItem(
                    value: folder.id,
                    child: Padding(
                      padding: EdgeInsets.only(left: folder.depth * 14.0),
                      child: Text(
                        folder.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (id) {
                      setState(() => folderId = id);
                      count();
                    },
            ),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              layoutBuilder: Motion.switcherLayout,
              duration: Motion.of(context, Motion.fast),
              child: error != null
                  ? Text(
                      l10n.rulesRunFailed('$error'),
                      key: const ValueKey('error'),
                      style: TextStyle(color: palette.danger, fontSize: 12.5),
                    )
                  : preview == null
                  ? Row(
                      key: const ValueKey('counting'),
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          l10n.rulesRunCounting,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ],
                    )
                  : Column(
                      key: ValueKey('matches-$matches'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.rulesRunMatches(matches),
                          key: const Key('rule-run-matches'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (forwards && matches > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              l10n.rulesRunForwardWarning,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.danger,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => closeDialog(context),
          child: Text(l10n.workspaceCancel),
        ),
        FilledButton.icon(
          key: const Key('rule-run-apply'),
          onPressed: busy || matches == 0 ? null : apply,
          icon: busy
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.play_arrow, size: 18),
          label: Text(l10n.rulesRunApply),
        ),
      ],
    );
  }
}
