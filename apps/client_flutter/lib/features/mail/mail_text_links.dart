import '../workspace/web_links.dart';

/// Tags and comments of a mail body; the text lies between them.
final _markup = RegExp(r'<!--[\s\S]*?-->|<[^>]*>');

final _tagName = RegExp(r'^<\s*(/?)\s*([a-zA-Z][a-zA-Z0-9-]*)');

/// Elements whose text must not become a link: existing links, and text
/// that is not shown.
const _keptAsText = {'a', 'head', 'script', 'style', 'textarea', 'title'};

/// Escaped characters that end a web address, such as the brackets of
/// `<https://…>` in a plain-text mail.
final _addressBoundary = RegExp(
  r'&(?:lt|gt|quot|nbsp|#0*39|#x0*27);',
  caseSensitive: false,
);

final _mayHoldAddress = RegExp(r'https?://|www\.', caseSensitive: false);

/// Recently linked bodies, oldest first; the reading pane rebuilds often.
final _linkified = <String, String>{};
const _cachedBodies = 8;

/// Turns the web addresses written as text in a mail body into links.
///
/// Plain-text mails reach the reading pane as HTML without links, so their
/// addresses could not be clicked. Text inside existing links and in hidden
/// elements stays as it is; the markup itself is not changed.
String linkifyMailText(String html) {
  if (!html.contains(_mayHoldAddress)) return html;
  if (_linkified.remove(html) case final known?) {
    return _linkified[html] = known;
  }

  final result = StringBuffer();
  final open = <String, int>{};
  var position = 0;
  for (final tag in _markup.allMatches(html)) {
    _writeText(
      result,
      html.substring(position, tag.start),
      linkable: open.isEmpty,
    );
    final markup = tag[0]!;
    result.write(markup);
    _track(open, markup);
    position = tag.end;
  }
  _writeText(result, html.substring(position), linkable: open.isEmpty);

  final linked = result.toString();
  _linkified[html] = linked;
  if (_linkified.length > _cachedBodies) {
    _linkified.remove(_linkified.keys.first);
  }
  return linked;
}

void _track(Map<String, int> open, String markup) {
  final match = _tagName.firstMatch(markup);
  if (match == null) return;
  final name = match[2]!.toLowerCase();
  if (!_keptAsText.contains(name)) return;
  if (match[1]!.isNotEmpty) {
    final depth = (open[name] ?? 0) - 1;
    if (depth > 0) {
      open[name] = depth;
    } else {
      open.remove(name);
    }
  } else if (!markup.endsWith('/>')) {
    open[name] = (open[name] ?? 0) + 1;
  }
}

void _writeText(StringBuffer result, String text, {required bool linkable}) {
  if (!linkable || !text.contains(_mayHoldAddress)) {
    result.write(text);
    return;
  }
  var position = 0;
  for (final boundary in _addressBoundary.allMatches(text)) {
    _writeLinks(result, text.substring(position, boundary.start));
    result.write(boundary[0]);
    position = boundary.end;
  }
  _writeLinks(result, text.substring(position));
}

void _writeLinks(StringBuffer result, String text) {
  var position = 0;
  for (final link in findWebLinks(text)) {
    result
      ..write(text.substring(position, link.start))
      ..write('<a href="${link.url}">')
      ..write(text.substring(link.start, link.end))
      ..write('</a>');
    position = link.end;
  }
  result.write(text.substring(position));
}
