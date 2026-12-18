import 'dart:convert';
import 'dart:math' as math;

import '../mail/recipients.dart';

/// An address the composer offers while the user types a recipient: one
/// they wrote to before, one from their contacts, or both.
class RecipientSuggestion {
  const RecipientSuggestion({
    required this.address,
    this.name = '',
    this.lastUsedMs = 0,
    this.uses = 0,
    this.fromContacts = false,
  });

  final String address;
  final String name;

  /// When mail last went to the address, in Unix milliseconds; 0 if never.
  final int lastUsedMs;

  /// How many sent mails went to the address.
  final int uses;

  /// Whether the address belongs to one of the user's contacts.
  final bool fromContacts;

  /// Whether the address is in the list of addresses mail went to, the part
  /// the user can remove again.
  bool get remembered => uses > 0;

  String get key => address.toLowerCase();

  /// The text put into an address field: `Name <address>`, the name quoted
  /// when it holds a comma so the field still splits correctly.
  String get recipient {
    final cleanName = name
        .replaceAll('"', '')
        .replaceAll(RegExp(r'[;<>\r\n]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleanName.isEmpty || cleanName.toLowerCase() == key) return address;
    return cleanName.contains(',')
        ? '"$cleanName" <$address>'
        : '$cleanName <$address>';
  }

  RecipientSuggestion copyWith({
    String? name,
    int? lastUsedMs,
    int? uses,
    bool? fromContacts,
  }) => RecipientSuggestion(
    address: address,
    name: name ?? this.name,
    lastUsedMs: lastUsedMs ?? this.lastUsedMs,
    uses: uses ?? this.uses,
    fromContacts: fromContacts ?? this.fromContacts,
  );

  @override
  bool operator ==(Object other) =>
      other is RecipientSuggestion &&
      other.address == address &&
      other.name == name &&
      other.lastUsedMs == lastUsedMs &&
      other.uses == uses &&
      other.fromContacts == fromContacts;

  @override
  int get hashCode =>
      Object.hash(address, name, lastUsedMs, uses, fromContacts);

  @override
  String toString() => 'RecipientSuggestion($recipient, uses: $uses)';
}

/// The most addresses kept in the list of addresses mail went to.
const maxRememberedRecipients = 300;

/// How many sent mails start the list when a profile has none yet.
const sentMailsForRecipientSuggestions = 1000;

/// The stored list must fit into one profile preference (20 000 characters).
const _maxStoredCharacters = 19000;

final _plainAddress = RegExp(r'^[^\s@<>,;"]+@[^\s@<>,;"]+$');

/// Reads the list of addresses mail went to as [encodeRecipientSuggestions]
/// wrote it; anything unreadable counts as an empty list.
List<RecipientSuggestion> decodeRecipientSuggestions(String? value) {
  if (value == null || value.isEmpty) return const [];
  try {
    final decoded = jsonDecode(value);
    if (decoded is! List<dynamic>) return const [];
    return [
      for (final entry in decoded)
        if (entry is Map<String, dynamic> &&
            entry['a'] is String &&
            _plainAddress.hasMatch(entry['a'] as String))
          RecipientSuggestion(
            address: entry['a'] as String,
            name: entry['n'] is String ? entry['n'] as String : '',
            lastUsedMs: entry['t'] is int ? entry['t'] as int : 0,
            uses: math.max(1, entry['u'] is int ? entry['u'] as int : 1),
          ),
    ];
  } on FormatException {
    return const [];
  }
}

/// Writes the list of addresses mail went to, newest first. Beyond
/// [maxRememberedRecipients] addresses, or what fits into the profile, the
/// longest unused ones are left out.
String encodeRecipientSuggestions(List<RecipientSuggestion> suggestions) {
  final kept = [
    for (final suggestion in _newestFirst(suggestions))
      if (suggestion.remembered) suggestion,
  ].take(maxRememberedRecipients).toList();
  while (true) {
    final value = jsonEncode([
      for (final suggestion in kept)
        {
          'a': suggestion.address,
          if (suggestion.name.isNotEmpty) 'n': suggestion.name,
          't': suggestion.lastUsedMs,
          'u': suggestion.uses,
        },
    ]);
    if (value.length <= _maxStoredCharacters || kept.isEmpty) return value;
    kept.removeRange(math.max(0, kept.length - 10), kept.length);
  }
}

/// Adds [recipients] (entries such as `Name <address>`) to the list of
/// addresses mail went to, as sent at [sentAtMs]. A name written with the
/// address replaces the stored one; without a name the stored one stays.
List<RecipientSuggestion> rememberRecipients(
  List<RecipientSuggestion> remembered,
  Iterable<String> recipients,
  int sentAtMs,
) {
  final byKey = {
    for (final suggestion in remembered) suggestion.key: suggestion,
  };
  for (final recipient in recipients) {
    final address = recipientAddress(recipient);
    if (!_plainAddress.hasMatch(address)) continue;
    final name = recipientName(recipient);
    final key = address.toLowerCase();
    final known = byKey[key];
    byKey[key] = known == null
        ? RecipientSuggestion(
            address: address,
            name: name,
            lastUsedMs: sentAtMs,
            uses: 1,
          )
        : known.copyWith(
            name: name.isEmpty ? null : name,
            lastUsedMs: math.max(known.lastUsedMs, sentAtMs),
            uses: known.uses + 1,
          );
  }
  return _newestFirst(byKey.values);
}

/// Builds the list of addresses mail went to from sent mails, given as their
/// recipient lists with the time each was sent.
List<RecipientSuggestion> rememberSentRecipients(
  Iterable<({String recipients, int sentAtMs})> sentMails,
) {
  var remembered = <RecipientSuggestion>[];
  final oldestFirst = sentMails.toList()
    ..sort((a, b) => a.sentAtMs.compareTo(b.sentAtMs));
  for (final mail in oldestFirst) {
    remembered = rememberRecipients(
      remembered,
      parseRecipientList(mail.recipients),
      mail.sentAtMs,
    );
  }
  return remembered;
}

/// Removes [address] from the list of addresses mail went to.
List<RecipientSuggestion> forgetRecipient(
  List<RecipientSuggestion> remembered,
  String address,
) {
  final key = address.toLowerCase();
  return [
    for (final suggestion in remembered)
      if (suggestion.key != key) suggestion,
  ];
}

/// Everything the composer can suggest: the addresses mail went to and the
/// email addresses of [contacts] (pairs of name and address), each address
/// once. A contact's name wins over the name stored from a sent mail.
List<RecipientSuggestion> combineRecipientSuggestions(
  List<RecipientSuggestion> remembered,
  Iterable<({String name, String address})> contacts,
) {
  final byKey = {
    for (final suggestion in remembered) suggestion.key: suggestion,
  };
  for (final contact in contacts) {
    final address = contact.address.trim();
    if (!_plainAddress.hasMatch(address)) continue;
    final key = address.toLowerCase();
    final known = byKey[key];
    final name = contact.name.trim();
    byKey[key] = known == null
        ? RecipientSuggestion(address: address, name: name, fromContacts: true)
        : known.copyWith(name: name.isEmpty ? null : name, fromContacts: true);
  }
  return _newestFirst(byKey.values);
}

/// The suggestions for [query], the text typed so far, best first: those
/// whose name or address starts with it, then those where a word of the
/// name or a part of the address does, then those that contain it anywhere
/// in the address. Within each group the most recently used come first.
/// Addresses in [exclude] (lowercase) are already in the field.
List<RecipientSuggestion> matchRecipientSuggestions(
  List<RecipientSuggestion> suggestions,
  String query, {
  Set<String> exclude = const {},
  int limit = 8,
}) {
  final needle = query.trim().replaceAll('"', '').toLowerCase();
  if (needle.isEmpty) return const [];
  int? rank(RecipientSuggestion suggestion) {
    final name = suggestion.name.toLowerCase();
    final address = suggestion.key;
    if (address.startsWith(needle) || name.startsWith(needle)) return 0;
    final parts = [
      ...name.split(RegExp(r'[\s,.\-]+')),
      ...address.split(RegExp(r'[@._\-+]')),
    ];
    if (parts.any((part) => part.isNotEmpty && part.startsWith(needle))) {
      return 1;
    }
    if (address.contains(needle) || name.contains(needle)) return 2;
    return null;
  }

  final ranked = [
    for (final suggestion in suggestions)
      if (!exclude.contains(suggestion.key))
        if (rank(suggestion) case final rank?) (rank: rank, item: suggestion),
  ];
  ranked.sort((a, b) {
    final byRank = a.rank.compareTo(b.rank);
    if (byRank != 0) return byRank;
    final byTime = b.item.lastUsedMs.compareTo(a.item.lastUsedMs);
    if (byTime != 0) return byTime;
    final byUses = b.item.uses.compareTo(a.item.uses);
    if (byUses != 0) return byUses;
    return a.item.recipient.toLowerCase().compareTo(
      b.item.recipient.toLowerCase(),
    );
  });
  return [for (final entry in ranked.take(limit)) entry.item];
}

/// The recipient being typed in an address field holding [text] with the
/// cursor at [cursor]: everything after the last comma or semicolon before
/// the cursor, up to the next one.
({int start, int end, String query}) recipientTokenAt(String text, int cursor) {
  final at = cursor < 0 || cursor > text.length ? text.length : cursor;
  final before = text.substring(0, at);
  final start = math.max(before.lastIndexOf(','), before.lastIndexOf(';')) + 1;
  final after = RegExp(r'[,;]').firstMatch(text.substring(at));
  final end = after == null ? text.length : at + after.start;
  return (start: start, end: end, query: before.substring(start).trim());
}

/// [text] with the recipient typed at [cursor] replaced by [recipient],
/// followed by a separator when it is the last one, and the cursor placed
/// after it.
({String text, int cursor}) replaceRecipientToken(
  String text,
  int cursor,
  String recipient,
) {
  final token = recipientTokenAt(text, cursor);
  final prefix = text.substring(0, token.start).trimRight();
  final rest = text.substring(token.end);
  final head = prefix.isEmpty ? recipient : '$prefix $recipient';
  if (rest.trim().isEmpty) {
    final value = '$head; ';
    return (text: value, cursor: value.length);
  }
  return (text: '$head$rest', cursor: head.length);
}

/// The addresses, lowercase, already in an address field holding [text],
/// leaving out the one being typed at [cursor].
Set<String> recipientsOutsideToken(String text, int cursor) {
  final token = recipientTokenAt(text, cursor);
  final others =
      '${text.substring(0, token.start)},${text.substring(token.end)}';
  return {
    for (final recipient in parseRecipientList(others))
      recipientAddress(recipient).toLowerCase(),
  };
}

List<RecipientSuggestion> _newestFirst(
  Iterable<RecipientSuggestion> suggestions,
) => suggestions.toList()
  ..sort((a, b) {
    final byTime = b.lastUsedMs.compareTo(a.lastUsedMs);
    return byTime != 0 ? byTime : b.uses.compareTo(a.uses);
  });
