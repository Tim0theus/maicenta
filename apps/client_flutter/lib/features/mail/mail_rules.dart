/// Mail rules as the app edits them; the Rust core stores and runs them.
library;

/// What a condition or exception tests.
enum RuleConditionKind {
  text('text'),
  attachment('attachment'),
  toMe('to_me'),
  onlyToMe('only_to_me'),
  largerThan('larger_than');

  const RuleConditionKind(this.wire);

  /// The name the core uses.
  final String wire;

  static RuleConditionKind fromWire(String wire) =>
      values.firstWhere((kind) => kind.wire == wire);
}

/// Part of a mail a text condition looks at.
enum RuleField {
  sender('sender'),
  recipients('recipients'),
  subject('subject'),
  body('body'),
  subjectOrBody('subject_or_body');

  const RuleField(this.wire);

  final String wire;

  static RuleField fromWire(String wire) =>
      values.firstWhere((field) => field.wire == wire);
}

/// How a text condition compares its values.
enum TextMatch {
  contains('contains'),
  word('word'),
  equals('equals');

  const TextMatch(this.wire);

  final String wire;

  static TextMatch fromWire(String wire) =>
      values.firstWhere((match) => match.wire == wire);
}

enum RuleActionKind {
  move('move'),
  delete('delete'),
  forward('forward'),
  markRead('mark_read'),
  flag('flag');

  const RuleActionKind(this.wire);

  final String wire;

  static RuleActionKind fromWire(String wire) =>
      values.firstWhere((kind) => kind.wire == wire);
}

/// One condition or exception. Several [values] match when any one does.
class RuleCondition {
  const RuleCondition({
    required this.kind,
    this.field = RuleField.subject,
    this.matching = TextMatch.contains,
    this.values = const [],
    this.kilobytes = 1024,
  });

  const RuleCondition.text(
    RuleField field, {
    TextMatch matching = TextMatch.contains,
    List<String> values = const [],
  }) : this(
         kind: RuleConditionKind.text,
         field: field,
         matching: matching,
         values: values,
       );

  final RuleConditionKind kind;
  final RuleField field;
  final TextMatch matching;
  final List<String> values;
  final int kilobytes;

  RuleCondition copyWith({
    TextMatch? matching,
    List<String>? values,
    int? kilobytes,
  }) => RuleCondition(
    kind: kind,
    field: field,
    matching: matching ?? this.matching,
    values: values ?? this.values,
    kilobytes: kilobytes ?? this.kilobytes,
  );

  @override
  bool operator ==(Object other) =>
      other is RuleCondition &&
      other.kind == kind &&
      other.field == field &&
      other.matching == matching &&
      other.kilobytes == kilobytes &&
      _sameList(other.values, values);

  @override
  int get hashCode =>
      Object.hash(kind, field, matching, kilobytes, Object.hashAll(values));
}

class RuleAction {
  const RuleAction({
    required this.kind,
    this.mailboxId = '',
    this.addresses = const [],
  });

  final RuleActionKind kind;

  /// Target folder of a move.
  final String mailboxId;

  /// Recipients of a forward.
  final List<String> addresses;

  RuleAction copyWith({String? mailboxId, List<String>? addresses}) =>
      RuleAction(
        kind: kind,
        mailboxId: mailboxId ?? this.mailboxId,
        addresses: addresses ?? this.addresses,
      );

  @override
  bool operator ==(Object other) =>
      other is RuleAction &&
      other.kind == kind &&
      other.mailboxId == mailboxId &&
      _sameList(other.addresses, addresses);

  @override
  int get hashCode => Object.hash(kind, mailboxId, Object.hashAll(addresses));
}

/// A rule: when every condition and no exception matches a new mail, the
/// actions run.
class MailRule {
  const MailRule({
    required this.id,
    required this.name,
    this.enabled = true,
    this.accountId,
    this.conditions = const [],
    this.exceptions = const [],
    this.actions = const [],
    this.stopProcessing = false,
    this.createdAtMs = 0,
  });

  final String id;
  final String name;
  final bool enabled;

  /// The account the rule watches; `null` watches every account.
  final String? accountId;
  final List<RuleCondition> conditions;
  final List<RuleCondition> exceptions;
  final List<RuleAction> actions;

  /// Skips the following rules for a mail this rule applied to.
  final bool stopProcessing;

  /// When the rule was created; mail received before only runs through it
  /// on demand. `0` lets the core fill in the current time.
  final int createdAtMs;

  MailRule copyWith({
    String? name,
    bool? enabled,
    String? Function()? accountId,
    List<RuleCondition>? conditions,
    List<RuleCondition>? exceptions,
    List<RuleAction>? actions,
    bool? stopProcessing,
  }) => MailRule(
    id: id,
    name: name ?? this.name,
    enabled: enabled ?? this.enabled,
    accountId: accountId == null ? this.accountId : accountId(),
    conditions: conditions ?? this.conditions,
    exceptions: exceptions ?? this.exceptions,
    actions: actions ?? this.actions,
    stopProcessing: stopProcessing ?? this.stopProcessing,
    createdAtMs: createdAtMs,
  );

  /// The first problem that keeps the rule from being saved, or `null`.
  RuleProblem? get problem {
    if (name.trim().isEmpty) return RuleProblem.name;
    if (actions.isEmpty) return RuleProblem.noAction;
    for (final condition in [...conditions, ...exceptions]) {
      if (condition.kind == RuleConditionKind.text &&
          condition.values.every((value) => value.trim().isEmpty)) {
        return RuleProblem.emptyValue;
      }
      if (condition.kind == RuleConditionKind.largerThan &&
          condition.kilobytes <= 0) {
        return RuleProblem.size;
      }
    }
    for (final action in actions) {
      if (action.kind == RuleActionKind.move) {
        if (accountId == null) return RuleProblem.moveNeedsAccount;
        if (action.mailboxId.isEmpty) return RuleProblem.moveTarget;
      }
      if (action.kind == RuleActionKind.forward &&
          (action.addresses.isEmpty ||
              !action.addresses.every(isPlainAddress))) {
        return RuleProblem.forwardAddress;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is MailRule &&
      other.id == id &&
      other.name == name &&
      other.enabled == enabled &&
      other.accountId == accountId &&
      other.stopProcessing == stopProcessing &&
      other.createdAtMs == createdAtMs &&
      _sameList(other.conditions, conditions) &&
      _sameList(other.exceptions, exceptions) &&
      _sameList(other.actions, actions);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    enabled,
    accountId,
    stopProcessing,
    createdAtMs,
    Object.hashAll(conditions),
    Object.hashAll(exceptions),
    Object.hashAll(actions),
  );
}

/// Why a rule cannot be saved yet.
enum RuleProblem {
  name,
  noAction,
  emptyValue,
  size,
  moveNeedsAccount,
  moveTarget,
  forwardAddress,
}

/// What running rules did, or would do for a dry run.
class MailRuleRunResult {
  const MailRuleRunResult({
    this.matched = 0,
    this.changed = 0,
    this.forwarded = 0,
    this.warnings = const [],
  });

  final int matched;
  final int changed;
  final int forwarded;
  final List<String> warnings;
}

/// A bare address such as `name@example.org`, as rules forward to.
bool isPlainAddress(String value) {
  final address = value.trim();
  final at = address.indexOf('@');
  if (at <= 0 || at != address.lastIndexOf('@')) return false;
  final domain = address.substring(at + 1);
  return domain.contains('.') &&
      !domain.startsWith('.') &&
      !domain.endsWith('.') &&
      !RegExp(r'[\s<>,;]').hasMatch(address);
}

/// A new rule id that no rule in [rules] uses.
String newRuleId(List<MailRule> rules) {
  final taken = {for (final rule in rules) rule.id};
  var serial = DateTime.now().microsecondsSinceEpoch;
  while (taken.contains('rule.$serial')) {
    serial += 1;
  }
  return 'rule.$serial';
}

bool _sameList<T>(List<T> left, List<T> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}
