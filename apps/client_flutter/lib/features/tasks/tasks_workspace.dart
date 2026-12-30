import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../workspace/double_click.dart';
import '../workspace/german_dates.dart';
import '../workspace/motion.dart';
import '../workspace/workspace_items.dart';
import 'task_order.dart';
import 'task_topics.dart';

/// Lists offered in the task navigation pane.
enum TaskListFilter {
  all(Icons.checklist_outlined),
  today(Icons.today_outlined),
  overdue(Icons.warning_amber_outlined),
  upcoming(Icons.date_range_outlined),
  completed(Icons.task_alt_outlined);

  const TaskListFilter(this.icon);

  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    TaskListFilter.all => l10n.tasksFilterAll,
    TaskListFilter.today => l10n.tasksFilterToday,
    TaskListFilter.overdue => l10n.tasksFilterOverdue,
    TaskListFilter.upcoming => l10n.tasksFilterUpcoming,
    TaskListFilter.completed => l10n.tasksFilterCompleted,
  };

  bool accepts(LocalTaskItem task, DateTime today) {
    final due = task.dueAt == null ? null : dateOnly(task.dueAt!);
    switch (this) {
      case TaskListFilter.all:
        return true;
      case TaskListFilter.completed:
        return task.done;
      case TaskListFilter.today:
        return !task.done && due != null && !due.isAfter(today);
      case TaskListFilter.overdue:
        return !task.done && due != null && due.isBefore(today);
      case TaskListFilter.upcoming:
        return !task.done &&
            due != null &&
            !due.isBefore(today) &&
            !due.isAfter(addDays(today, 7));
    }
  }
}

/// Navigation entries for the task module's left pane.
class TaskFilterList extends StatelessWidget {
  const TaskFilterList({
    super.key,
    required this.tasks,
    required this.selected,
    required this.onSelected,
    this.today,
  });

  final List<LocalTaskItem> tasks;
  final TaskListFilter selected;
  final ValueChanged<TaskListFilter> onSelected;
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final now = dateOnly(today ?? DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final filter in TaskListFilter.values)
          InkWell(
            key: Key('task-filter-${filter.name}'),
            onTap: () => onSelected(filter),
            child: Container(
              height: 29,
              padding: const EdgeInsets.symmetric(horizontal: 17),
              color: filter == selected ? palette.selected : null,
              child: Row(
                children: [
                  Icon(
                    filter.icon,
                    size: 16,
                    color: filter == selected
                        ? maicentaPrimaryBlue
                        : palette.mutedText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      filter.label(context.l10n),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: filter == selected
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  Text(
                    '${tasks.where((task) => filter.accepts(task, now)).length}',
                    style: TextStyle(fontSize: 11, color: palette.mutedText),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Task list with quick entry on the left, details of the selected task on
/// the right.
class TasksWorkspace extends StatefulWidget {
  const TasksWorkspace({
    super.key,
    required this.tasks,
    required this.filter,
    required this.selectedId,
    required this.onSelected,
    required this.onToggle,
    required this.onOpen,
    required this.onDelete,
    required this.onQuickAdd,
    this.topic,
    this.onTopic,
    this.order = const TaskOrder(),
    this.onOrderChanged,
    this.today,
  });

  final List<LocalTaskItem> tasks;
  final TaskListFilter filter;
  final String? selectedId;
  final ValueChanged<LocalTaskItem> onSelected;
  final ValueChanged<LocalTaskItem> onToggle;
  final ValueChanged<LocalTaskItem> onOpen;
  final ValueChanged<LocalTaskItem> onDelete;
  final ValueChanged<String> onQuickAdd;

  /// Shows only tasks of this topic, when set.
  final TaskTopicFilter? topic;
  final ValueChanged<TaskTopicFilter?>? onTopic;
  final TaskOrder order;
  final ValueChanged<TaskOrder>? onOrderChanged;
  final DateTime? today;

  @override
  State<TasksWorkspace> createState() => _TasksWorkspaceState();
}

class _TasksWorkspaceState extends State<TasksWorkspace> {
  final quickAdd = TextEditingController();

  @override
  void dispose() {
    quickAdd.dispose();
    super.dispose();
  }

  void submitQuickAdd() {
    final title = quickAdd.text.trim();
    if (title.isEmpty) return;
    quickAdd.clear();
    widget.onQuickAdd(title);
  }

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final today = dateOnly(widget.today ?? DateTime.now());
    final l10n = context.l10n;
    final topic = widget.topic;
    final ofTopic = topic == null
        ? widget.tasks
        : widget.tasks.where(topic.accepts).toList(growable: false);
    final sections = widget.order.sections(
      ofTopic.where((task) => widget.filter.accepts(task, today)),
      today: today,
      l10n: l10n,
      onlyCompleted: widget.filter == TaskListFilter.completed,
    );
    final selected = widget.selectedId == null
        ? null
        : widget.tasks.cast<LocalTaskItem?>().firstWhere(
            (task) => task!.id == widget.selectedId,
            orElse: () => null,
          );
    final openCount = ofTopic.where((task) => !task.done).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: palette.pane,
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.filter.label(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (topic != null) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: InputChip(
                          key: const Key('task-topic-active'),
                          visualDensity: VisualDensity.compact,
                          avatar: switch (topic.name) {
                            final name? => TopicDot(name: name),
                            null => const Icon(
                              Icons.label_off_outlined,
                              size: 14,
                            ),
                          },
                          label: Text(
                            topic.label(l10n),
                            overflow: TextOverflow.ellipsis,
                          ),
                          deleteButtonTooltipMessage: l10n.tasksTopicShowAll,
                          onDeleted: widget.onTopic == null
                              ? null
                              : () => widget.onTopic!(null),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                context.l10n.tasksOpenCount(openCount),
                style: TextStyle(color: palette.mutedText, fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: TextField(
                        key: const Key('task-quick-add'),
                        controller: quickAdd,
                        decoration: InputDecoration(
                          hintText: context.l10n.tasksQuickAddHint,
                          prefixIcon: const Icon(Icons.add, size: 18),
                          suffixIcon: IconButton(
                            key: const Key('task-quick-add-submit'),
                            tooltip: context.l10n.tasksQuickAddTooltip,
                            icon: const Icon(Icons.keyboard_return, size: 18),
                            onPressed: submitQuickAdd,
                          ),
                        ),
                        onSubmitted: (_) => submitQuickAdd(),
                      ),
                    ),
                    if (widget.onOrderChanged case final onChanged?)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: TaskOrderBar(
                          order: widget.order,
                          onChanged: onChanged,
                        ),
                      ),
                    Expanded(
                      child: sections.isEmpty
                          ? Center(
                              child: Text(
                                context.l10n.tasksEmptyList,
                                style: TextStyle(color: palette.mutedText),
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              children: [
                                for (final section in sections) ...[
                                  _SectionHeading(section: section),
                                  for (final task in section.tasks)
                                    TaskRow(
                                      // A task is listed under each of its
                                      // topics.
                                      key: ValueKey((section.id, task.id)),
                                      task: task,
                                      selected: task.id == widget.selectedId,
                                      onTap: () => widget.onSelected(task),
                                      onDoubleTap: () => widget.onOpen(task),
                                      onToggle: () => widget.onToggle(task),
                                    ),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                flex: 4,
                child: selected == null
                    ? Center(
                        child: Text(
                          context.l10n.tasksNoneSelected,
                          style: TextStyle(color: palette.mutedText),
                        ),
                      )
                    : TaskDetails(
                        task: selected,
                        onEdit: () => widget.onOpen(selected),
                        onToggle: () => widget.onToggle(selected),
                        onDelete: () => widget.onDelete(selected),
                        onTopic: switch (widget.onTopic) {
                          final onTopic? => (name) => onTopic(
                            TaskTopicFilter(name),
                          ),
                          null => null,
                        },
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.section});

  final TaskSection section;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 12, 2, 4),
    child: Row(
      children: [
        if (section.topic case final topic?) ...[
          TopicDot(name: topic),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            context.l10n.tasksGroupHeading(section.label, section.tasks.length),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: section.urgent
                  ? Theme.of(context).colorScheme.error
                  : MaicentaPalette.of(context).mutedText,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Chooses how the task list is divided and sorted.
class TaskOrderBar extends StatelessWidget {
  const TaskOrderBar({super.key, required this.order, required this.onChanged});

  final TaskOrder order;
  final ValueChanged<TaskOrder> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        Flexible(
          child: _menu(
            context,
            name: 'group',
            tooltip: l10n.tasksGroupMenu,
            icon: Icons.splitscreen_outlined,
            text: l10n.tasksGroupedBy(order.grouping.label(l10n)),
            values: TaskGrouping.values,
            selected: order.grouping,
            describe: (value) => (value.icon, value.label(l10n)),
            onSelected: (value) => onChanged(order.copyWith(grouping: value)),
          ),
        ),
        Flexible(
          child: _menu(
            context,
            name: 'sort',
            tooltip: l10n.tasksSortMenu,
            icon: Icons.sort,
            text: l10n.tasksSortedBy(order.sort.label(l10n)),
            values: TaskSort.values,
            selected: order.sort,
            describe: (value) => (value.icon, value.label(l10n)),
            onSelected: (value) => onChanged(order.copyWith(sort: value)),
          ),
        ),
        IconButton(
          key: const Key('task-sort-direction'),
          visualDensity: VisualDensity.compact,
          tooltip: order.reversed
              ? l10n.tasksSortForward
              : l10n.tasksSortBackward,
          icon: AnimatedRotation(
            turns: order.reversed ? 0.5 : 0,
            duration: Motion.of(context, Motion.medium),
            child: const Icon(Icons.arrow_downward, size: 15),
          ),
          onPressed: () => onChanged(order.copyWith(reversed: !order.reversed)),
        ),
      ],
    );
  }

  Widget _menu<T extends Enum>(
    BuildContext context, {
    required String name,
    required String tooltip,
    required IconData icon,
    required String text,
    required List<T> values,
    required T selected,
    required (IconData, String) Function(T value) describe,
    required ValueChanged<T> onSelected,
  }) {
    final muted = MaicentaPalette.of(context).mutedText;
    return PopupMenuButton<T>(
      key: Key('task-$name'),
      tooltip: tooltip,
      initialValue: selected,
      onSelected: onSelected,
      borderRadius: BorderRadius.circular(4),
      itemBuilder: (_) => [
        for (final value in values)
          CheckedPopupMenuItem(
            key: Key('task-$name-${value.name}'),
            value: value,
            checked: value == selected,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(describe(value).$1, size: 16, color: muted),
                const SizedBox(width: 8),
                Text(describe(value).$2),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: muted),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 16, color: muted),
          ],
        ),
      ),
    );
  }
}

class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.selected,
    required this.onTap,
    required this.onDoubleTap,
    required this.onToggle,
  });

  final LocalTaskItem task;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final error = Theme.of(context).colorScheme.error;
    return DoubleClickInkWell(
      key: Key('task-row-${task.id}'),
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.selected : palette.pane,
          border: Border.all(
            color: selected ? maicentaPrimaryBlue : palette.border,
          ),
        ),
        child: Row(
          children: [
            Checkbox(
              key: Key('task-check-${task.id}'),
              value: task.done,
              visualDensity: VisualDensity.compact,
              onChanged: (_) => onToggle(),
            ),
            const SizedBox(width: 4),
            if (task.priority == TaskPriority.high)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(Icons.priority_high, size: 16, color: error),
              )
            else if (task.priority == TaskPriority.low)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(
                  Icons.arrow_downward,
                  size: 14,
                  color: palette.mutedText,
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      decoration: task.done ? TextDecoration.lineThrough : null,
                      color: task.done ? palette.mutedText : null,
                    ),
                  ),
                  if (task.status != TaskStatus.notStarted &&
                      task.status != TaskStatus.completed)
                    Text(
                      task.status.label,
                      style: TextStyle(fontSize: 10, color: palette.mutedText),
                    ),
                  if (task.categories.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 3,
                        children: [
                          for (final name in task.categories)
                            TopicChip(name: name),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (task.reminderAt != null && !task.done)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  Icons.notifications_outlined,
                  size: 14,
                  color: palette.mutedText,
                ),
              ),
            Text(
              task.due,
              style: TextStyle(
                fontSize: 11,
                color: task.overdue ? error : palette.mutedText,
                fontWeight: task.overdue ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TaskDetails extends StatelessWidget {
  const TaskDetails({
    super.key,
    required this.task,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
    this.onTopic,
  });

  final LocalTaskItem task;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  /// Shows the tasks of a topic.
  final ValueChanged<String>? onTopic;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final l10n = context.l10n;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            task.title,
            key: const Key('task-detail-title'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              decoration: task.done ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                key: const Key('task-toggle'),
                onPressed: onToggle,
                icon: Icon(task.done ? Icons.replay : Icons.check, size: 18),
                label: Text(task.done ? l10n.taskReopen : l10n.taskMarkDone),
              ),
              OutlinedButton.icon(
                key: const Key('task-edit'),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(l10n.taskEdit),
              ),
              OutlinedButton.icon(
                key: const Key('task-delete'),
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(l10n.taskDelete),
              ),
            ],
          ),
          if (task.categories.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in task.categories)
                  TopicChip(
                    key: Key('task-detail-topic-${name.toLowerCase()}'),
                    name: name,
                    onTap: onTopic == null ? null : () => onTopic!(name),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          _DetailLine(
            icon: Icons.flag_outlined,
            label: l10n.taskStatus,
            value: task.status.label,
          ),
          _DetailLine(
            icon: Icons.low_priority,
            label: l10n.taskPriority,
            value: task.priority.label,
          ),
          if (task.startsAt case final start?)
            _DetailLine(
              icon: Icons.play_arrow_outlined,
              label: l10n.taskStartsOn,
              value: formatLongDate(start),
            ),
          _DetailLine(
            icon: Icons.event_outlined,
            label: l10n.taskDueOn,
            value: task.dueAt == null
                ? l10n.taskNoDate
                : task.overdue
                ? l10n.taskDueOverdue(formatLongDate(task.dueAt!))
                : formatLongDate(task.dueAt!),
            highlight: task.overdue,
          ),
          _DetailLine(
            icon: Icons.notifications_outlined,
            label: l10n.taskReminder,
            value: task.reminderAt == null
                ? l10n.taskReminderNone
                : task.reminderDismissed
                ? l10n.taskReminderDismissed(formatDateTime(task.reminderAt!))
                : formatDateTime(task.reminderAt!),
          ),
          if (task.completedAt case final completed?)
            _DetailLine(
              icon: Icons.task_alt_outlined,
              label: l10n.taskCompletedOn,
              value: formatDateTime(completed),
            ),
          const SizedBox(height: 16),
          Text(
            l10n.taskNotesHeading,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: palette.mutedText,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            task.description?.isNotEmpty == true
                ? task.description!
                : l10n.taskNoNotes,
            style: TextStyle(
              color: task.description?.isNotEmpty == true
                  ? null
                  : palette.mutedText,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: palette.mutedText),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: palette.mutedText),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(
                fontSize: 12,
                color: highlight ? Theme.of(context).colorScheme.error : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
