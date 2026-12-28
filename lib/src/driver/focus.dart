import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// The keyboard of a page in memory: what has the focus, the way of a key and
/// what a browser does with the keys that nobody has used.
final class PageFocus {
  final PageHost host;
  PageFocus(this.host);

  PageNode? get node => _node;
  PageNode? _node;

  /// Whether the focus shows, as it does after a key and not after a press.
  bool get shows => _node != null && _shows;
  bool _shows = false;
  bool _byKey = false;

  /// The focus of an element that has asked for it, once it is on the page.
  void wants(PageNode node) => host.afterBuild(() {
    if (_node?.tag.isField == true) return;
    host.look.refresh();
    if (node.takesFocus) give(node);
  });

  void pressed() => _byKey = false;

  /// Moves the focus, or takes it from the page with null.
  void give(PageNode? next, {bool? shows}) {
    final PageNode? old = _node;
    final bool visible =
        shows ??
        next != null && (next.tag.isField || (old == null ? _byKey : _shows));
    host.look.stale = true;
    _shows = visible;
    if (next == old) return;
    old?.typed.settle();
    _node = next;
    final FocusMove move = (from: old, to: next, shows: visible);
    for (final PageNode box in old?.withAncestors.toList() ?? const []) {
      if (box.connected && !box.contains(next))
        box.tag.onFocus?.call(false, move);
    }
    if (next == null || _node != next) return;
    host.pressOutside(next, byPress: false);
    for (final PageNode box in next.withAncestors.toList()) {
      if (_node != next) return;
      if (!box.contains(old)) box.tag.onFocus?.call(true, move);
    }
  }

  /// Takes the focus from what a build has removed, hidden or switched off.
  void repair() {
    final PageNode? node = _node;
    if (node == null) return;
    host.look.refresh();
    if (!node.connected || !node.shows || node.inert || node.disabled) {
      give(null);
    }
  }

  /// The stops of the Tab key in their order.
  List<PageNode> get stops {
    host.look.refresh();
    final Set<String> groups = {};
    final List<PageNode> found = [
      for (final PageNode node in host.look.nodes)
        if (node.isStop && _leads(node, groups)) node,
    ];
    final List<PageNode> first = [
      for (final PageNode node in found)
        if ((node.tag.tabIndex ?? 0) > 0) node,
    ];
    if (first.isEmpty) return found;
    first.sort((a, b) => a.tag.tabIndex!.compareTo(b.tag.tabIndex!));
    return [...first, ...found.where((node) => !first.contains(node))];
  }

  /// Of a group of radio buttons only the chosen one is a stop, or the first.
  bool _leads(PageNode node, Set<String> groups) {
    if (node.tag.type != 'radio' || node.tag.tag != 'input') return true;
    final String group = node.tag.name ?? '';
    final Iterable<PageNode> peers = host.look.nodes.where(
      (other) =>
          other.tag.type == 'radio' &&
          (other.tag.name ?? '') == group &&
          other.takesFocus,
    );
    final PageNode leader = peers.firstWhere(
      (other) => other.tag.semantics.checked ?? false,
      orElse: () => peers.first,
    );
    return node == leader && groups.add(group);
  }

  void tab({required bool back}) {
    _byKey = true;
    final List<PageNode> all = stops;
    final PageNode? from = _node;
    PageNode? next;
    if (from == null) {
      next = back ? all.lastOrNull : all.firstOrNull;
    } else if (all.indexOf(from) case final int at when at >= 0) {
      next = back && at == 0
          ? null
          : all.elementAtOrNull(back ? at - 1 : at + 1);
    } else {
      next = back
          ? all.where((node) => node.order < from.order).lastOrNull
          : all.where((node) => node.order > from.order).firstOrNull;
    }
    give(next, shows: true);
    if (next != null) _selectAll(next);
  }

  void _selectAll(PageNode node) {
    if (node.tag.isField && node.tag.tag == 'input') {
      node.select(0, node.text.length);
    }
  }

  /// Gives the focus to any box, as a script can.
  void giveTo(PageNode node, {bool selects = true}) {
    host.look.refresh();
    if (!node.shows || node.inert || node.disabled) return;
    give(node);
    if (selects) _selectAll(node);
  }

  /// Sends a key on its way: from the focus outward, to those who follow the
  /// keys of the page, and to what the browser itself does with it.
  void press(PageKey key) {
    _byKey = true;
    host.look.refresh();
    final PageNode? target = _node;
    final bool asksMenu =
        (key.name == 'ContextMenu' || key.name == 'F10' && key.shift) &&
        target?.tag.isField != true;
    for (final PageNode box in target?.withAncestors.toList() ?? const []) {
      if (box.tag.onKey?.call(key, box) ?? false) return;
      if (key.name == 'Escape' && _closesAt(box)) return;
      if (box.tag.onMenu case final ValueChanged<PointerSpot> onMenu
          when asksMenu) {
        return onMenu(host.pointer.spotUnder(target!));
      }
    }
    if (key.name == 'Escape' && _closesTop()) return;
    final List<KeyHandler> followers = [
      ...host.window.keys.reversed,
      for (final StyledPage page in host.tree.pages) ?page.onKey,
    ];
    final KeyPress press = pressOf(key, target);
    if (followers.any((follower) => follower(press))) return;
    final PageTag? dialog = host.modals.lastOrNull?.node?.tag;
    if (dialog?.onDismiss case final VoidCallback onDismiss?
        when key.name == 'Escape') {
      return onDismiss();
    }
    if (key.name == 'Tab' && key.plain) {
      host.settle();
      tab(back: key.shift);
    } else if (target != null && target == _node) {
      _usual(key, target);
    }
  }

  /// Gives Escape to the popup that has its root at [box].
  bool _closesAt(PageNode box) => host.layers.toList().any(
    (layer) =>
        layer.root.node == box && (layer.onEscape?.call(within: true) ?? false),
  );

  /// Gives Escape to the popups away from the focus, the last one first.
  bool _closesTop() => host.layers.reversed.toList().any(
    (layer) => layer.onEscape?.call(within: false) ?? false,
  );

  KeyPress pressOf(PageKey key, PageNode? target) => key.press(
    apple: host.window.isApple,
    typing: target?.tag.isField ?? false,
    covered: host.modals.isNotEmpty,
  );

  void _usual(PageKey key, PageNode node) {
    final PageTag tag = node.tag;
    final bool presses =
        tag.tag == 'button' || tag.href != null || tag.tag == 'summary';
    final bool checks = tag.type == 'checkbox' || tag.type == 'radio';
    if (tag.isField) {
      _edit(key, node);
    } else if (key.plain && key.name == 'Enter' && presses ||
        key.plain &&
            key.name == ' ' &&
            tag.href == null &&
            (presses || checks)) {
      host.pointer.click(node, byKey: true);
    }
  }

  /// Puts words over the selection of a field, as typing and pasting do.
  void insert(PageNode node, String words) {
    if (node.tag.readOnly) return;
    String taken = words;
    if (node.tag.maxLength case final int most) {
      final int room = most - node.text.length + node.to - node.from;
      taken = words.substring(0, math.min(words.length, math.max(0, room)));
      if (taken.isEmpty && words.isNotEmpty) return;
    }
    final String text = node.text.replaceRange(node.from, node.to, taken);
    final int caret = node.from + taken.length;
    _change(node, text, caret, types: taken.length == 1);
  }

  void _change(PageNode node, String text, int caret, {bool types = false}) {
    node.history.keep(node, types: types);
    node.text = text;
    node.select(caret, caret);
    _tell(node);
    node.tag.onSelect?.call();
  }

  void _tell(PageNode node) =>
      tellText(node, () => node.tag.onText?.call(node.text));

  /// Hands a text of the reader to the app.
  void tellText(PageNode node, VoidCallback tell) {
    node.typed.typed(node.text);
    tell();
  }

  void _goTo(PageNode node, int caret, {required bool selects}) {
    node.select(selects ? node.anchor : caret, caret);
    node.tag.onSelect?.call();
  }

  void _edit(PageKey key, PageNode node) {
    final PageTag tag = node.tag;
    final String text = node.text;
    final bool selected = node.from != node.to;
    if (key.control || key.meta) return _command(key, node);
    switch (key.name) {
      case 'ArrowLeft':
        final int at = selected && !key.shift ? node.from : node.caret - 1;
        _goTo(node, at, selects: key.shift);
      case 'ArrowRight':
        final int at = selected && !key.shift ? node.to : node.caret + 1;
        _goTo(node, at, selects: key.shift);
      case 'ArrowUp' || 'ArrowDown' when tag.type == 'number':
        final double? value = double.tryParse(text.isEmpty ? '0' : text);
        if (value == null || tag.readOnly) return;
        final double next = value + (key.name == 'ArrowUp' ? 1 : -1);
        final String words = next == next.roundToDouble()
            ? '${next.toInt()}'
            : '$next';
        _change(node, words, words.length);
      case 'ArrowUp' || 'ArrowDown' when tag.tag == 'textarea':
        final int? at = _lineAway(node, key.name == 'ArrowUp' ? -1 : 1);
        final int end = key.name == 'ArrowUp' ? 0 : text.length;
        _goTo(node, at ?? end, selects: key.shift);
      case 'Home':
        final int line = node.caret == 0
            ? 0
            : text.lastIndexOf('\n', node.caret - 1) + 1;
        _goTo(node, line, selects: key.shift);
      case 'End':
        final int line = text.indexOf('\n', node.caret);
        _goTo(node, line < 0 ? text.length : line, selects: key.shift);
      case 'Backspace' || 'Delete' when !tag.readOnly:
        if (!selected) {
          final int step = key.name == 'Backspace' ? -1 : 1;
          node.select(node.caret, node.caret + step);
        }
        if (node.from != node.to) insert(node, '');
      case 'Enter' when tag.tag == 'textarea':
        insert(node, '\n');
      // Chrome and Safari empty a search field.
      case 'Escape' when tag.type == 'search' && !tag.readOnly:
        if (text.isNotEmpty) _change(node, '', 0);
      default:
        if (key.character case final String letter? when key.plain) {
          insert(node, letter);
        }
    }
  }

  /// The place in the next line that is as far from its start as the caret.
  static int? _lineAway(PageNode node, int step) {
    final List<String> lines = node.text.split('\n');
    final List<int> starts = [0];
    for (final String line in lines) {
      starts.add(starts.last + line.length + 1);
    }
    final int line = starts.lastIndexWhere((start) => start <= node.caret);
    final int next = line + step;
    if (next < 0 || next >= lines.length) return null;
    final int column = node.caret - starts[line];
    return starts[next] + math.min(column, lines[next].length);
  }

  /// Ctrl or Cmd with a letter: select everything, the clipboard, and undo.
  void _command(PageKey key, PageNode node) {
    final String chosen = node.text.substring(node.from, node.to);
    switch (key.name.toLowerCase()) {
      case 'a':
        node.select(0, node.text.length);
        node.tag.onSelect?.call();
      case 'c' when chosen.isNotEmpty:
        host.window.clipboard = chosen;
      case 'x' when chosen.isNotEmpty && !node.tag.readOnly:
        host.window.clipboard = chosen;
        insert(node, '');
      case 'v':
        if (host.window.clipboard case final String words?) {
          insert(node, words);
        }
      case final String letter when letter == 'z' || letter == 'y':
        final bool back = letter == 'z' && !key.shift;
        if (node.tag.readOnly || !node.history.step(node, back: back)) return;
        _tell(node);
        node.tag.onSelect?.call();
    }
  }
}
