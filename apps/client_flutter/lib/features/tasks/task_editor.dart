import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../workspace/linked_text_field.dart';
import '../calendar/event_editor.dart' show EditorAction;
import '../workspace/german_dates.dart';
import '../workspace/workspace_items.dart';
import '../workspace/floating_windows.dart';
import '../workspace/motion.dart';

class TaskEditorResult {
  const TaskEditorResult(this.action, this.task);

  final EditorAction action;
  final LocalTaskItem task;
}

/// Opens the task window for a new or existing task.
Future<TaskEditorResult?> showTaskEditor(
  BuildContext context, {
  LocalTaskItem? task,
  String initialTitle = '',
  List<WorkspaceCollection> lists = const [],
}) {
  Widget editor(BuildContext _) =>
      _TaskEditor(task: task, initialTitle: initialTitle, lists: lists);
  return showFloatingWindow<TaskEditorResult>(
    context,
    id: task == null ? null : 'task:${task.id}',
    title: task?.title ?? context.l10n.taskNewTitle,
    icon: Icons.check_box_outlined,
    size: const Size(660, 620),
    builder: editor,
    fallback: () => showMaicentaDialog<TaskEditorResult>(
      context: context,
      barrierDismissible: false,
      builder: editor,
    ),
  );
}

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({
    required this.task,
    required this.initialTitle,
    required this.lists,
  });

  final LocalTaskItem? task;
  final String initialTitle;

  /// Synchronized task lists the task may be stored in besides the local one.
  final List<WorkspaceCollection> lists;

  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController title;
  late final TextEditingController description;
  late final TextEditingController startDate;
  late final TextEditingController dueDate;
  late final TextEditingController reminderDate;
  late final TextEditingController reminderTime;
  late TaskStatus status;
  late TaskPriority priority;
  late bool reminderEnabled;
  String? rangeError;
  String? collectionId;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    collectionId = task?.collectionId;
    if (collectionId != null &&
        !widget.lists.any((list) => list.id == collectionId)) {
      collectionId = null;
    }
    title = TextEditingController(text: task?.title ?? widget.initialTitle);
    description = TextEditingController(text: task?.description ?? '');
    startDate = TextEditingController(
      text: task?.startsAt == null ? '' : formatDate(task!.startsAt!),
    );
    dueDate = TextEditingController(
      text: task?.dueAt == null ? '' : formatDate(task!.dueAt!),
    );
    final reminder = task?.reminderAt;
    reminderEnabled = reminder != null;
    reminderDate = TextEditingController(
      text: reminder == null ? '' : formatDate(reminder),
    );
    reminderTime = TextEditingController(
      text: reminder == null ? '' : formatClock(reminder),
    );
    status = task?.status ?? TaskStatus.notStarted;
    priority = task?.priority ?? TaskPriority.normal;
  }

  @override
  void dispose() {
    for (final controller in [
      title,
      description,
      startDate,
      dueDate,
      reminderDate,
      reminderTime,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void toggleReminder(bool enabled) {
    setState(() {
      reminderEnabled = enabled;
      if (enabled && reminderDate.text.trim().isEmpty) {
        final due = parseGermanDate(dueDate.text);
        final seed = due ?? addDays(dateOnly(DateTime.now()), 1);
        reminderDate.text = formatDate(seed);
        reminderTime.text = '09:00';
      }
    });
  }

  void save() {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final start = parseGermanDate(startDate.text);
    final due = parseGermanDate(dueDate.text);
    if (start != null && due != null && due.isBefore(start)) {
      setState(() => rangeError = context.l10n.taskRangeError);
      return;
    }
    DateTime? reminderAt;
    if (reminderEnabled) {
      final day = parseGermanDate(reminderDate.text);
      final clock = parseClock(reminderTime.text);
      if (day == null || clock == null) return;
      reminderAt = combine(day, clock);
    }
    final original = widget.task;
    final now = DateTime.now();
    final completed = status == TaskStatus.completed;
    final task = LocalTaskItem(
      id: original?.id ?? 'local.task.${now.microsecondsSinceEpoch}',
      title: title.text.trim(),
      description: description.text.trim().isEmpty
          ? null
          : description.text.trim(),
      startsAt: start,
      dueAt: due,
      status: status,
      priority: priority,
      reminderAt: reminderAt,
      reminderDismissed: original != null && original.reminderAt == reminderAt
          ? original.reminderDismissed
          : false,
      completedAt: completed ? (original?.completedAt ?? now) : null,
      collectionId: collectionId,
    );
    closeFloatingWindow(context, TaskEditorResult(EditorAction.save, task));
  }

  Future<void> delete() async {
    final task = widget.task;
    if (task == null) return;
    final confirmed = await showMaicentaDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.taskDeleteTitle),
        content: Text(dialogContext.l10n.taskDeleteContent(task.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.l10n.taskCancel),
          ),
          FilledButton(
            key: const Key('task-delete-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.l10n.taskDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    closeFloatingWindow(context, TaskEditorResult(EditorAction.delete, task));
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.task != null;
    final l10n = context.l10n;
    return EditorDialog(
      title: editing ? l10n.taskEditTitle : l10n.taskNewTitle,
      icon: Icons.check_box_outlined,
      leading: [
        if (editing)
          TextButton.icon(
            key: const Key('task-editor-delete'),
            onPressed: delete,
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(l10n.taskDelete),
          ),
      ],
      actions: [
        TextButton(
          onPressed: () => closeFloatingWindow<void>(context),
          child: Text(l10n.taskCancel),
        ),
        FilledButton(
          key: const Key('task-save'),
          onPressed: save,
          child: Text(l10n.taskSave),
        ),
      ],
      children: [
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('task-title'),
                controller: title,
                autofocus: !editing,
                decoration: InputDecoration(labelText: l10n.taskSubject),
                textInputAction: TextInputAction.next,
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? l10n.taskSubjectRequired
                    : null,
              ),
              if (widget.lists.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  key: const Key('task-list'),
                  isExpanded: true,
                  initialValue: collectionId,
                  decoration: InputDecoration(
                    labelText: l10n.taskList,
                    prefixIcon: const Icon(Icons.list_alt_outlined, size: 18),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(l10n.taskListLocal),
                    ),
                    for (final list in widget.lists)
                      DropdownMenuItem<String?>(
                        value: list.id,
                        child: Text(list.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (value) => setState(() => collectionId = value),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DateField(
                      fieldKey: const Key('task-start-date'),
                      controller: startDate,
                      label: l10n.taskStartsOn,
                      onChanged: () => setState(() => rangeError = null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DateField(
                      fieldKey: const Key('task-due-date'),
                      controller: dueDate,
                      label: l10n.taskDueOn,
                      onChanged: () => setState(() => rangeError = null),
                    ),
                  ),
                ],
              ),
              if (rangeError case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error,
                    key: const Key('task-range-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<TaskStatus>(
                      isExpanded: true,
                      key: const Key('task-status'),
                      initialValue: status,
                      decoration: InputDecoration(labelText: l10n.taskStatus),
                      items: [
                        for (final value in TaskStatus.values)
                          DropdownMenuItem(
                            value: value,
                            child: Text(value.label),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => status = value ?? status),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<TaskPriority>(
                      isExpanded: true,
                      key: const Key('task-priority'),
                      initialValue: priority,
                      decoration: InputDecoration(labelText: l10n.taskPriority),
                      items: [
                        for (final value in TaskPriority.values)
                          DropdownMenuItem(
                            value: value,
                            child: Text(value.label),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => priority = value ?? priority),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                key: const Key('task-reminder-enabled'),
                value: reminderEnabled,
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                secondary: const Icon(Icons.notifications_outlined, size: 18),
                title: Text(l10n.taskReminder),
                onChanged: (value) => toggleReminder(value ?? false),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: DateField(
                      fieldKey: const Key('task-reminder-date'),
                      controller: reminderDate,
                      label: l10n.taskReminderOn,
                      enabled: reminderEnabled,
                      required: reminderEnabled,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TimeField(
                      fieldKey: const Key('task-reminder-time'),
                      controller: reminderTime,
                      label: l10n.taskReminderTime,
                      enabled: reminderEnabled,
                      required: reminderEnabled,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinkedTextField(
                fieldKey: const ValueKey('task-description'),
                controller: description,
                labelText: l10n.taskNotes,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
