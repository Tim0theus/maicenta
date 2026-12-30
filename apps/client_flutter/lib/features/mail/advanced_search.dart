import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import 'mail_data.dart';
import '../workspace/motion.dart';

/// The filters of the search field, such as `von:anna ab:01.01.2025`.
///
/// The core reads the same language; see `SearchQuery` in
/// `core/application`. Each filter has a German and an English name, so a
/// search keeps working after the app's language changes.
@immutable
class AdvancedSearch {
  const AdvancedSearch({
    this.words = '',
    this.from = '',
    this.to = '',
    this.subject = '',
    this.text = '',
    this.hasAttachments = false,
    this.since,
    this.until,
  });

  /// Splits [query] into its words and filters.
  factory AdvancedSearch.parse(String query) {
    final words = <String>[];
    final from = <String>[];
    final to = <String>[];
    final subject = <String>[];
    final text = <String>[];
    var hasAttachments = false;
    DateTime? since;
    DateTime? until;
    for (final token in _tokens(query)) {
      final colon = token.indexOf(':');
      final name = colon < 0 ? '' : token.substring(0, colon).toLowerCase();
      final value = colon < 0
          ? ''
          : token.substring(colon + 1).replaceAll('"', '').trim();
      final date = _parseDate(value);
      if (value.isEmpty) {
        words.add(token.replaceAll('"', ''));
      } else if (_from.contains(name)) {
        from.add(value);
      } else if (_to.contains(name)) {
        to.add(value);
      } else if (_subject.contains(name)) {
        subject.add(value);
      } else if (_text.contains(name)) {
        text.add(value);
      } else if (_attachment.contains(name) &&
          _yes.contains(value.toLowerCase())) {
        hasAttachments = true;
      } else if (_since.contains(name) && date != null) {
        since = date;
      } else if (_until.contains(name) && date != null) {
        until = date;
      } else {
        words.add(token.replaceAll('"', ''));
      }
    }
    return AdvancedSearch(
      words: words.join(' '),
      from: from.join(' '),
      to: to.join(' '),
      subject: subject.join(' '),
      text: text.join(' '),
      hasAttachments: hasAttachments,
      since: since,
      until: until,
    );
  }

  /// Words searched in every field.
  final String words;
  final String from;
  final String to;
  final String subject;
  final String text;
  final bool hasAttachments;

  /// First and last day of the time range, both included.
  final DateTime? since;
  final DateTime? until;

  bool get hasFilters =>
      from.trim().isNotEmpty ||
      to.trim().isNotEmpty ||
      subject.trim().isNotEmpty ||
      text.trim().isNotEmpty ||
      hasAttachments ||
      since != null ||
      until != null;

  /// The search as typed into the search field, with German or English
  /// filter names.
  String toQuery({bool english = false}) {
    String filter(String german, String englishName, String value) {
      final trimmed = value.trim().replaceAll('"', '');
      if (trimmed.isEmpty) return '';
      final quoted = trimmed.contains(RegExp(r'\s')) ? '"$trimmed"' : trimmed;
      return '${english ? englishName : german}:$quoted';
    }

    String day(DateTime date) => english
        ? '${date.year}-${_two(date.month)}-${_two(date.day)}'
        : '${_two(date.day)}.${_two(date.month)}.${date.year}';

    return [
      words.trim(),
      filter('von', 'from', from),
      filter('an', 'to', to),
      filter('betreff', 'subject', subject),
      filter('text', 'body', text),
      if (hasAttachments) english ? 'has:attachment' : 'anhang:ja',
      if (since case final since?) '${english ? 'since' : 'ab'}:${day(since)}',
      if (until case final until?) '${english ? 'until' : 'bis'}:${day(until)}',
    ].where((part) => part.isNotEmpty).join(' ');
  }

  /// Whether [message] matches, for searches without the encrypted index.
  /// The time range is not checked: such messages carry no date to compare.
  bool matches(DemoMessage message, {required bool includeContent}) {
    final senders = '${message.sender} ${message.email}'.toLowerCase();
    final recipients = [
      message.toRecipients,
      message.ccRecipients,
      message.bccRecipients,
      message.draftTo,
      message.draftCc,
      message.draftBcc,
    ].join(' ').toLowerCase();
    final content = [
      message.preview,
      message.plainText,
      for (final attachment in message.attachments) attachment.fileName,
    ].join(' ').toLowerCase();
    bool containsAll(String haystack, String needles) => needles
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .every(haystack.contains);

    final everywhere = [
      senders,
      message.subject.toLowerCase(),
      recipients,
      if (includeContent) content,
    ].join(' ');
    final sender = from.trim().toLowerCase();
    return containsAll(everywhere, words) &&
        (sender.startsWith('@')
            ? message.email.toLowerCase().endsWith(sender)
            : sender.contains('@')
            ? message.email.toLowerCase() == sender
            : containsAll(senders, sender)) &&
        containsAll(recipients, to) &&
        containsAll(message.subject.toLowerCase(), subject) &&
        containsAll(content, text) &&
        (!hasAttachments ||
            message.hasAttachment ||
            message.attachments.isNotEmpty);
  }
}

const _from = {'von', 'from'};
const _to = {'an', 'to'};
const _subject = {'betreff', 'subject'};
const _text = {'text', 'body'};
const _attachment = {'anhang', 'attachment', 'has'};
const _yes = {'ja', 'yes', 'true', '1', 'anhang', 'attachment'};
const _since = {'ab', 'seit', 'since'};
const _until = {'bis', 'until'};

String _two(int value) => value.toString().padLeft(2, '0');

/// Splits at spaces outside quotes, so `von:"Anna Schmidt"` stays one token.
List<String> _tokens(String query) {
  final tokens = <String>[];
  final current = StringBuffer();
  var quoted = false;
  for (final character in query.characters) {
    if (character == '"') quoted = !quoted;
    if (character.trim().isEmpty && !quoted) {
      if (current.isNotEmpty) tokens.add(current.toString());
      current.clear();
    } else {
      current.write(character);
    }
  }
  if (current.isNotEmpty) tokens.add(current.toString());
  return tokens;
}

/// A day written `2025-03-31` or `31.3.2025`.
DateTime? _parseDate(String value) {
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(value);
  final german = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(value);
  final (year, month, day) = switch ((iso, german)) {
    (final iso?, _) => (iso[1]!, iso[2]!, iso[3]!),
    (_, final german?) => (german[3]!, german[2]!, german[1]!),
    _ => ('', '', ''),
  };
  if (year.isEmpty) return null;
  final date = DateTime(int.parse(year), int.parse(month), int.parse(day));
  // DateTime rolls 31.02. over into March; such days do not exist.
  return date.month == int.parse(month) && date.day == int.parse(day)
      ? date
      : null;
}

/// Asks for the words and filters of a search, starting from [initial].
Future<AdvancedSearch?> showAdvancedSearchDialog(
  BuildContext context, {
  required AdvancedSearch initial,
}) => showDialog<AdvancedSearch>(
  context: context,
  builder: (context) => _AdvancedSearchDialog(initial: initial),
);

class _AdvancedSearchDialog extends StatefulWidget {
  const _AdvancedSearchDialog({required this.initial});

  final AdvancedSearch initial;

  @override
  State<_AdvancedSearchDialog> createState() => _AdvancedSearchDialogState();
}

class _AdvancedSearchDialogState extends State<_AdvancedSearchDialog> {
  late final words = TextEditingController(text: widget.initial.words);
  late final from = TextEditingController(text: widget.initial.from);
  late final to = TextEditingController(text: widget.initial.to);
  late final subject = TextEditingController(text: widget.initial.subject);
  late final text = TextEditingController(text: widget.initial.text);
  late bool hasAttachments = widget.initial.hasAttachments;
  late DateTime? since = widget.initial.since;
  late DateTime? until = widget.initial.until;

  @override
  void dispose() {
    for (final controller in [words, from, to, subject, text]) {
      controller.dispose();
    }
    super.dispose();
  }

  AdvancedSearch get search => AdvancedSearch(
    words: words.text,
    from: from.text,
    to: to.text,
    subject: subject.text,
    text: text.text,
    hasAttachments: hasAttachments,
    since: since,
    until: until,
  );

  void submit() => closeDialog(context, search);

  void reset() => setState(() {
    for (final controller in [words, from, to, subject, text]) {
      controller.clear();
    }
    hasAttachments = false;
    since = null;
    until = null;
  });

  Widget field(
    String key,
    TextEditingController controller,
    String label, {
    String? hint,
    bool autofocus = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key('advanced-search-$key'),
      controller: controller,
      autofocus: autofocus,
      onSubmitted: (_) => submit(),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.manage_search, size: 22),
          const SizedBox(width: 8),
          Text(l10n.advancedSearchTitle),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              field(
                'words',
                words,
                l10n.advancedSearchWords,
                hint: l10n.advancedSearchWordsHint,
                autofocus: true,
              ),
              field(
                'from',
                from,
                l10n.advancedSearchFrom,
                hint: l10n.advancedSearchFromHint,
              ),
              field(
                'to',
                to,
                l10n.advancedSearchTo,
                hint: l10n.advancedSearchToHint,
              ),
              field('subject', subject, l10n.advancedSearchSubject),
              field('text', text, l10n.advancedSearchText),
              Row(
                children: [
                  Expanded(
                    child: _DateField(
                      fieldKey: const Key('advanced-search-since'),
                      label: l10n.advancedSearchSince,
                      value: since,
                      onChanged: (value) => setState(() => since = value),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DateField(
                      fieldKey: const Key('advanced-search-until'),
                      label: l10n.advancedSearchUntil,
                      value: until,
                      onChanged: (value) => setState(() => until = value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              CheckboxListTile(
                key: const Key('advanced-search-attachments'),
                value: hasAttachments,
                onChanged: (value) =>
                    setState(() => hasAttachments = value ?? false),
                title: Text(l10n.advancedSearchAttachments),
                secondary: const Icon(Icons.attach_file, size: 20),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.advancedSearchSyntax,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('advanced-search-reset'),
          onPressed: reset,
          child: Text(l10n.advancedSearchReset),
        ),
        TextButton(
          onPressed: () => closeDialog(context),
          child: Text(l10n.workspaceCancel),
        ),
        FilledButton.icon(
          key: const Key('advanced-search-submit'),
          onPressed: submit,
          icon: const Icon(Icons.search, size: 18),
          label: Text(l10n.advancedSearchSubmit),
        ),
      ],
    );
  }
}

/// A day picked from a calendar, removable with the cross.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Key fieldKey;
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  Future<void> pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = this.value;
    return InkWell(
      key: fieldKey,
      onTap: () => pick(context),
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: value == null
              ? const Icon(Icons.calendar_today_outlined, size: 18)
              : IconButton(
                  tooltip: l10n.advancedSearchClearDate,
                  onPressed: () => onChanged(null),
                  icon: const Icon(Icons.close, size: 18),
                ),
        ),
        child: Text(
          value == null
              ? l10n.advancedSearchPickDate
              : MaterialLocalizations.of(context).formatCompactDate(value),
          style: value == null
              ? TextStyle(color: Theme.of(context).hintColor)
              : null,
        ),
      ),
    );
  }
}
