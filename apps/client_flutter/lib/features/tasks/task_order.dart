import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../workspace/german_dates.dart';
import '../workspace/workspace_items.dart';

/// What the task list is divided by.
enum TaskGrouping {
  due(Icons.event_outlined),
  topic(Icons.label_outline),
  priority(Icons.flag_outlined),
  status(Icons.timelapse_outlined),
  none(Icons.view_headline);

  const TaskGrouping(this.icon);

  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    TaskGrouping.due => l10n.tasksByDue,
    TaskGrouping.topic => l10n.tasksByTopic,
    TaskGrouping.priority => l10n.taskPriority,
    TaskGrouping.status => l10n.taskStatus,
    TaskGrouping.none => l10n.tasksGroupByNothing,
  };
}

/// What tasks are sorted by within their group.
enum TaskSort {
  due(Icons.event_outlined),
  priority(Icons.flag_outlined),
  title(Icons.sort_by_alpha),
  start(Icons.play_arrow_outlined);

  const TaskSort(this.icon);

  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    TaskSort.due => l10n.tasksByDue,
    TaskSort.priority => l10n.taskPriority,
    TaskSort.title => l10n.taskSubject,
    TaskSort.start => l10n.tasksByStart,
  };
}

/// How the task list is divided and sorted.
@immutable
class TaskOrder {
  const TaskOrder({
    this.grouping = TaskGrouping.due,
    this.sort = TaskSort.due,
    this.reversed = false,
  });

  final TaskGrouping grouping;
  final TaskSort sort;

  /// Latest, least important or last letter first.
  final bool reversed;

  TaskOrder copyWith({
    TaskGrouping? grouping,
    TaskSort? sort,
    bool? reversed,
  }) => TaskOrder(
    grouping: grouping ?? this.grouping,
    sort: sort ?? this.sort,
    reversed: reversed ?? this.reversed,
  );

  /// Compares by [sort]; tasks without the date come last either way.
  int compare(LocalTaskItem a, LocalTaskItem b) {
    int dates(DateTime? a, DateTime? b, {required bool reversed}) {
      if (a == null || b == null) {
        return (a == null ? 1 : 0) - (b == null ? 1 : 0);
      }
      return reversed ? b.compareTo(a) : a.compareTo(b);
    }

    int titles() => a.title.toLowerCase().compareTo(b.title.toLowerCase());
    final direction = reversed ? -1 : 1;
    final first = switch (sort) {
      TaskSort.due => dates(a.dueAt, b.dueAt, reversed: reversed),
      TaskSort.start => dates(a.startsAt, b.startsAt, reversed: reversed),
      TaskSort.priority => direction * (_rank(a.priority) - _rank(b.priority)),
      TaskSort.title => direction * titles(),
    };
    if (first != 0) return first;
    final due = dates(a.dueAt, b.dueAt, reversed: false);
    if (due != 0) return due;
    final title = titles();
    return title != 0 ? title : a.id.compareTo(b.id);
  }

  /// [tasks] in the sections the list shows, each sorted. Completed tasks
  /// form the last section unless [onlyCompleted] tasks are shown or the
  /// status divides them anyway. A task appears under each of its topics.
  List<TaskSection> sections(
    Iterable<LocalTaskItem> tasks, {
    required DateTime today,
    required AppLocalizations l10n,
    bool onlyCompleted = false,
  }) {
    final sections = <String, TaskSection>{};
    void add(TaskSection section, LocalTaskItem task) =>
        sections.putIfAbsent(section.id, () => section).tasks.add(task);

    for (final task in tasks) {
      final apart =
          task.done &&
          grouping != TaskGrouping.status &&
          (grouping == TaskGrouping.due || !onlyCompleted);
      if (apart) {
        add(
          TaskSection('completed', l10n.tasksGroupCompleted, order: '9'),
          task,
        );
        continue;
      }
      switch (grouping) {
        case TaskGrouping.due:
          add(_dueSection(task.dueAt, today, l10n), task);
        case TaskGrouping.topic:
          if (task.categories.isEmpty) {
            add(
              TaskSection('topic-none', l10n.tasksTopicNone, order: '8'),
              task,
            );
          }
          for (final name in task.categories) {
            final key = name.toLowerCase();
            add(
              TaskSection('topic:$key', name, order: '1$key', topic: name),
              task,
            );
          }
        case TaskGrouping.priority:
          add(
            TaskSection(
              'priority-${task.priority.name}',
              l10n.tasksGroupPriority(task.priority.label),
              order: '${_rank(task.priority)}',
            ),
            task,
          );
        case TaskGrouping.status:
          add(
            TaskSection(
              'status-${task.status.name}',
              task.status.label,
              order: '${task.status.index}',
            ),
            task,
          );
        case TaskGrouping.none:
          add(TaskSection('all', l10n.tasksFilterAll, order: '1'), task);
      }
    }
    final ordered = sections.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    for (final section in ordered) {
      section.tasks.sort(compare);
    }
    return ordered;
  }

  static int _rank(TaskPriority priority) => switch (priority) {
    TaskPriority.high => 0,
    TaskPriority.normal => 1,
    TaskPriority.low => 2,
  };

  static TaskSection _dueSection(
    DateTime? due,
    DateTime today,
    AppLocalizations l10n,
  ) {
    if (due == null) {
      return TaskSection('undated', l10n.tasksGroupUndated, order: '6');
    }
    final day = dateOnly(due);
    if (day.isBefore(today)) {
      return TaskSection(
        'overdue',
        l10n.tasksGroupOverdue,
        order: '1',
        urgent: true,
      );
    }
    if (day == today) {
      return TaskSection('today', l10n.tasksGroupToday, order: '2');
    }
    if (day == addDays(today, 1)) {
      return TaskSection('tomorrow', l10n.tasksGroupTomorrow, order: '3');
    }
    if (day.isBefore(addDays(startOfWeek(today), 7))) {
      return TaskSection('this-week', l10n.tasksGroupThisWeek, order: '4');
    }
    return TaskSection('later', l10n.tasksGroupLater, order: '5');
  }
}

/// A heading of the task list and the tasks under it.
class TaskSection {
  TaskSection(
    this.id,
    this.label, {
    required this.order,
    this.topic,
    this.urgent = false,
  });

  final String id;
  final String label;

  /// Sections appear in the order of this text.
  final String order;

  /// The topic of the section, when it is one.
  final String? topic;
  final bool urgent;
  final List<LocalTaskItem> tasks = [];
}
