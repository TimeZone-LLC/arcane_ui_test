import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// The roles and names under which a screen reader knows what is on the page,
/// and the words that everybody sees.
final class PageNames {
  final PageHost host;
  PageNames(this.host);

  /// The names and words of the page as it was at [_seen].
  final Map<PageNode, String> _names = {}, _words = {};
  Map<String, List<PageNode>>? _labels;
  int _seen = -1;

  void _freshen() {
    host.look.refresh();
    if (_seen == host.look.looks) return;
    _seen = host.look.looks;
    _names.clear();
    _words.clear();
    _labels = null;
  }

  /// The role of an element, or null for a box without one.
  String? roleOf(PageNode node) {
    final PageTag tag = node.tag;
    if (tag.role case final String role) {
      return role == 'none' || role == 'presentation' ? null : role;
    }
    return switch (tag.tag) {
      'button' || 'summary' => 'button',
      'a' => tag.href == null ? null : 'link',
      'input' => switch (tag.type) {
        'checkbox' => 'checkbox',
        'radio' => 'radio',
        'range' => 'slider',
        'number' => 'spinbutton',
        'search' => 'searchbox',
        _ => 'textbox',
      },
      'textarea' => 'textbox',
      'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6' => 'heading',
      'nav' => 'navigation',
      'main' => 'main',
      'aside' => 'complementary',
      'header' => _isAlone(node) ? 'banner' : null,
      'footer' => _isAlone(node) ? 'contentinfo' : null,
      'section' => _isNamed(tag) ? 'region' : null,
      'form' => _isNamed(tag) ? 'form' : null,
      'article' => 'article',
      'ul' || 'ol' => 'list',
      'li' => 'listitem',
      'table' => 'table',
      'tr' => 'row',
      'td' => 'cell',
      'th' => 'columnheader',
      'details' || 'fieldset' => 'group',
      'dialog' => 'dialog',
      'search' => 'search',
      'figure' => 'figure',
      'hr' => 'separator',
      'img' => tag.alt?.isEmpty ?? true ? null : 'img',
      _ => null,
    };
  }

  static bool _isNamed(PageTag tag) =>
      tag.semantics.label != null || tag.semantics.labelledBy != null;

  /// The header of a section is no landmark of the page.
  static bool _isAlone(PageNode node) => !node.ancestors.any(
    (box) => const {
      'main',
      'section',
      'article',
      'aside',
      'nav',
    }.contains(box.tag.tag),
  );

  static const Set<String> _namedByContent = {
    'button',
    'link',
    'heading',
    'tab',
    'menuitem',
    'menuitemcheckbox',
    'menuitemradio',
    'option',
    'treeitem',
    'cell',
    'gridcell',
    'columnheader',
    'rowheader',
    'row',
    'checkbox',
    'radio',
    'switch',
    'tooltip',
  };

  /// The accessible name, or an empty text.
  String nameOf(PageNode node) {
    _freshen();
    return _names[node] ??= _tidy(_nameOf(node, {}));
  }

  String _nameOf(PageNode node, Set<PageNode> asked) {
    if (!asked.add(node)) return '';
    final PageTag tag = node.tag;
    if (tag.semantics.labelledBy case final String ids?) {
      final String name = [
        for (final PageNode label in _allOf(ids)) _spokenIn(label, asked),
      ].join(' ');
      if (name.trim().isNotEmpty) return name;
    }
    if (tag.semantics.label case final String label
        when label.trim().isNotEmpty) {
      return label;
    }
    final String native = _nativeName(node, asked);
    if (native.trim().isNotEmpty) return native;
    if (_namedByContent.contains(roleOf(node)) || tag.isText) {
      final String words = _content(node, asked);
      if (words.trim().isNotEmpty) return words;
    }
    return tag.title ?? tag.placeholder ?? '';
  }

  String _nativeName(PageNode node, Set<PageNode> asked) {
    final PageTag tag = node.tag;
    if (tag.alt case final String alt) return alt;
    if (tag.tag == 'fieldset') {
      final PageNode? legend = node.children
          .where((child) => child.tag.tag == 'legend')
          .firstOrNull;
      return legend == null ? '' : _content(legend, asked);
    }
    if (tag.tag == 'table') {
      final PageNode? caption = node.children
          .where((child) => child.tag.tag == 'caption')
          .firstOrNull;
      return caption == null ? '' : _content(caption, asked);
    }
    if (!const {'button', 'input', 'textarea', 'select'}.contains(tag.tag)) {
      return '';
    }
    return [for (final PageNode label in labelsOf(node)) _content(label, asked)]
        .join(' ');
  }

  /// The `label` elements of a control.
  List<PageNode> labelsOf(PageNode node) {
    _freshen();
    final Map<String, List<PageNode>> labels = _labels ??= _findLabels();
    return [
      ...?labels[node.tag.id],
      for (final PageNode box in node.ancestors)
        if (box.tag.tag == 'label' &&
            box.tag.labelFor == null &&
            box.inside.firstWhere((inner) => inner.tag.isControl) == node)
          box,
    ];
  }

  Map<String, List<PageNode>> _findLabels() {
    final Map<String, List<PageNode>> found = {};
    for (final PageNode node in host.look.nodes) {
      if (node.tag.labelFor case final String id) {
        (found[id] ??= []).add(node);
      }
    }
    return found;
  }

  List<PageNode> _allOf(String ids) => [
    for (final String id in ids.split(RegExp(r'\s+'))) ?host.look.byId(id),
  ];

  /// What a part adds to the name of what it stands in.
  String _spokenIn(PageNode node, Set<PageNode> asked) {
    final PageTag tag = node.tag;
    if (tag.isText) return tag.text!;
    if (tag.semantics.label case final String label
        when label.trim().isNotEmpty) {
      return label;
    }
    if (tag.alt case final String alt) return alt;
    if (tag.isField) return node.text;
    if (tag.semantics.range case final BoxRange range?) {
      return range.text ?? _number(range.value);
    }
    final String words = _content(node, asked);
    return words.trim().isEmpty ? tag.title ?? '' : words;
  }

  String _content(PageNode node, Set<PageNode> asked) => _join(node, (child) {
    if (child.hushed && !node.hushed || !child.laidOut || !child.visible) {
      return null;
    }
    return asked.contains(child) ? null : _spokenIn(child, asked);
  });

  /// The parts of a box with spaces where the eye sees one.
  String _join(PageNode node, String? Function(PageNode child) say) {
    final StringBuffer out = StringBuffer();
    final bool runsOn = _runsOn(node);
    bool apart = false;
    for (final PageNode child in node.children) {
      final String? words = say(child);
      if (words == null) continue;
      final bool own = !child.isText && !(runsOn && _isInline(child));
      if ((own || apart) && out.isNotEmpty) out.write(' ');
      out.write(words);
      apart = own;
    }
    return '$out';
  }

  /// Whether the parts of a box stand in lines of text.
  bool _runsOn(PageNode node) =>
      node.tag.flows &&
      switch (host.look.displayOf(node)) {
        BoxDisplay.flex || BoxDisplay.inlineFlex || BoxDisplay.grid => false,
        _ => true,
      };

  static const Set<String> _inlineTags = {
    'span',
    'a',
    'strong',
    'em',
    'b',
    'code',
    'kbd',
    'del',
    's',
    'sup',
    'sub',
    'time',
    'label',
  };

  bool _isInline(PageNode node) => switch (host.look.displayOf(node)) {
    null => _inlineTags.contains(node.tag.tag),
    BoxDisplay.contents => node.children.every(
      (child) => child.isText || _isInline(child),
    ),
    final BoxDisplay display => display == BoxDisplay.inline,
  };

  /// Everything to read in an element, in one line.
  String wordsOf(PageNode node) {
    _freshen();
    return _tidy(_seenIn(node));
  }

  /// Keeps the spaces at the ends, which part the words from those beside them.
  String _seenIn(PageNode node) => _words[node] ??= node.isText
      ? node.tag.text!
      : _join(node, (child) => child.shows ? _seenIn(child) : null);

  static String _tidy(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _number(double value) =>
      value == value.roundToDouble() ? '${value.toInt()}' : '$value';

  /// What a field holds, or null for other elements.
  String? valueOf(PageNode node) {
    final PageTag tag = node.tag;
    if (tag.isField) return node.text;
    if (tag.semantics.range case final BoxRange range?) {
      return range.text ?? _number(range.value);
    }
    return tag.role == 'combobox' ? wordsOf(node) : null;
  }

  /// The words on the page, one line for each block of them.
  List<String> lines() {
    _freshen();
    final List<String> lines = [];
    void read(PageNode node) {
      if (!node.laidOut) return;
      // An open dialog may stand in what it covers.
      if (node.inert) return node.children.forEach(read);
      final bool block = node.children.every(
        (child) => child.isText || _runsOn(node) && _isInline(child),
      );
      if (!block && !node.isText) return node.children.forEach(read);
      final String words = node.isText ? _tidy(node.tag.text!) : wordsOf(node);
      if (node.shows && words.isNotEmpty) lines.add(words);
      if (node.tag.isField && node.text.isNotEmpty) lines.add(node.text);
    }

    host.look.nodes.where((node) => node.parent == null).forEach(read);
    return lines;
  }

  /// The page as a tree of roles and names, one line for each.
  List<String> outline([PageNode? from]) {
    _freshen();
    final List<String> lines = [];
    final Iterable<PageNode> roots = from != null
        ? [from]
        : host.look.nodes.where((node) => node.parent == null);
    for (final PageNode root in roots) {
      _write(root, 0, lines);
    }
    return lines;
  }

  void _write(PageNode node, int depth, List<String> lines) {
    if (!node.laidOut || node.hushed) return;
    final String indent = '  ' * depth;
    if (node.isText) {
      final String words = _tidy(node.tag.text!);
      if (node.spoken && words.isNotEmpty) lines.add('$indent"$words"');
      return;
    }
    final String? role = node.visible && !node.inert ? roleOf(node) : null;
    final bool tells =
        role != null && (role != 'group' || nameOf(node).isNotEmpty);
    if (!tells) {
      for (final PageNode child in node.children) {
        _write(child, depth, lines);
      }
      return;
    }
    final String name = nameOf(node);
    lines.add('$indent${describe(node)}');
    if (role == 'combobox') return;
    final List<String> inside = [];
    for (final PageNode child in node.children) {
      _write(child, depth + 1, inside);
    }
    // The name already has the words of a button or a heading.
    final bool said =
        _namedByContent.contains(role) &&
        inside.every((line) => line.trimLeft().startsWith('"')) &&
        wordsOf(node) == name;
    if (!said) lines.addAll(inside);
  }

  /// The role, name and state of one element.
  String describe(PageNode node) {
    final PageTag tag = node.tag;
    final BoxSemantics s = tag.semantics;
    final String name = nameOf(node);
    final String? value = valueOf(node);
    final List<String> states = [
      if (host.focus.node == node) 'focused',
      if (node.disabled || s.disabled) 'disabled',
      if (s.selected case final bool selected?)
        selected ? 'selected' : 'not selected',
      if (s.mixed)
        'mixed'
      else if (s.checked case final bool checked?)
        checked ? 'checked' : 'not checked',
      if (s.pressed case final bool pressed?)
        pressed ? 'pressed' : 'not pressed',
      if (s.expanded case final bool expanded?)
        expanded ? 'expanded' : 'collapsed',
      if (tag.tag == 'details') node.unfolded ? 'open' : 'closed',
      if (s.current != null) 'current',
      if (s.sort case final BoxSort sort? when sort != BoxSort.none) sort.name,
      if (s.invalid) 'invalid',
      if (s.busy) 'busy',
    ];
    return [
      roleOf(node) ?? tag.tag,
      if (name.isNotEmpty) '"$name"',
      if (value != null) '= "${value.replaceAll('\n', r'\n')}"',
      if (states.isNotEmpty) '(${states.join(', ')})',
    ].join(' ');
  }
}
