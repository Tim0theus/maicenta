import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' show parseFragment;

import '../../app_theme.dart';
import '../../l10n/l10n.dart';

/// Matches the inert scheme emitted by the Rust renderer for remote images.
///
/// The original HTTP(S) URL is percent encoded. It remains locally available
/// for an explicit user action, but cannot trigger a network request by itself.
const blockedRemoteImageScheme = 'maicenta-blocked-image:';

bool hasBlockedRemoteImages(String html) =>
    html.contains(blockedRemoteImageScheme);

/// Detects image elements from older cache entries where the renderer removed
/// the source URL completely. Re-fetching the MIME body can upgrade them to an
/// inert, explicitly loadable reference.
bool hasUnresolvedMessageImages(String html) {
  final sourceAttribute = RegExp(r'\bsrc\s*=', caseSensitive: false);
  return RegExp(
    r'<img\b[^>]*>',
    caseSensitive: false,
  ).allMatches(html).any((match) => !sourceAttribute.hasMatch(match.group(0)!));
}

/// Returns whether the cached body contains text a user can actually read.
///
/// This deliberately ignores image alternative attributes. It lets the UI
/// recognize old image-only messages whose remote sources were removed before
/// the inert URL scheme was introduced and offer an IMAP refresh for them.
bool hasDisplayableMessageText(String html, String plainText) {
  if (plainText.trim().isNotEmpty) return true;
  final visible = html
      .replaceAll(RegExp(r'<!--[\s\S]*?-->'), ' ')
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'&(nbsp|zwnj|zwj);', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'&#(160|8204|8205);'), ' ')
      .replaceAll(RegExp(r'\s+'), '')
      .trim();
  return visible.isNotEmpty;
}

/// Loosens the size limits of tables so the HTML renderer gives them the
/// width a browser would.
///
/// Mail layouts often center a card in a table limited by `max-width`, with
/// narrow spacer cells beside the content (Google's account alerts, many
/// newsletters). The renderer then shrinks the content column to a few
/// pixels, and the text runs down the pane letter by letter. Dropping
/// `min-width` and allowing tables with a `max-width` to shrink to zero lets
/// them take the available width up to their maximum again.
///
/// Other elements keep their limits, but a `min-width` above the
/// `max-width` wins over it as in a browser (see [_minimumOverMaximum]), and
/// table cells stay cells (see [_cellsStayCells]) and spacer cells keep
/// their width (see [fixSpacerCellWidths]).
String relaxMailTableSizing(String html) => _cellsStayCells(
  _minimumOverMaximum(
    _relaxTableLimits(fixSpacerCellWidths(flattenDeepMailTables(html))),
  ),
);

/// Single-column tables nested this deep are shown as blocks, see
/// [flattenDeepMailTables].
const deepestMailTable = 6;

/// Tables still nested this deep after that stack their cells.
const deepestMailTableWithColumns = 12;

final _tableTag = RegExp('<table', caseSensitive: false);

/// Recently flattened bodies, oldest first; the reading pane rebuilds often.
final _flattened = <String, String>{};

/// Shows single-column tables nested [deepestMailTable] levels deep or
/// deeper as blocks.
///
/// The HTML renderer lays out each table at least twice, once to measure
/// its cells and once for real, so every level of nesting multiplies the
/// work below it. Newsletters nest layout tables twenty levels deep, almost
/// all of them wrappers of one cell for spacing, borders and backgrounds; a
/// block shows those the same way. Tables with several columns stay tables,
/// so their cells keep sharing the row, unless they are still nested
/// [deepestMailTableWithColumns] levels deep: such a mail would take minutes
/// to show, so their cells are stacked instead.
String flattenDeepMailTables(String html) {
  if (_tableTag.allMatches(html).length <= deepestMailTable) return html;
  if (_flattened.remove(html) case final known?) {
    return _flattened[html] = known;
  }
  final fragment = parseFragment(html);
  final deep = [
    for (final table in fragment.querySelectorAll('table'))
      if (_tableDepth(table) >= deepestMailTable)
        if (_singleColumnRows(table) case final rows?) (table, rows),
  ];
  for (final (table, rows) in deep) {
    _flattenTable(table, rows);
  }
  final deepest = [
    for (final table in fragment.querySelectorAll('table'))
      if (_tableDepth(table) >= deepestMailTableWithColumns)
        (table, _cellsByRow(table)),
  ];
  for (final (table, cells) in deepest) {
    _flattenTable(table, cells);
  }
  final flattened = deep.isEmpty && deepest.isEmpty ? html : fragment.outerHtml;
  _flattened[html] = flattened;
  if (_flattened.length > 8) _flattened.remove(_flattened.keys.first);
  return flattened;
}

/// A cell with a `width` attribute in pixels.
final _cellWithWidth = RegExp(
  r'<t[dh]\b[^>]*\bwidth\s*=\s*["\x27]?\d',
  caseSensitive: false,
);

/// Recently processed bodies for [fixSpacerCellWidths], oldest first.
final _spacersFixed = <String, String>{};

/// Gives cells whose content fits their `width` attribute that width as a
/// style.
///
/// Mail layouts put narrow spacer cells beside their content, such as
/// `<td width="22">&nbsp;</td>` in Google's mails. The HTML renderer
/// measures such a cell at the full width of its table, as if it held text,
/// and shares the row in proportion: the content in the middle got less
/// than half of the row and the text broke after every few letters. A
/// width in the style is kept. A wider image widens the cell, as in a
/// browser; cells with text or content of unknown width keep only the
/// attribute, since a browser lets them grow.
String fixSpacerCellWidths(String html) {
  if (!_cellWithWidth.hasMatch(html)) return html;
  if (_spacersFixed.remove(html) case final known?) {
    return _spacersFixed[html] = known;
  }
  final fragment = parseFragment(html);
  var changed = false;
  for (final cell in fragment.querySelectorAll('td, th')) {
    final width = _pixels(cell.attributes['width']);
    if (width == null || width <= 0) continue;
    final style = cell.attributes['style'] ?? '';
    if (style.split(';').any(_cssProperty('width').hasMatch)) continue;
    final contentWidth = _blankContentWidth(cell);
    if (contentWidth == null) continue;
    _addStyle(cell, 'width:${_cssNumber(max(width, contentWidth))}px');
    changed = true;
  }
  final fixed = changed ? fragment.outerHtml : html;
  _spacersFixed[html] = fixed;
  if (_spacersFixed.length > 8) _spacersFixed.remove(_spacersFixed.keys.first);
  return fixed;
}

double? _pixels(String? value) {
  final match = RegExp(
    r'^\s*(\d+(?:\.\d+)?)\s*(?:px)?\s*$',
    caseSensitive: false,
  ).firstMatch(value ?? '');
  return match == null ? null : double.parse(match[1]!);
}

String _cssNumber(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

/// The width of the widest image in [cell] when it shows nothing else but
/// blank text; `null` for other content or images of unknown width.
double? _blankContentWidth(dom.Element cell) {
  // Trimming also removes non-breaking spaces.
  if (cell.text.trim().isNotEmpty) return null;
  var widest = 0.0;
  for (final element in cell.querySelectorAll('*')) {
    switch (element.localName) {
      case 'img':
        final style = element.attributes['style'] ?? '';
        final styled = style
            .split(';')
            .where(_cssProperty('width').hasMatch)
            .map((declaration) => declaration.split(':').last)
            .firstOrNull;
        final imageWidth = _pixels(styled ?? element.attributes['width']);
        if (imageWidth == null) return null;
        widest = max(widest, imageWidth);
      case 'br' || 'span' || 'font' || 'a' || 'p' || 'div':
        break;
      default:
        return null;
    }
  }
  return widest;
}

int _tableDepth(dom.Element table) {
  var depth = 0;
  for (var parent = table.parent; parent != null; parent = parent.parent) {
    if (parent.localName == 'table') depth++;
  }
  return depth;
}

/// The cell of each row of [table], or `null` if a row has several cells.
List<(dom.Element, dom.Element)>? _singleColumnRows(dom.Element table) {
  final cells = _cellsByRow(table);
  final rows = {for (final (row, _) in cells) row};
  return rows.length == cells.length ? cells : null;
}

/// Each cell of [table] with its row, in reading order.
List<(dom.Element, dom.Element)> _cellsByRow(dom.Element table) => [
  for (final row in table.querySelectorAll('tr'))
    if (_closestTable(row) == table)
      for (final cell in row.children)
        if (cell.localName == 'td' || cell.localName == 'th') (row, cell),
];

/// Replaces [table] by a block that stacks its [cells].
void _flattenTable(dom.Element table, List<(dom.Element, dom.Element)> cells) {
  final padding = int.tryParse(table.attributes['cellpadding'] ?? '');
  final block = dom.Element.tag('div');
  _copyBox(table, block);
  if (table.attributes['align']?.toLowerCase() == 'center') {
    _addStyle(block, 'margin-left:auto;margin-right:auto');
  }
  for (final (row, cell) in cells) {
    final box = dom.Element.tag('div');
    _copyBox(row, box);
    _copyBox(cell, box);
    if (cell.attributes['align'] case final align?) {
      _addStyle(box, 'text-align:$align');
    }
    if (padding != null && padding > 0) {
      _addStyle(box, 'padding:${padding}px');
    }
    box.nodes.addAll(cell.nodes.toList());
    block.append(box);
  }
  table.replaceWith(block);
}

dom.Element? _closestTable(dom.Element element) {
  for (var parent = element.parent; parent != null; parent = parent.parent) {
    if (parent.localName == 'table') return parent;
  }
  return null;
}

/// Carries the size and colors of a table part over to its block.
void _copyBox(dom.Element from, dom.Element to) {
  final width = from.attributes['width']?.trim();
  if (width != null && RegExp(r'^\d+%?$').hasMatch(width)) {
    _addStyle(to, 'width:${width.endsWith('%') ? width : '${width}px'}');
  }
  if (from.attributes['bgcolor'] case final color?) {
    _addStyle(to, 'background-color:$color');
  }
  if (from.attributes['style'] case final style?) _addStyle(to, style);
  if (from.attributes['dir'] case final dir?) to.attributes['dir'] = dir;
}

void _addStyle(dom.Element element, String style) {
  final current = element.attributes['style']?.trim() ?? '';
  element.attributes['style'] = current.isEmpty
      ? style
      : current.endsWith(';')
      ? '$current$style'
      : '$current;$style';
}

String _relaxTableLimits(String html) => html.replaceAllMapped(
  RegExp(r'(<table\b[^>]*\bstyle=")([^"]*)(")', caseSensitive: false),
  (match) {
    final declarations = match[2]!
        .split(';')
        .where((declaration) => declaration.trim().isNotEmpty)
        .where(
          (declaration) => !_cssProperty('min-width').hasMatch(declaration),
        )
        .toList();
    if (declarations.any(_cssProperty('max-width').hasMatch)) {
      declarations.add('min-width:0px');
    }
    return '${match[1]}${declarations.join(';')}${match[3]}';
  },
);

/// Drops a `max-width` that is smaller than the `min-width` of the same
/// element.
///
/// In CSS the minimum wins, and newsletter builders such as Unlayer rely on
/// it: their columns say `max-width:320px;min-width:500px` and are 500 px
/// wide in a browser. The HTML renderer takes the maximum instead and
/// squeezed such mails into a 320 px strip.
String _minimumOverMaximum(String html) => html.replaceAllMapped(
  RegExp(r'(<[a-z][a-z0-9]*\b[^>]*\bstyle=")([^"]*)(")', caseSensitive: false),
  (match) {
    final declarations = match[2]!.split(';');
    double? pixels(String property) {
      final pattern = _cssProperty(property);
      for (final declaration in declarations) {
        if (!pattern.hasMatch(declaration)) continue;
        final value = declaration.substring(declaration.indexOf(':') + 1);
        final number = RegExp(
          r'^\s*(\d+(\.\d+)?)px\s*(!\s*important\s*)?$',
          caseSensitive: false,
        ).firstMatch(value);
        return number == null ? null : double.parse(number[1]!);
      }
      return null;
    }

    final minimum = pixels('min-width');
    final maximum = pixels('max-width');
    if (minimum == null || maximum == null || minimum <= maximum) {
      return match[0]!;
    }
    final kept = declarations.where(
      (declaration) => !_cssProperty('max-width').hasMatch(declaration),
    );
    return '${match[1]}${kept.join(';')}${match[3]}';
  },
);

/// Drops a `display` other than `none` from the style of table cells.
///
/// Mail templates such as Alertmanager's style their content cell
/// `display:block;max-width:600px;margin:0 auto`. A browser still shows such
/// a cell inside its row, but the HTML renderer leaves every cell that is
/// not displayed as a table cell out of the table, so the whole mail was
/// empty.
String _cellsStayCells(String html) => html.replaceAllMapped(
  RegExp(r'(<t[dh]\b[^>]*\bstyle=")([^"]*)(")', caseSensitive: false),
  (match) {
    final declarations = match[2]!.split(';');
    final display = _cssProperty('display');
    bool shown(String declaration) =>
        display.hasMatch(declaration) &&
        !RegExp(r':\s*none\b', caseSensitive: false).hasMatch(declaration);
    if (!declarations.any(shown)) return match[0]!;
    final kept = declarations.where((declaration) => !shown(declaration));
    return '${match[1]}${kept.join(';')}${match[3]}';
  },
);

RegExp _cssProperty(String name) =>
    RegExp('^\\s*$name\\s*:', caseSensitive: false);

final _ownColorPattern = RegExp(
  r'''(\bbgcolor\s*=|<font\b[^>]*\bcolor\s*=|style\s*=\s*"(?:[^"]*[;\s])?(background-color|background|color)\s*:)''',
  caseSensitive: false,
);

/// Whether the sender styled the mail with its own text or background
/// colors. Such mails are designed for a light background: dark text without
/// a background of its own becomes unreadable on a dark reading pane.
bool mailSetsOwnColors(String html) => _ownColorPattern.hasMatch(html);

/// Whether to show [html] on a light background: always in a light theme,
/// in a dark theme when the mail brings its own colors, unless the user
/// chose otherwise for this message ([choice]).
bool showMailOnLightBackground({
  required bool darkTheme,
  required String html,
  bool? choice,
}) => !darkTheme || (choice ?? mailSetsOwnColors(html));

/// Removes the sender's text and background colors so a styled mail takes
/// the colors of the dark theme when the user asks for a dark background.
String withoutMailColors(String html) => html
    .replaceAllMapped(RegExp(r'(\bstyle=")([^"]*)(")', caseSensitive: false), (
      match,
    ) {
      final declarations = match[2]!
          .split(';')
          .where((declaration) => declaration.trim().isNotEmpty)
          .where(
            (declaration) => !RegExp(
              r'^\s*(color|background|background-color)\s*:',
              caseSensitive: false,
            ).hasMatch(declaration),
          );
      return '${match[1]}${declarations.join(';')}${match[3]}';
    })
    .replaceAll(
      RegExp(
        r'''\s(bgcolor|color)\s*=\s*("[^"]*"|'[^']*'|\S+)''',
        caseSensitive: false,
      ),
      '',
    );

/// Shows a mail body on paper in the light theme, or in the current theme.
class MailBodySurface extends StatelessWidget {
  const MailBodySurface({
    super.key,
    required this.light,
    required this.padding,
    required this.child,
  });

  final bool light;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!light || Theme.of(context).brightness == Brightness.light) {
      return Padding(padding: padding, child: child);
    }
    final theme = buildMaicentaTheme(Brightness.light);
    return Theme(
      data: theme,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: theme.colorScheme.onSurface),
        child: ColoredBox(
          key: const Key('mail-body-light-surface'),
          color: Colors.white,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Sun and moon button that switches one mail between a light and a dark
/// background. It only appears in the dark theme.
class MailBodyAppearanceToggle extends StatelessWidget {
  const MailBodyAppearanceToggle({
    super.key,
    required this.light,
    required this.onChanged,
  });

  final bool light;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.light) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    return IconButton(
      key: const Key('mail-body-appearance-toggle'),
      visualDensity: VisualDensity.compact,
      iconSize: 16,
      tooltip: light ? l10n.mailBodyShowDark : l10n.mailBodyShowLight,
      icon: Icon(light ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
      onPressed: () => onChanged(!light),
    );
  }
}

/// Widget factory that treats all network images as blocked until explicitly
/// allowed. Even then, only the HTTP(S) URL encoded by the trusted Rust
/// renderer is accepted; arbitrary or malformed schemes remain disabled.
class SafeMailWidgetFactory extends WidgetFactory {
  SafeMailWidgetFactory({
    required this.allowRemoteImages,
    this.hoveredLink,
    this.onLinkMenu,
  });

  final bool Function() allowRemoteImages;

  /// Set to the target of the link under the mouse, `null` off links.
  final ValueNotifier<String?>? hoveredLink;

  /// Opens the context menu of a link at a right-click.
  final void Function(String url, Offset position)? onLinkMenu;

  /// The target of each link recognizer, for hover and right-click.
  final _linkTargets = Expando<String>('link target');

  @override
  GestureRecognizer? buildGestureRecognizer(
    BuildTree tree, {
    GestureTapCallback? onTap,
  }) {
    final recognizer = super.buildGestureRecognizer(tree, onTap: onTap);
    final href = tree.element.attributes['href'];
    if (recognizer is TapGestureRecognizer && href != null) {
      final url = urlFull(href) ?? href;
      _linkTargets[recognizer] = url;
      if (onLinkMenu case final menu?) {
        recognizer.onSecondaryTapUp = (details) =>
            menu(url, details.globalPosition);
      }
    }
    return recognizer;
  }

  @override
  InlineSpan? buildTextSpan({
    List<InlineSpan>? children,
    GestureRecognizer? recognizer,
    TextStyle? style,
    String? text,
  }) {
    final span = super.buildTextSpan(
      children: children,
      recognizer: recognizer,
      style: style,
      text: text,
    );
    final url = recognizer == null ? null : _linkTargets[recognizer];
    final hovered = hoveredLink;
    if (url == null || hovered == null || span is! TextSpan) return span;
    return TextSpan(
      children: span.children,
      mouseCursor: span.mouseCursor,
      onEnter: (_) => hovered.value = url,
      onExit: (_) {
        if (hovered.value == url) hovered.value = null;
      },
      recognizer: span.recognizer,
      style: span.style,
      text: span.text,
    );
  }

  /// Links around blocks, such as images and buttons built from tables.
  @override
  Widget? buildGestureDetector(
    BuildTree tree,
    Widget child,
    GestureRecognizer recognizer,
  ) {
    if (recognizer is! TapGestureRecognizer) {
      return super.buildGestureDetector(tree, child, recognizer);
    }
    final url = _linkTargets[recognizer];
    final hovered = hoveredLink;
    return MeasuredBaseline(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: url == null || hovered == null
            ? null
            : (_) => hovered.value = url,
        onExit: url == null || hovered == null
            ? null
            : (_) {
                if (hovered.value == url) hovered.value = null;
              },
        child: GestureDetector(
          onTap: recognizer.onTap,
          onSecondaryTapUp: recognizer.onSecondaryTapUp,
          child: child,
        ),
      ),
    );
  }

  @override
  ImageProvider? imageProviderFromNetwork(String url) {
    if (!allowRemoteImages()) return null;

    var candidate = url;
    if (candidate.startsWith(blockedRemoteImageScheme)) {
      final encoded = candidate.substring(blockedRemoteImageScheme.length);
      try {
        candidate = Uri.decodeComponent(encoded);
      } on FormatException {
        return null;
      }
    }

    final uri = Uri.tryParse(candidate);
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    return super.imageProviderFromNetwork(candidate);
  }

  /// Shields images from measuring passes they do not support.
  ///
  /// Tables measure their cells before the real layout, including the
  /// baseline of inline images. Flutter's image box cannot report that and
  /// throws in debug builds; the table catches the error, but the image keeps
  /// a "measuring" mark and the next layout, for example after resizing the
  /// window, fails and breaks the layout of the whole window.
  @override
  Widget? buildImage(BuildTree tree, ImageMetadata data) {
    final built = super.buildImage(tree, data);
    return built == null ? null : BottomBaseline(child: built);
  }

  /// Lets tables with fixed-width cells size their columns by content.
  ///
  /// The HTML renderer gives a table that must fill the pane equal columns
  /// and ignores cell widths. Mail layouts put the text between narrow
  /// spacer cells (`<td width="20">`), so the text got a third of the width
  /// and the spacers the rest. Without the minimum width, the renderer
  /// measures the cells: spacers keep their width and the text column takes
  /// the remaining space, as in a browser.
  ///
  /// Only the outermost table scrolls sideways. Each scroll view is its own
  /// selection area, and mail layouts nest tables deeply; from about six
  /// levels on, dragging the mouse no longer selected any text. A nested
  /// table may be narrower than its cell and is clipped at the cell's edge.
  ///
  /// It keeps the cell's width as its limit instead of an unbounded one: the
  /// renderer builds a table's content again whenever its width switches
  /// between bounded and unbounded, and measuring the cells of an unbounded
  /// table did that at every level, which made deep mail layouts take
  /// seconds per level.
  @override
  Widget? buildHorizontalScrollView(BuildTree tree, Widget child) {
    var table = child;
    if (table is CssSizingHint && tableHasFixedWidthCells(tree.element)) {
      table = CssSizingHint(
        maxHeight: table.maxHeight,
        maxWidth: table.maxWidth,
        minHeight: table.minHeight,
        minWidth: 0,
        child: table.child,
      );
    }
    if (tree.element.localName == 'table' && isInsideTable(tree.element)) {
      return ConstraintsTransformBox(
        constraintsTransform: (constraints) =>
            constraints.copyWith(minWidth: 0),
        alignment: AlignmentDirectional.centerStart,
        clipBehavior: Clip.hardEdge,
        child: table,
      );
    }
    return super.buildHorizontalScrollView(tree, table);
  }
}

/// Whether [element] sits inside another table.
bool isInsideTable(dom.Element element) {
  for (var parent = element.parent; parent != null; parent = parent.parent) {
    if (parent.localName == 'table') return true;
  }
  return false;
}

final _fixedCssWidth = RegExp(
  r'(^|;)\s*width\s*:\s*\d+(\.\d+)?px\s*(;|$)',
  caseSensitive: false,
);

/// Whether a cell of [table] itself (not of a nested table) has a width in
/// pixels, from its `width` attribute or its style.
bool tableHasFixedWidthCells(dom.Element table) {
  bool isFixed(dom.Element cell) {
    final width = cell.attributes['width']?.trim() ?? '';
    return RegExp(r'^\d+(px)?$').hasMatch(width) ||
        _fixedCssWidth.hasMatch(cell.attributes['style'] ?? '');
  }

  Iterable<dom.Element> rows(dom.Element parent) sync* {
    for (final child in parent.children) {
      switch (child.localName) {
        case 'tr':
          yield child;
        case 'thead' || 'tbody' || 'tfoot':
          yield* rows(child);
      }
    }
  }

  return rows(table).any(
    (row) => row.children.any(
      (cell) =>
          (cell.localName == 'td' || cell.localName == 'th') && isFixed(cell),
    ),
  );
}

/// Puts the baseline of an image at its bottom edge, in the real layout as
/// well as while a parent measures.
///
/// Images have no baseline, and text placed next to them already uses their
/// bottom edge. Answering that directly keeps parents from asking the image
/// itself while measuring, which it cannot answer.
class BottomBaseline extends SingleChildRenderObjectWidget {
  const BottomBaseline({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBottomBaseline();
}

class _RenderBottomBaseline extends RenderProxyBox {
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => size.height;

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => getDryLayout(constraints).height;
}

/// Answers the measuring pass for the baseline of a linked block from the
/// block's measured height, and keeps its real baseline for the layout.
///
/// Tables measure the baseline of their cells before the real layout. For a
/// linked block, such as a button built from a table, that question passes
/// the mouse and tap boxes of the link and reaches the block, which cannot
/// answer it in advance. Flutter's fallback then throws in debug builds; the
/// table catches the error, but the link's boxes keep a "measuring" mark, and
/// every later layout of the mail fails until the window is reopened.
class MeasuredBaseline extends SingleChildRenderObjectWidget {
  const MeasuredBaseline({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasuredBaseline();
}

class _RenderMeasuredBaseline extends RenderProxyBox {
  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => getDryLayout(constraints).height;
}
