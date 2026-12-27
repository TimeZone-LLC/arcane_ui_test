import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart' show TypedText;
import 'package:arcane_ui_test/src/driver/tag.dart';

/// What the reader can take back in a field.
final class FieldHistory {
  final List<(String, int, int)> _undone = [], _done = [];

  /// Where the last letter ended, as letters in a row go back at once.
  int? _run;

  void keep(PageNode node, {bool types = false}) {
    if (!types || node.anchor != _run || node.caret != _run) {
      _done.add((node.text, node.anchor, node.caret));
    }
    _undone.clear();
    _run = types ? node.from + 1 : null;
  }

  void forget() {
    _undone.clear();
    _done.clear();
    _run = null;
  }

  /// Goes back by one step, or on again. Returns false without one.
  bool step(PageNode node, {required bool back}) {
    final List<(String, int, int)> from = back ? _done : _undone;
    if (from.isEmpty) return false;
    (back ? _undone : _done).add((node.text, node.anchor, node.caret));
    final (String text, int anchor, int caret) = from.removeLast();
    node
      ..text = text
      ..select(anchor, caret);
    _run = null;
    return true;
  }
}

/// An element on the page in memory, with what the reader has done to it.
final class PageNode {
  PageTag tag;
  PageNode(this.tag);

  /// Whether the element is still on the page.
  bool connected = true;
  PageNode? parent;
  List<PageNode> children = const [];

  /// The place in the order of the page.
  int order = 0;

  bool hovered = false, pressed = false;

  /// The text in a field, with the end of its selection that stays and the
  /// one that moves.
  String text = '';
  int anchor = 0, caret = 0;
  int get from => math.min(anchor, caret);
  int get to => math.max(anchor, caret);

  late final FieldHistory history = FieldHistory();
  late final TypedText typed = TypedText(tag.text);

  /// Whether a `details` is unfolded.
  bool unfolded = false;
  double scrollX = 0, scrollY = 0;

  /// What the last look at the page has found.
  bool laidOut = true, visible = true, inert = false, hushed = false;
  bool disabled = false;

  bool get isText => tag.isText;

  /// Whether a reader sees it. A box that is only spoken counts as well.
  bool get shows => connected && laidOut && visible;

  /// Whether a screen reader and [PageNode] searches come across it.
  bool get spoken => shows && !inert && !hushed;

  bool get takesFocus =>
      shows &&
      !inert &&
      !disabled &&
      !isText &&
      (tag.tabIndex != null || tag.isControl);

  /// Whether the Tab key stops here.
  bool get isStop =>
      takesFocus &&
      (tag.tabIndex ?? 0) >= 0 &&
      !ancestors.any((box) => box.tag.tabPasses);

  Iterable<PageNode> get ancestors sync* {
    for (PageNode? node = parent; node != null; node = node.parent) {
      yield node;
    }
  }

  Iterable<PageNode> get withAncestors sync* {
    yield this;
    yield* ancestors;
  }

  /// Everything inside, in the order of the page.
  Iterable<PageNode> get inside sync* {
    for (final PageNode child in children) {
      yield child;
      yield* child.inside;
    }
  }

  bool contains(PageNode? other) =>
      other != null && other.withAncestors.contains(this);

  PageNode? marked(Object mark) {
    for (final PageNode node in inside) {
      if (node.tag.mark == mark) return node;
    }
    return null;
  }

  /// Takes the next build of its widget.
  void take(PageTag next) {
    final PageTag before = tag;
    tag = next;
    if (next.text case final String value when next.isField) {
      final bool takes =
          next.rewrites ||
          (next.keepsTyping || value != before.text) && typed.takes(value);
      if (takes) write(value);
    }
  }

  void write(String value) {
    if (value == text) return;
    history.forget();
    text = value;
    anchor = caret = value.length;
  }

  void select(int anchor, int caret) {
    this.anchor = anchor.clamp(0, text.length);
    this.caret = caret.clamp(0, text.length);
  }
}
