import 'package:material_ui/material_ui.dart';

/// Account id of the local area (local folders, personal calendar, local
/// tasks and contacts) inside a space.
const localAreaAccountId = 'personal';

/// A user-defined view such as "Arbeit" or "Privat" that shows only the
/// accounts assigned to it. Everything stays in the same profile; a space
/// only filters what the workspace displays.
@immutable
class WorkspaceSpace {
  const WorkspaceSpace({
    required this.id,
    required this.name,
    this.color = 0,
    this.accountIds = const [],
  });

  final String id;
  final String name;

  /// Index into [spaceColors].
  final int color;

  /// Mail account ids, CalDAV/CardDAV account ids, or [localAreaAccountId].
  final List<String> accountIds;

  bool contains(String accountId) => accountIds.contains(accountId);

  WorkspaceSpace copyWith({
    String? name,
    int? color,
    List<String>? accountIds,
  }) => WorkspaceSpace(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    accountIds: accountIds ?? this.accountIds,
  );

  @override
  bool operator ==(Object other) =>
      other is WorkspaceSpace &&
      other.id == id &&
      other.name == name &&
      other.color == color &&
      _sameList(other.accountIds, accountIds);

  @override
  int get hashCode => Object.hash(id, name, color, Object.hashAll(accountIds));
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}

/// Colors a space can carry; the core stores the index (below 16).
const spaceColors = <Color>[
  Color(0xFF0F6CBD), // blue
  Color(0xFF107C10), // green
  Color(0xFFC239B3), // magenta
  Color(0xFFCA5010), // orange
  Color(0xFF8764B8), // purple
  Color(0xFF038387), // teal
  Color(0xFFC50F1F), // red
  Color(0xFF986F0B), // gold
];

Color spaceColor(int index) => spaceColors[index % spaceColors.length];

/// A new id that is not used by [existing].
String newSpaceId(Iterable<WorkspaceSpace> existing) {
  final used = existing.map((space) => space.id).toSet();
  var stamp = DateTime.now().microsecondsSinceEpoch;
  while (used.contains('space.$stamp')) {
    stamp++;
  }
  return 'space.$stamp';
}
