import 'package:flutter/foundation.dart';

/// A web address inside plain text.
@immutable
class TextLink {
  const TextLink({required this.start, required this.end, required this.url});

  /// Where the address starts and ends in the text.
  final int start;
  final int end;

  /// The address to open; `www.` addresses get `https://`.
  final String url;

  @override
  bool operator ==(Object other) =>
      other is TextLink &&
      other.start == start &&
      other.end == end &&
      other.url == url;

  @override
  int get hashCode => Object.hash(start, end, url);

  @override
  String toString() => 'TextLink($start, $end, $url)';
}

final _webAddress = RegExp(
  r'''(?:https?://|www\.)[^\s<>"'`]+''',
  caseSensitive: false,
);

/// Characters that end a sentence rather than an address.
const _trailing = '.,;:!?\'"';

/// The web addresses in [text], such as the meeting links of an invitation.
/// Addresses in angle brackets, as Outlook writes them after a link text
/// (`Hilfe<https://…>`), are found as well.
List<TextLink> findWebLinks(String text) {
  final links = <TextLink>[];
  for (final match in _webAddress.allMatches(text)) {
    var end = match.end;
    while (end > match.start) {
      final last = text[end - 1];
      final unbalancedBracket =
          (last == ')' || last == ']' || last == '}') &&
          !_opensBracket(text.substring(match.start, end - 1), last);
      if (!_trailing.contains(last) && !unbalancedBracket) break;
      end--;
    }
    final address = text.substring(match.start, end);
    if (!address.contains('.', address.startsWith('www.') ? 4 : 0)) continue;
    final url = address.toLowerCase().startsWith('www.')
        ? 'https://$address'
        : address;
    if (Uri.tryParse(url) == null) continue;
    links.add(TextLink(start: match.start, end: end, url: url));
  }
  return links;
}

bool _opensBracket(String before, String closing) {
  final opening = switch (closing) {
    ')' => '(',
    ']' => '[',
    _ => '{',
  };
  return opening.allMatches(before).length > closing.allMatches(before).length;
}
