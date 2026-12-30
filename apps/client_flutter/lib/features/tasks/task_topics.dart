import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../workspace/motion.dart';
import '../workspace/spaces.dart';
import '../workspace/workspace_items.dart';

/// Whether two topics are the same: servers and people differ in case.
bool sameTopic(String a, String b) => a.toLowerCase() == b.toLowerCase();

/// The topics [tasks] are filed under, in alphabetical order.
List<String> topicsOf(Iterable<LocalTaskItem> tasks) {
  final names = <String, String>{};
  for (final task in tasks) {
    for (final name in task.categories) {
      names.putIfAbsent(name.toLowerCase(), () => name);
    }
  }
  final keys = names.keys.toList()..sort();
  return [for (final key in keys) names[key]!];
}

/// The color of a topic. It follows from the name, so a topic looks the same
/// on every device without its color being stored.
Color topicColor(String name) {
  var hash = 0;
  for (final unit in name.toLowerCase().codeUnits) {
    hash = (hash * 31 + unit) & 0x3fffffff;
  }
  return spaceColor(hash);
}

/// Shows only the tasks of one topic, or only those without any.
@immutable
class TaskTopicFilter {
  const TaskTopicFilter(String this.name);
  const TaskTopicFilter.none() : name = null;

  /// The topic; `null` for tasks without one.
  final String? name;

  bool accepts(LocalTaskItem task) => switch (name) {
    null => task.categories.isEmpty,
    final name => task.categories.any((topic) => sameTopic(topic, name)),
  };

  String label(AppLocalizations l10n) => name ?? l10n.tasksTopicNone;

  @override
  bool operator ==(Object other) =>
      other is TaskTopicFilter &&
      other.name?.toLowerCase() == name?.toLowerCase();

  @override
  int get hashCode => name?.toLowerCase().hashCode ?? 0;
}

/// The topics in the task module's left pane. Choosing the selected one
/// again shows every topic.
class TaskTopicList extends StatelessWidget {
  const TaskTopicList({
    super.key,
    required this.tasks,
    required this.selected,
    required this.onSelected,
  });

  final List<LocalTaskItem> tasks;
  final TaskTopicFilter? selected;
  final ValueChanged<TaskTopicFilter?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final topics = topicsOf(tasks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 16, 10, 2),
          child: Text(
            l10n.tasksTopics,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: palette.mutedText,
            ),
          ),
        ),
        if (topics.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 4, 12, 4),
            child: Text(
              l10n.tasksTopicsEmpty,
              style: TextStyle(fontSize: 11, color: palette.mutedText),
            ),
          )
        else ...[
          for (final name in topics) _row(context, TaskTopicFilter(name)),
          _row(context, const TaskTopicFilter.none()),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, TaskTopicFilter topic) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final active = topic == selected;
    final name = topic.name;
    final open = tasks
        .where((task) => !task.done && topic.accepts(task))
        .length;
    return Tooltip(
      message: active
          ? l10n.tasksTopicShowAll
          : l10n.tasksTopicTooltip(topic.label(l10n), open),
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        key: Key(
          name == null ? 'task-topic-none' : 'task-topic-${name.toLowerCase()}',
        ),
        onTap: () => onSelected(active ? null : topic),
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.fast),
          height: 29,
          padding: const EdgeInsets.symmetric(horizontal: 17),
          color: active
              ? palette.selected
              : palette.selected.withValues(alpha: 0),
          child: Row(
            children: [
              SizedBox(
                width: 16,
                child: Center(
                  child: name == null
                      ? Icon(
                          Icons.label_off_outlined,
                          size: 14,
                          color: palette.mutedText,
                        )
                      : TopicDot(name: name, size: active ? 12 : 10),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  topic.label(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$open',
                style: TextStyle(fontSize: 11, color: palette.mutedText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TopicDot extends StatelessWidget {
  const TopicDot({super.key, required this.name, this.size = 8});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Motion.of(context, Motion.fast),
    width: size,
    height: size,
    decoration: BoxDecoration(color: topicColor(name), shape: BoxShape.circle),
  );
}

/// A topic as a small label in its color.
class TopicChip extends StatelessWidget {
  const TopicChip({super.key, required this.name, this.onTap});

  final String name;

  /// Shows the tasks of the topic, when given.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = topicColor(name);
    final radius = BorderRadius.circular(9);
    final onTap = this.onTap;
    final label = Container(
      constraints: const BoxConstraints(maxWidth: 180),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
        borderRadius: radius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TopicDot(name: name, size: 6),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return label;
    return Tooltip(
      message: context.l10n.tasksTopicFilterBy(name),
      child: InkWell(onTap: onTap, borderRadius: radius, child: label),
    );
  }
}

/// Edits the topics of a task: chips for the chosen ones, a field for new
/// ones and the topics of other tasks to pick from.
class TopicInput extends StatefulWidget {
  const TopicInput({
    super.key,
    required this.topics,
    required this.known,
    required this.controller,
    required this.onChanged,
  });

  final List<String> topics;

  /// Topics in use, offered while they are not chosen.
  final List<String> known;

  /// Holds a name that is typed but not added yet.
  final TextEditingController controller;
  final ValueChanged<List<String>> onChanged;

  /// Most characters of a topic; Outlook's limit is the same.
  static const maxLength = 255;

  /// [topics] with what [typed] names: several are separated by commas.
  /// Topics in use keep their spelling.
  static List<String> withTyped(
    List<String> topics,
    String typed,
    List<String> known,
  ) {
    final result = [...topics];
    for (final part in typed.split(',')) {
      final name = part.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (name.isEmpty || result.any((topic) => sameTopic(topic, name))) {
        continue;
      }
      result.add(
        known.firstWhere((topic) => sameTopic(topic, name), orElse: () => name),
      );
    }
    return result;
  }

  @override
  State<TopicInput> createState() => _TopicInputState();
}

class _TopicInputState extends State<TopicInput> {
  static const _maxSuggestions = 12;
  final focus = FocusNode();

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  void _add(String typed) {
    widget.onChanged(TopicInput.withTyped(widget.topics, typed, widget.known));
    widget.controller.clear();
    focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('task-topic-input'),
          controller: widget.controller,
          focusNode: focus,
          maxLength: TopicInput.maxLength,
          decoration: InputDecoration(
            labelText: l10n.taskTopics,
            hintText: l10n.taskTopicsHint,
            counterText: '',
            prefixIcon: const Icon(Icons.label_outline, size: 18),
            suffixIcon: IconButton(
              key: const Key('task-topic-add'),
              tooltip: l10n.taskTopicAdd,
              icon: const Icon(Icons.add, size: 18),
              onPressed: () => _add(widget.controller.text),
            ),
          ),
          onChanged: (text) {
            if (text.endsWith(',')) _add(text);
          },
          onSubmitted: _add,
        ),
        AnimatedSize(
          duration: Motion.of(context, Motion.fast),
          alignment: Alignment.topLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.topics.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final name in widget.topics)
                        InputChip(
                          key: Key('task-topic-chip-${name.toLowerCase()}'),
                          visualDensity: VisualDensity.compact,
                          avatar: TopicDot(name: name),
                          label: Text(name),
                          deleteButtonTooltipMessage: l10n.taskTopicRemove(
                            name,
                          ),
                          onDeleted: () => widget.onChanged([
                            for (final topic in widget.topics)
                              if (topic != name) topic,
                          ]),
                        ),
                    ],
                  ),
                ),
              ValueListenableBuilder(
                valueListenable: widget.controller,
                builder: (context, typed, _) {
                  final text = typed.text.trim().toLowerCase();
                  final offered = widget.known
                      .where(
                        (name) =>
                            name.toLowerCase().contains(text) &&
                            !widget.topics.any(
                              (topic) => sameTopic(topic, name),
                            ),
                      )
                      .take(_maxSuggestions)
                      .toList();
                  if (offered.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final name in offered)
                          ActionChip(
                            key: Key(
                              'task-topic-suggestion-${name.toLowerCase()}',
                            ),
                            visualDensity: VisualDensity.compact,
                            tooltip: l10n.taskTopicAddNamed(name),
                            avatar: const Icon(Icons.add, size: 14),
                            label: Text(name),
                            onPressed: () => _pick(name),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Adds a topic in use as it is; its name may contain a comma.
  void _pick(String name) {
    widget.onChanged([...widget.topics, name]);
    widget.controller.clear();
    focus.requestFocus();
  }
}
