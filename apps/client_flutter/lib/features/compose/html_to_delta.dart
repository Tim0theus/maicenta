import 'dart:math';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import 'compose_images.dart';

/// Text of a message for the composer, see [htmlToQuillDelta].
typedef ComposeContent = ({
  List<Map<String, dynamic>> operations,

  /// Whether the editor cannot show parts of the message as they were:
  /// tables with columns, or images that are not part of the message.
  bool simplified,
});

/// Converts the sanitized HTML of a message into Quill Delta, so a reply,
/// forward or draft starts with the formatting of the message.
///
/// Covers what `composeEmailHtml` writes, so text written in MAICENTA comes
/// back as it was, and maps other HTML to the closest of it: headings become
/// large bold text, quotes indented text, and table rows lines of text.
/// Images are kept if the message carries them itself, up to
/// [maxImageBytes] together; nothing is loaded from the web.
///
/// Gives `null` for HTML without any formatting made from a plain-text
/// message, and for HTML without content: the plain text serves better then.
ComposeContent? htmlToQuillDelta(
  String html, {
  int maxImageBytes = 18 * 1024 * 1024,
}) {
  if (html.trim().isEmpty) return null;
  final body = html_parser.parse(html).body;
  if (body == null) return null;
  if (body.querySelectorAll('*').every((node) => node.localName == 'br')) {
    return null;
  }
  final converter = _Converter(maxImageBytes);
  converter.children(body, const _Style());
  final operations = converter.finish();
  if (operations.isEmpty) return null;
  return (operations: operations, simplified: converter.simplified);
}

/// Formatting in effect at one place of the HTML.
class _Style {
  const _Style({
    this.inline = const {},
    this.fontSize,
    this.preformatted = false,
    this.align,
    this.indent = 0,
    this.listDepth = 0,
    this.listType,
    this.inItem = false,
  });

  /// Quill attributes of text, apart from its size.
  final Map<String, dynamic> inline;

  /// Font size in CSS pixels where the message sets one.
  final double? fontSize;
  final bool preformatted;
  final String? align;
  final int indent;
  final int listDepth;
  final String? listType;
  final bool inItem;

  _Style copyWith({
    Map<String, dynamic>? inline,
    double? fontSize,
    bool? preformatted,
    int? indent,
    int? listDepth,
    String? listType,
    bool? inItem,
  }) => _Style(
    inline: inline ?? this.inline,
    fontSize: fontSize ?? this.fontSize,
    preformatted: preformatted ?? this.preformatted,
    align: align,
    indent: indent ?? this.indent,
    listDepth: listDepth ?? this.listDepth,
    listType: listType ?? this.listType,
    inItem: inItem ?? this.inItem,
  );

  _Style aligned(String? value) => _Style(
    inline: inline,
    fontSize: fontSize,
    preformatted: preformatted,
    align: value,
    indent: indent,
    listDepth: listDepth,
    listType: listType,
    inItem: inItem,
  );

  Map<String, dynamic> get textAttributes {
    final size = switch (fontSize) {
      null => null,
      < 12 => 'small',
      <= 16 => null,
      <= 22 => 'large',
      _ => 'huge',
    };
    return size == null ? inline : {...inline, 'size': size};
  }
}

class _Line {
  _Line(this.attributes, {required this.preformatted, required this.setApart});

  final Map<String, dynamic> attributes;
  final bool preformatted;

  /// Whether an empty line belongs in front of it.
  final bool setApart;
  final List<Map<String, dynamic>> operations = [];

  bool get isBlank => operations.every((operation) {
    final inserted = operation['insert'];
    return inserted is String && inserted.trim().isEmpty;
  });
}

class _Converter {
  _Converter(this.maxImageBytes);

  final int maxImageBytes;
  bool simplified = false;

  final List<_Line> _lines = [];
  _Line? _line;

  /// Space the blocks around the next line leave in front of it, in pixels.
  double _gap = 0;

  /// Bullet or number the next line starts with.
  String? _marker;

  final Set<String> _images = {};
  int _imageBytes = 0;

  /// From this distance on, two paragraphs get an empty line in between;
  /// the composer itself separates its lines by 8 pixels.
  static const _emptyLineGap = 12.0;

  void children(dom.Node node, _Style style) {
    for (final child in node.nodes) {
      if (child is dom.Text) {
        _text(child.text, style);
      } else if (child is dom.Element) {
        _element(child, style);
      }
    }
  }

  List<Map<String, dynamic>> finish() {
    _endLine();
    while (_lines.isNotEmpty && _lines.last.isBlank) {
      _lines.removeLast();
    }
    final start = _lines.indexWhere((line) => !line.isBlank);
    if (start < 0) return const [];
    return [
      for (final line in _lines.skip(start)) ...[
        ...line.operations,
        {
          'insert': '\n',
          if (line.attributes.isNotEmpty) 'attributes': line.attributes,
        },
      ],
    ];
  }

  void _element(dom.Element element, _Style outer) {
    final tag = element.localName ?? '';
    if (_skippedTags.contains(tag)) return;
    final css = _declarations(element.attributes['style']);
    if (element.attributes.containsKey('hidden') ||
        css['display'] == 'none' ||
        _isZero(css['max-height'])) {
      return;
    }
    switch (tag) {
      case 'br':
        _breakLine(outer);
        return;
      case 'img':
        _image(element, css, outer);
        return;
      case 'hr':
        _endLine();
        _write('_' * 32, const _Style(preformatted: true));
        _endLine();
        return;
    }

    var style = _inlineStyle(element, tag, css, outer);
    final display = css['display'];
    final block =
        display == 'block' ||
        display == 'list-item' ||
        (_blockTags.contains(tag) && !(display ?? '').startsWith('inline'));
    if (!block) {
      children(element, style);
      return;
    }

    _endLine();
    final size = style.fontSize ?? _defaultFontSize;
    final margins = _margins(css, size);
    final spaced = _spacedTags.contains(tag) && outer.listDepth == 0;
    final standard = spaced ? 16.0 : 0.0;
    if (outer.listDepth == 0) {
      _gap = max(_gap, margins.top ?? standard);
    }

    style = style.aligned(_alignment(element, tag, css, outer.align));
    var indent = style.indent;
    if (tag == 'blockquote') {
      indent += max(1, _indentLevels(margins.left));
    } else if (!_tableTags.contains(tag) && tag != 'ul' && tag != 'ol') {
      indent += _indentLevels(margins.left);
    }
    style = style.copyWith(indent: min(indent, 8));

    if (tag == 'ul' || tag == 'ol') {
      children(
        element,
        style.copyWith(
          // Lines of the item around it are indented by one level already.
          indent: min(style.indent + (outer.listDepth > 0 ? 1 : 0), 8),
          listDepth: outer.listDepth + 1,
          listType: tag == 'ol' ? 'ordered' : 'bullet',
          inItem: false,
        ),
      );
    } else if (tag == 'li') {
      _marker = style.listType ?? 'bullet';
      children(element, style.copyWith(inItem: true));
      _endLine();
      _marker = null;
    } else if (tag == 'tr') {
      _row(element, style);
    } else {
      children(element, style);
    }

    _endLine();
    if (outer.listDepth == 0) {
      _gap = max(_gap, margins.bottom ?? standard);
    }
  }

  /// A table row: short cells side by side on one line, others below each
  /// other.
  void _row(dom.Element row, _Style style) {
    final cells = row.children
        .where((cell) => cell.localName == 'td' || cell.localName == 'th')
        .where(
          (cell) =>
              cell.text.trim().isNotEmpty || cell.querySelector('img') != null,
        )
        .toList();
    if (cells.length > 1) simplified = true;
    final sideBySide =
        cells.length > 1 &&
        cells.every(
          (cell) => cell
              .querySelectorAll('*')
              .every(
                (node) =>
                    !_blockTags.contains(node.localName) &&
                    node.localName != 'br' &&
                    node.localName != 'img',
              ),
        );
    if (!sideBySide) {
      children(row, style);
      return;
    }
    for (final (index, cell) in cells.indexed) {
      if (index > 0) _write('\t', style);
      children(
        cell,
        _inlineStyle(
          cell,
          cell.localName!,
          _declarations(cell.attributes['style']),
          style,
        ),
      );
    }
  }

  void _text(String text, _Style style) {
    // Preheaders and spacers hide text this way.
    if ((style.fontSize ?? _defaultFontSize) < 2) return;
    if (style.preformatted) {
      final parts = text
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .split('\n');
      for (final (index, part) in parts.indexed) {
        if (index > 0) _breakLine(style);
        if (part.isNotEmpty) _write(part.replaceAll('\u00a0', ' '), style);
      }
      return;
    }
    var collapsed = text.replaceAll(_collapsible, ' ');
    if (collapsed.startsWith(' ') && _atSpace) {
      collapsed = collapsed.substring(1);
    }
    if (collapsed.isEmpty) return;
    _write(collapsed.replaceAll('\u00a0', ' '), style);
  }

  /// Whether a space here would not be visible.
  bool get _atSpace {
    final operations = _line?.operations;
    if (operations == null || operations.isEmpty) return true;
    final last = operations.last['insert'];
    return last is String && (last.endsWith(' ') || last.endsWith('\t'));
  }

  void _image(dom.Element element, Map<String, String> css, _Style style) {
    int? pixels(String name) {
      final value =
          _length(css[name], _defaultFontSize) ??
          double.tryParse(
            (element.attributes[name] ?? '').replaceFirst('px', ''),
          );
      return value == null || value < 0 || value > 4096 ? null : value.round();
    }

    final width = pixels('width');
    final height = pixels('height');
    // Tracking pixels and spacers.
    if ((width != null && width <= 2) || (height != null && height <= 2)) {
      return;
    }
    final source = element.attributes['src'] ?? '';
    final image = decodeComposeImage(source);
    if (image == null) {
      simplified = true;
      return;
    }
    if (!_images.contains(source)) {
      if (_images.length >= maxComposeImages ||
          image.bytes.length > maxComposeImageBytes ||
          _imageBytes + image.bytes.length > maxImageBytes) {
        simplified = true;
        return;
      }
      _images.add(source);
      _imageBytes += image.bytes.length;
    }
    final attributes = {
      if (width != null)
        'width': '$width'
      else if (height != null)
        'height': '$height',
      'link': ?style.inline['link'],
    };
    _currentLine(style).operations.add({
      'insert': {'image': source},
      if (attributes.isNotEmpty) 'attributes': attributes,
    });
  }

  void _write(String text, _Style style) {
    final line = _currentLine(style);
    final attributes = style.textAttributes;
    final last = line.operations.lastOrNull;
    if (last != null &&
        last['insert'] is String &&
        _sameAttributes(last['attributes'], attributes)) {
      last['insert'] = '${last['insert']}$text';
      return;
    }
    line.operations.add({
      'insert': text,
      if (attributes.isNotEmpty) 'attributes': attributes,
    });
  }

  _Line _currentLine(_Style style) {
    final current = _line;
    if (current != null) return current;
    final setApart = _gap >= _emptyLineGap;
    _gap = 0;
    final marker = _marker;
    _marker = null;
    // Further lines of a list item stand below its text.
    final continued = style.inItem && marker == null ? 1 : 0;
    final indent = min(style.indent + continued, 8);
    return _line = _Line(
      {
        'list': ?marker,
        'align': ?style.align,
        if (indent > 0) 'indent': indent,
      },
      preformatted: style.preformatted,
      setApart: setApart,
    );
  }

  /// Ends the line at a `<br>`, which may leave an empty one.
  void _breakLine(_Style style) {
    if (_line == null) {
      _gap = 0;
      _currentLine(style);
    }
    _endLine();
  }

  void _endLine() {
    final line = _line;
    if (line == null) return;
    _line = null;
    if (!line.preformatted && line.operations.isNotEmpty) {
      final last = line.operations.last;
      if (last['insert'] case final String text) {
        final trimmed = text.trimRight();
        if (trimmed.isEmpty) {
          line.operations.removeLast();
        } else {
          last['insert'] = trimmed;
        }
      }
    }
    if (line.setApart &&
        !line.isBlank &&
        _lines.isNotEmpty &&
        !_lines.last.isBlank) {
      _lines.add(_Line(const {}, preformatted: false, setApart: false));
    }
    _lines.add(line);
  }
}

const _defaultFontSize = 16.0;

/// White space HTML shows as one space; not the non-breaking one.
final _collapsible = RegExp(r'[ \t\r\n\f]+');

const _skippedTags = {
  'head',
  'script',
  'style',
  'title',
  'template',
  'noscript',
};

const _tableTags = {
  'table',
  'thead',
  'tbody',
  'tfoot',
  'tr',
  'td',
  'th',
  'caption',
};

const _blockTags = {
  ..._tableTags,
  'address',
  'article',
  'aside',
  'blockquote',
  'center',
  'dd',
  'div',
  'dl',
  'dt',
  'fieldset',
  'figure',
  'footer',
  'form',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'header',
  'li',
  'main',
  'nav',
  'ol',
  'p',
  'pre',
  'section',
  'ul',
};

/// Blocks a browser sets apart from the text around them.
const _spacedTags = {
  'blockquote',
  'dl',
  'figure',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'ol',
  'p',
  'pre',
  'ul',
};

const _headingSizes = {
  'h1': 2.0,
  'h2': 1.5,
  'h3': 1.17,
  'h4': 1.0,
  'h5': 0.83,
  'h6': 0.67,
};

bool _sameAttributes(Object? left, Map<String, dynamic> right) {
  final other = left is Map ? left : const {};
  return other.length == right.length &&
      right.entries.every((entry) => other[entry.key] == entry.value);
}

Map<String, String> _declarations(String? style) {
  if (style == null || style.isEmpty) return const {};
  final result = <String, String>{};
  for (final declaration in style.split(';')) {
    final colon = declaration.indexOf(':');
    if (colon <= 0) continue;
    result[declaration.substring(0, colon).trim().toLowerCase()] = declaration
        .substring(colon + 1)
        .replaceFirst(RegExp(r'\s*!important\s*$', caseSensitive: false), '')
        .trim();
  }
  if (result['display'] case final display?) {
    result['display'] = display.toLowerCase();
  }
  return result;
}

_Style _inlineStyle(
  dom.Element element,
  String tag,
  Map<String, String> css,
  _Style outer,
) {
  final inline = Map<String, dynamic>.of(outer.inline);
  void set(String key, Object? value) {
    if (value == null) {
      inline.remove(key);
    } else {
      inline[key] = value;
    }
  }

  final parentSize = outer.fontSize ?? _defaultFontSize;
  double? size;
  var preformatted = outer.preformatted;
  switch (tag) {
    case 'b' || 'strong' || 'th' || 'dt':
      set('bold', true);
    case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
      set('bold', true);
      size = parentSize * _headingSizes[tag]!;
    case 'i' || 'em' || 'cite' || 'var' || 'dfn' || 'address':
      set('italic', true);
    case 'u' || 'ins':
      set('underline', true);
    case 's' || 'strike' || 'del':
      set('strike', true);
    case 'small':
      size = parentSize / 1.2;
    case 'big':
      size = parentSize * 1.2;
    case 'mark':
      set('background', '#ffff00');
    case 'pre' || 'code' || 'tt' || 'kbd' || 'samp':
      set('font', 'Courier New');
      if (tag == 'pre') preformatted = true;
    case 'font':
      set('font', _fontFamily(element.attributes['face']) ?? inline['font']);
      size = _fontTagSize(element.attributes['size']);
    case 'a':
      final link = element.attributes['href']?.trim();
      final uri = link == null ? null : Uri.tryParse(link);
      if (uri != null &&
          const {'http', 'https', 'mailto'}.contains(uri.scheme)) {
        set('link', link);
      }
  }

  switch (css['font-weight']?.toLowerCase()) {
    case 'bold' || 'bolder' || '600' || '700' || '800' || '900':
      set('bold', true);
    case 'normal' || 'lighter' || '100' || '200' || '300' || '400' || '500':
      set('bold', null);
  }
  switch (css['font-style']?.toLowerCase()) {
    case 'italic' || 'oblique':
      set('italic', true);
    case 'normal':
      set('italic', null);
  }
  final decoration = css['text-decoration']?.toLowerCase() ?? '';
  if (decoration.contains('underline')) set('underline', true);
  if (decoration.contains('line-through')) set('strike', true);
  if (_fontFamily(css['font-family']) case final font?) set('font', font);
  size = _fontSize(css['font-size'], parentSize) ?? size;

  // Only text on a background of its own keeps it; the editor has no
  // colored blocks or cells.
  if (!_blockTags.contains(tag)) {
    final background = _parseColor(css['background-color']);
    if (background != null) {
      final white = background.every((channel) => channel >= 0xf0);
      set('background', white ? null : _hex(background));
    }
  }
  final color = _parseColor(
    css['color'] ?? (tag == 'font' ? element.attributes['color'] : null),
  );
  if (color != null) set('color', _isTextColor(color) ? null : _hex(color));
  if (_isLight(color) && inline.containsKey('background')) {
    set('color', _hex(color!));
  }

  switch (css['white-space']?.toLowerCase()) {
    case 'pre' || 'pre-wrap' || 'pre-line' || 'break-spaces':
      preformatted = true;
    case 'normal' || 'nowrap':
      preformatted = false;
  }
  return outer.copyWith(
    inline: inline,
    fontSize: size,
    preformatted: preformatted,
  );
}

/// Black, near-black and near-white text takes the color of the editor:
/// the former is the usual color of mail text, hard to read on a dark
/// window; the latter stands on a colored area the editor does not have.
bool _isTextColor(List<int> color) =>
    _isLight(color) ||
    (color.reduce(max) <= 0x48 && color.reduce(max) - color.reduce(min) <= 16);

bool _isLight(List<int>? color) =>
    color != null && color.every((channel) => channel >= 0xf0);

String _hex(List<int> color) =>
    '#${color.map((c) => c.toRadixString(16).padLeft(2, '0')).join()}';

const _namedColors = {
  'black': [0, 0, 0],
  'white': [255, 255, 255],
  'red': [255, 0, 0],
  'green': [0, 128, 0],
  'blue': [0, 0, 255],
  'yellow': [255, 255, 0],
  'orange': [255, 165, 0],
  'purple': [128, 0, 128],
  'gray': [128, 128, 128],
  'grey': [128, 128, 128],
  'silver': [192, 192, 192],
  'navy': [0, 0, 128],
  'teal': [0, 128, 128],
  'maroon': [128, 0, 0],
  'olive': [128, 128, 0],
  'lime': [0, 255, 0],
  'aqua': [0, 255, 255],
  'cyan': [0, 255, 255],
  'fuchsia': [255, 0, 255],
  'magenta': [255, 0, 255],
};

/// Red, green and blue of a CSS color; `null` for one that is unknown or
/// fully transparent.
List<int>? _parseColor(String? value) {
  if (value == null) return null;
  final text = value.trim().toLowerCase();
  if (_namedColors[text] case final named?) return named;
  if (RegExp(r'^#[0-9a-f]+$').hasMatch(text)) {
    var hex = text.substring(1);
    if (hex.length == 3 || hex.length == 4) {
      hex = hex.split('').map((digit) => '$digit$digit').join();
    }
    if (hex.length != 6 && hex.length != 8) return null;
    if (hex.length == 8 && hex.endsWith('00')) return null;
    return [
      for (var index = 0; index < 6; index += 2)
        int.parse(hex.substring(index, index + 2), radix: 16),
    ];
  }
  final match = RegExp(
    r'^rgba?\(\s*(\d+)[\s,]+(\d+)[\s,]+(\d+)\s*(?:[,/]\s*([\d.]+)(%?)\s*)?\)$',
  ).firstMatch(text);
  if (match == null) return null;
  if (match.group(4) case final alpha? when double.tryParse(alpha) == 0) {
    return null;
  }
  return [
    for (var group = 1; group <= 3; group += 1)
      min(int.tryParse(match.group(group)!) ?? 255, 255),
  ];
}

/// First family of a CSS font list, if the editor can name it.
String? _fontFamily(String? value) {
  if (value == null) return null;
  final family = value
      .split(',')
      .first
      .replaceAll(RegExp('["\']'), '')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
  if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9 _-]{0,79}$').hasMatch(family) ||
      const {
        'inherit',
        'initial',
        'unset',
        'system-ui',
      }.contains(family.toLowerCase())) {
    return null;
  }
  return family;
}

double? _fontTagSize(String? value) {
  final size = value?.trim();
  if (size == null || size.isEmpty) return null;
  final number = int.tryParse(size);
  if (number == null) return null;
  final step = size.startsWith('+') || size.startsWith('-')
      ? 3 + number
      : number;
  return const [10.0, 13.0, 16.0, 18.0, 24.0, 32.0, 48.0][step.clamp(1, 7) - 1];
}

double? _fontSize(String? value, double parent) {
  final text = value?.trim().toLowerCase();
  if (text == null) return null;
  final named = switch (text) {
    'xx-small' => 9.0,
    'x-small' => 10.0,
    'small' => 13.0,
    'medium' => 16.0,
    'large' => 18.0,
    'x-large' => 24.0,
    'xx-large' => 32.0,
    'smaller' => parent / 1.2,
    'larger' => parent * 1.2,
    _ => null,
  };
  if (named != null) return named;
  if (text.endsWith('%')) {
    final percent = double.tryParse(text.substring(0, text.length - 1));
    return percent == null ? null : parent * percent / 100;
  }
  return _length(text, parent);
}

/// A CSS length in pixels; `null` for percentages, `auto` and the like.
double? _length(String? value, double fontSize) {
  final match = RegExp(
    r'^([+-]?(?:\d+\.?\d*|\.\d+))(px|pt|pc|em|rem|ex|ch|in|cm|mm)?$',
  ).firstMatch(value?.trim().toLowerCase() ?? '');
  if (match == null) return null;
  final number = double.parse(match.group(1)!);
  return switch (match.group(2)) {
    'px' => number,
    'pt' => number * 4 / 3,
    'pc' => number * 16,
    'em' => number * fontSize,
    'rem' => number * _defaultFontSize,
    'ex' || 'ch' => number * fontSize / 2,
    'in' => number * 96,
    'cm' => number * 96 / 2.54,
    'mm' => number * 96 / 25.4,
    _ => number == 0 ? 0 : null,
  };
}

bool _isZero(String? value) => _length(value, _defaultFontSize) == 0;

({double? top, double? bottom, double? left}) _margins(
  Map<String, String> css,
  double fontSize,
) {
  double? top;
  double? bottom;
  double? left;
  if (css['margin'] case final margin?) {
    final parts = margin.split(RegExp(r'\s+'));
    double? at(int index) => _length(parts[index], fontSize);
    top = at(0);
    bottom = at(parts.length > 2 ? 2 : 0);
    left = at(switch (parts.length) {
      1 => 0,
      2 || 3 => 1,
      _ => 3,
    });
  }
  return (
    top: _length(css['margin-top'], fontSize) ?? top,
    bottom: _length(css['margin-bottom'], fontSize) ?? bottom,
    left: _length(css['margin-left'], fontSize) ?? left,
  );
}

/// Steps of indentation, 30 pixels each as the composer writes them.
int _indentLevels(double? margin) =>
    margin == null || margin < 20 ? 0 : (margin / 30).round().clamp(1, 8);

String? _alignment(
  dom.Element element,
  String tag,
  Map<String, String> css,
  String? inherited,
) {
  final value =
      (css['text-align'] ??
              (tag == 'center'
                  ? 'center'
                  // Aligns the table itself, not the text in it.
                  : tag == 'table'
                  ? null
                  : element.attributes['align']))
          ?.toLowerCase();
  return switch (value) {
    'center' || 'right' || 'justify' => value,
    'end' => 'right',
    'left' || 'start' => null,
    _ => inherited,
  };
}
