import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// A press on a box that follows the pointer.
class _Drag {
  final PageNode box;
  bool drags = false;
  _Drag(this.box);
}

/// The mouse or the finger over a page in memory, with the events in the
/// order of a browser.
final class PagePointer {
  /// As long as a finger rests until a browser takes it for a long press.
  static const Duration hold = Duration(milliseconds: 500);

  /// The time between two moves of a pointer.
  static const Duration step = Duration(milliseconds: 16);

  final PageHost host;
  double x = 0, y = 0;
  List<PageNode> _over = const [];
  List<PageNode> _way = const [];
  final List<_Drag> _drags = [];
  double _startX = 0, _startY = 0;

  PagePointer(this.host);

  bool get isDown => _way.isNotEmpty;

  PointerSpot spot({bool drags = false}) => PointerSpot(
    x,
    y,
    at: host.time.now,
    drags: drags,
    touch: !host.window.hovers,
  );

  /// The lower corner of a box, where a menu opens that a key has asked for.
  PointerSpot spotUnder(PageNode node) {
    final BoxArea? area = host.window.areaKnown(node);
    return PointerSpot(area?.left ?? 0, area?.bottom ?? 0, at: host.time.now);
  }

  /// Lets the mouse rest over a box, or beside all of them.
  void rest(PageNode? node) {
    final List<PageNode> next = node?.withAncestors.toList() ?? const [];
    final List<PageNode> old = _over;
    _over = next;
    host.look.stale = true;
    for (final PageNode box in old) {
      box.hovered = false;
    }
    for (final PageNode box in next) {
      box.hovered = true;
    }
    for (final PageNode box in old) {
      if (box.connected && !next.contains(box)) box.tag.onHover?.call(false);
    }
    for (final PageNode box in next.reversed) {
      if (!old.contains(box)) box.tag.onHover?.call(true);
    }
  }

  void _goTo(PageNode node) {
    if (host.window.areaKnown(node) case final BoxArea area?) {
      x = area.left + area.width / 2;
      y = area.top + area.height / 2;
    }
  }

  /// Puts the pointer down on a box.
  void down(PageNode node) {
    _goTo(node);
    if (host.window.hovers) {
      host
        ..act(() => rest(node))
        ..look.refresh();
    }
    _way = node.withAncestors.toList();
    _startX = x;
    _startY = y;
    host.act(() {
      host.focus.pressed();
      host.look.stale = true;
      for (final PageNode box in _way) {
        box.pressed = true;
      }
      host.pressOutside(node, byPress: true);
      for (final PageNode box in _way) {
        box.tag.onPress?.call();
        if (box.tag.drag case final BoxDrag drag?) {
          _drags.add(_Drag(box));
          drag.onPress?.call(spot());
        }
      }
      _focus(_way);
    });
  }

  /// A press gives the focus to the innermost box that takes one.
  void _focus(Iterable<PageNode> way) {
    if (way.any((box) => box.tag.keepsFocus)) return;
    final PageNode? taker = way.where((box) => box.takesFocus).firstOrNull;
    host.focus.give(taker, shows: taker?.tag.isField ?? false);
  }

  void moveBy(double dx, double dy) {
    x += dx;
    y += dy;
    host
      ..elapse(step)
      ..act(() {
        for (final _Drag press in _drags.toList()) {
          final BoxDrag? drag = press.box.tag.drag;
          if (drag == null || !_drags.contains(press)) continue;
          if (!press.drags && _passes(drag)) {
            press.drags = true;
            for (final _Drag other in _drags.toList()) {
              if (other != press) _end(other, lost: true);
            }
          }
          drag.onMove?.call(spot(drags: press.drags));
        }
      });
  }

  bool _passes(BoxDrag drag) {
    final double dx = drag.along == Axis.vertical ? 0 : x - _startX;
    final double dy = drag.along == Axis.horizontal ? 0 : y - _startY;
    return dx * dx + dy * dy >= drag.slack * drag.slack;
  }

  void _end(_Drag press, {bool lost = false}) {
    _drags.remove(press);
    press.box.tag.drag?.onRelease?.call(lost ? null : spot(drags: press.drags));
  }

  /// Lifts the pointer. Returns the boxes that it was pressed on, and whether
  /// it has dragged one of them, which takes the tap away.
  ({List<PageNode> way, bool dragged}) up({bool lost = false}) {
    final List<PageNode> way = _way;
    final bool dragged = _drags.any((press) => press.drags);
    _way = const [];
    host.act(() {
      host.look.stale = true;
      for (final PageNode box in way) {
        box.pressed = false;
      }
      for (final _Drag press in _drags.toList()) {
        _end(press, lost: lost);
      }
      if (!host.window.hovers && !lost) {
        for (final PageNode box in way) {
          if (box.connected) box.tag.onTouch?.call();
        }
      }
    });
    return (way: way, dragged: dragged);
  }

  /// Lifts the pointer, and taps what it was pressed on unless it has dragged.
  void release({HeldKeys? held}) {
    final (:List<PageNode> way, :bool dragged) = up();
    if (dragged || way.isEmpty) return;
    host.look.refresh();
    // A press may have taken the box off the page. What is around it is left.
    final PageNode? node = way.where((box) => box.connected).firstOrNull;
    host.act(() => click(node, held: held));
  }

  void tap(PageNode node, {HeldKeys? held}) {
    down(node);
    release(held: held);
  }

  void doubleTap(PageNode node) {
    tap(node);
    if (!node.connected) return;
    tap(node);
    if (!node.connected) return;
    host.act(() {
      for (final PageNode box in node.withAncestors) {
        if (box.tag.onDoubleTap case final VoidCallback onDoubleTap?) {
          return onDoubleTap();
        }
      }
    });
  }

  /// The right button. It moves the focus and closes menus like the left one.
  void secondaryTap(PageNode node) {
    _goTo(node);
    host
      ..act(() => rest(node))
      ..look.refresh()
      ..act(() {
        host.focus.pressed();
        host.pressOutside(node, byPress: true);
        _focus(node.withAncestors);
      })
      ..act(() => _askMenu(node));
  }

  void wheel(
    PageNode node, {
    required double across,
    required double down,
    HeldKeys? keys,
  }) {
    final BoxArea? area = host.window.areaKnown(node);
    final WheelTurn turn = WheelTurn(
      x: area == null ? 0 : area.left + area.width / 2,
      y: area == null ? 0 : area.top + area.height / 2,
      across: across,
      down: down,
      keys: keys ?? const HeldKeys(),
    );
    host.act(() {
      rest(node);
      node.withAncestors.any((box) => box.tag.onWheel?.call(turn) ?? false);
    });
  }

  /// Rests on a box. A finger opens a menu with it, and then taps nothing.
  void longPress(PageNode node) {
    down(node);
    host.elapse(hold);
    final bool used = host.act(() {
      for (final PageNode box in node.withAncestors) {
        if (box.tag.onHold case final VoidCallback onHold?) {
          onHold();
          return true;
        }
      }
      return !host.window.hovers && _askMenu(node);
    });
    if (used) {
      up(lost: true);
    } else {
      release();
    }
  }

  /// A text field keeps the menu of the platform.
  bool _askMenu(PageNode node) {
    if (node.tag.isField) return false;
    for (final PageNode box in node.withAncestors) {
      if (box.tag.onMenu case final ValueChanged<PointerSpot> onMenu?) {
        onMenu(spot());
        return true;
      }
    }
    return false;
  }

  /// A press beside every box of the page.
  void tapBeside() {
    if (host.window.hovers) host.act(() => rest(null));
    host
      ..act(() {
        host.focus.pressed();
        host.pressOutside(null, byPress: true);
        host.focus.give(null);
      })
      ..look.refresh()
      ..act(() => click(null));
  }

  /// What a browser does with a click: the innermost box that uses it, then
  /// the label, link or fold around it, then those who wait for a tap
  /// somewhere else.
  void click(PageNode? node, {bool byKey = false, HeldKeys? held}) {
    final List<PageNode> way = node?.withAncestors.toList() ?? const [];
    bool used = false, leads = true;
    for (final PageNode box in way) {
      if (box.disabled && box.tag.isControl) return;
      final PageTag tag = box.tag;
      if (held != null && tag.onHeldTap != null) {
        tag.onHeldTap!(held);
        used = true;
        leads = false;
      } else if (tag.onTap case final void Function(bool byKey) onTap?) {
        if (held != null && tag.href != null) break;
        onTap(byKey);
        used = true;
        leads = tag.leads;
      }
      if (used) break;
    }
    for (final PageNode box in way) {
      if (_default(box, node!, leads: leads, held: held)) break;
    }
    for (final PageNode box in host.look.nodes.toList()) {
      if (box.tag.onTapOutside case final VoidCallback onTap?
          when box.connected && !way.contains(box)) {
        onTap();
      }
    }
  }

  bool _default(
    PageNode box,
    PageNode target, {
    required bool leads,
    required HeldKeys? held,
  }) {
    final PageTag tag = box.tag;
    if (tag.href case final String href?) {
      if (leads) host.window.follow(href, newTab: tag.newTab || held != null);
      return true;
    }
    if (tag.tag == 'label') {
      final PageNode? control = tag.labelFor == null
          ? box.inside.where((node) => node.tag.isControl).firstOrNull
          : host.look.byId(tag.labelFor!);
      if (control == null || control.contains(target)) return true;
      if (!control.tag.isControl || control.disabled || !control.shows) {
        return true;
      }
      host.focus.give(control, shows: control.tag.isField);
      if (!control.tag.isField && control.tag.tag != 'select') click(control);
      return true;
    }
    if (tag.tag == 'summary') {
      final PageNode? details = box.parent;
      if (details?.tag.tag != 'details') return false;
      details!.unfolded = !details.unfolded;
      host.look.stale = true;
      tag.onFold?.call(details.unfolded);
      details.tag.onFold?.call(details.unfolded);
      return true;
    }
    return tag.isControl;
  }
}
