import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// Full text of a message for quoting it in a reply or forward.
///
/// Uses the message's plain-text part when it has one; otherwise the text
/// of its HTML body with paragraphs and line breaks kept. Only if both are
/// empty does it fall back to [preview], which is shortened for the list.
String quoteText({
  required String plainText,
  required String html,
  required String preview,
}) {
  final plain = _tidy(plainText);
  if (plain.isNotEmpty) return plain;
  final fromHtml = htmlAsText(html);
  if (fromHtml.isNotEmpty) return fromHtml;
  return preview.trim();
}

/// Readable text of [html]: block elements and `<br>` become line breaks,
/// scripts, styles and hidden elements are dropped, and runs of blank lines
/// shrink to one.
String htmlAsText(String html) {
  if (html.trim().isEmpty) return '';
  final document = html_parser.parse(html);
  final root = document.body ?? document.documentElement;
  if (root == null) return '';
  final out = StringBuffer();
  void walk(dom.Node node) {
    if (node is dom.Text) {
      out.write(node.text.replaceAll(_whitespace, ' '));
      return;
    }
    if (node is! dom.Element) return;
    final tag = node.localName ?? '';
    if (_skippedTags.contains(tag) || _isHidden(node)) return;
    if (tag == 'br') {
      out.write('\n');
      return;
    }
    final block = _blockTags.contains(tag);
    if (block) out.write('\n');
    if (tag == 'li') out.write('• ');
    for (final child in node.nodes) {
      walk(child);
    }
    if (tag == 'td' || tag == 'th') out.write(' ');
    if (block) out.write('\n');
  }

  walk(root);
  return _tidy(out.toString());
}

String _tidy(String text) => text
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll(' ', ' ')
    .split('\n')
    .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
    .join('\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

bool _isHidden(dom.Element element) {
  final style = (element.attributes['style'] ?? '').toLowerCase();
  return element.attributes.containsKey('hidden') ||
      RegExp(r'display\s*:\s*none').hasMatch(style);
}

final _whitespace = RegExp(r'\s+');

const _skippedTags = {'head', 'script', 'style', 'title', 'template'};

const _blockTags = {
  'address',
  'article',
  'aside',
  'blockquote',
  'center',
  'div',
  'dl',
  'dt',
  'dd',
  'footer',
  'form',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'header',
  'hr',
  'li',
  'main',
  'nav',
  'ol',
  'p',
  'pre',
  'section',
  'table',
  'tr',
  'ul',
};
