import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/tasks/task_order.dart';
import 'package:maicenta/features/tasks/task_topics.dart';
import 'package:maicenta/features/workspace/workspace_items.dart';
import 'package:maicenta/l10n/l10n.dart';
import 'package:maicenta/main.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show RecordingMailDataSource;

final _today = DateTime(2026, 12, 30);

LocalTaskItem _task(
  String id, {
  DateTime? due,
  TaskPriority priority = TaskPriority.normal,
  bool done = false,
  List<String> topics = const [],
}) => LocalTaskItem(
  id: id,
  title: id,
  dueAt: due,
  priority: priority,
  status: done ? TaskStatus.completed : TaskStatus.notStarted,
  categories: topics,
);

final _tasks = [
  _task('Dach', due: DateTime(2027, 2, 1), topics: ['Haus']),
  _task(
    'Beleg',
    due: DateTime(2026, 12, 29),
    priority: TaskPriority.high,
    topics: ['Steuer', 'haus'],
  ),
  _task('Anruf', priority: TaskPriority.low),
  _task('Zaun', due: _today, done: true, topics: ['Haus']),
];

Map<String, List<String>> _sections(
  TaskOrder order, {
  Iterable<LocalTaskItem>? tasks,
  bool onlyCompleted = false,
}) => {
  for (final section in order.sections(
    tasks ?? _tasks,
    today: _today,
    l10n: appL10n,
    onlyCompleted: onlyCompleted,
  ))
    section.label: [for (final task in section.tasks) task.title],
};

Future<RecordingMailDataSource> _openTasks(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1600, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final source = RecordingMailDataSource(configuredTasks: [..._tasks]);
  await tester.pumpWidget(MaicentaApp(mailDataSource: source));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Aufgaben').first);
  await tester.pumpAndSettle();
  return source;
}

void main() {
  test('lists each topic once, whatever its case', () {
    expect(topicsOf(_tasks), ['Haus', 'Steuer']);
    expect(topicColor('Haus'), topicColor('haus'));
    expect(const TaskTopicFilter('HAUS').accepts(_tasks[1]), isTrue);
    expect(const TaskTopicFilter.none().accepts(_tasks[2]), isTrue);
    expect(const TaskTopicFilter.none().accepts(_tasks[0]), isFalse);
  });

  test('adds typed topics in the spelling already used', () {
    expect(
      TopicInput.withTyped(
        ['Haus'],
        ' steuer,HAUS , Neues   Thema,',
        ['Haus', 'Steuer'],
      ),
      ['Haus', 'Steuer', 'Neues Thema'],
    );
  });

  test('divides tasks by due date, topic, priority and status', () {
    expect(_sections(const TaskOrder()), {
      'Überfällig': ['Beleg'],
      'Später': ['Dach'],
      'Ohne Fälligkeitsdatum': ['Anruf'],
      'Erledigt': ['Zaun'],
    });
    final byTopic = _sections(const TaskOrder(grouping: TaskGrouping.topic));
    expect(byTopic, {
      'Haus': ['Beleg', 'Dach'],
      'Steuer': ['Beleg'],
      'Ohne Thema': ['Anruf'],
      'Erledigt': ['Zaun'],
    });
    expect(byTopic.keys.toList(), ['Haus', 'Steuer', 'Ohne Thema', 'Erledigt']);
    expect(
      _sections(
        const TaskOrder(grouping: TaskGrouping.topic),
        tasks: _tasks.where((task) => task.done),
        onlyCompleted: true,
      ),
      {
        'Haus': ['Zaun'],
      },
    );
    expect(
      _sections(const TaskOrder(grouping: TaskGrouping.priority)).keys.toList(),
      [
        'Priorität: Hoch',
        'Priorität: Normal',
        'Priorität: Niedrig',
        'Erledigt',
      ],
    );
    expect(_sections(const TaskOrder(grouping: TaskGrouping.status)).length, 2);
  });

  test('sorts tasks both ways with undated ones last', () {
    List<String> titles(TaskOrder order) =>
        _sections(order.copyWith(grouping: TaskGrouping.none)).values.first;
    expect(titles(const TaskOrder()), ['Beleg', 'Dach', 'Anruf']);
    expect(titles(const TaskOrder(reversed: true)), ['Dach', 'Beleg', 'Anruf']);
    expect(titles(const TaskOrder(sort: TaskSort.title)), [
      'Anruf',
      'Beleg',
      'Dach',
    ]);
    expect(titles(const TaskOrder(sort: TaskSort.priority)), [
      'Beleg',
      'Dach',
      'Anruf',
    ]);
  });

  testWidgets('filters by topic and files new tasks under it', (tester) async {
    final source = await _openTasks(tester);
    expect(find.byKey(const Key('task-row-Anruf')), findsOneWidget);
    await tester.tap(find.byKey(const Key('task-topic-haus')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-row-Anruf')), findsNothing);
    expect(find.byKey(const Key('task-row-Dach')), findsOneWidget);
    expect(find.text('2 offene Aufgaben'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('task-quick-add')), 'Heizung');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(source.savedTasks.last.title, 'Heizung');
    expect(source.savedTasks.last.categories, ['Haus']);

    // Choosing the topic again shows everything.
    await tester.tap(find.byKey(const Key('task-topic-haus')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-row-Anruf')), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('groups by topic from the menu', (tester) async {
    await _openTasks(tester);
    await tester.tap(find.byKey(const Key('task-group')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-group-topic')));
    await tester.pumpAndSettle();
    expect(find.text('Haus (2)'), findsOneWidget);
    expect(find.text('Steuer (1)'), findsOneWidget);
    // The task with two topics is listed under both.
    expect(find.byKey(const Key('task-row-Beleg')), findsNWidgets(2));

    double top(String id) =>
        tester.getTopLeft(find.byKey(Key('task-row-$id')).first).dy;
    expect(top('Beleg'), lessThan(top('Dach')));
    await tester.tap(find.byKey(const Key('task-sort-direction')));
    await tester.pumpAndSettle();
    expect(top('Dach'), lessThan(top('Beleg')));
  });

  testWidgets('edits the topics of a task', (tester) async {
    final source = await _openTasks(tester);
    await tester.tap(find.byKey(const Key('task-row-Dach')));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('task-edit')));
    await tester.pumpAndSettle();
    final remove = find.descendant(
      of: find.byKey(const Key('task-topic-chip-haus')),
      matching: find.byTooltip('„Haus“ entfernen'),
    );
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-topic-suggestion-steuer')));
    await tester.pumpAndSettle();
    // A typed name counts even when it was not added first.
    await tester.enterText(
      find.byKey(const Key('task-topic-input')),
      'Handwerker',
    );
    await tester.tap(find.byKey(const Key('task-save')));
    await tester.pumpAndSettle();
    expect(source.savedTasks.last.categories, ['Steuer', 'Handwerker']);
    expect(
      find.byKey(const Key('task-detail-topic-handwerker')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('task-topic-handwerker')), findsOneWidget);
  });
}
