import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// Only the steps of a look that show or hide a box, or place its children.
typedef _Showing = ({BoxWhen? when, BoxDisplay? display, bool? visible});

/// What the page looks like, as far as it can be told without a layout.
final class PageLook {
  final PageHost host;

  /// Something has changed since the last look.
  bool stale = true;

  /// Goes up with every look.
  int looks = 0;
  List<PageNode> nodes = const [];
  final Map<String, List<PageNode>> _byId = {};
  final Expando<List<_Showing>> _showing = Expando<List<_Showing>>();

  PageLook(this.host);

  PageNode? byId(String id) => _byId[id]?.first;
  Map<String, List<PageNode>> get ids => _byId;

  /// Brings the nodes up to the last build and to the state of the page.
  void refresh() {
    if (!stale) return;
    stale = false;
    looks++;
    _byId.clear();
    final List<PageNode> found = [];
    host.tree.walk((node, parent, children) {
      node
        ..parent = parent
        ..order = found.length
        ..children = children;
      found.add(node);
      if (node.tag.id case final String id) (_byId[id] ??= []).add(node);
    });
    nodes = found;
    final PageNode? top = host.modals.lastOrNull?.node;
    for (final PageNode node in found) {
      if (node.parent == null) {
        _see(node, top, true, true, false, false, false, false);
      }
    }
  }

  void _see(
    PageNode node,
    PageNode? modal,
    bool laidOut,
    bool visible,
    bool inert,
    bool hushed,
    bool disabled,
    bool inModal,
  ) {
    final PageTag tag = node.tag;
    bool shows = laidOut && !tag.closed;
    // The hosts show a popup also beside a trigger that is not seen.
    bool seen = visible || tag.floats && tag.role != 'tooltip';
    if (tag.styles.isNotEmpty) {
      for (final BoxStyle style in tag.styles) {
        for (final _Showing step in _showingOf(style)) {
          if (step.when case final BoxWhen test? when !holds(test, node)) {
            continue;
          }
          if (step.display case final BoxDisplay display?) {
            shows = laidOut && display != BoxDisplay.none;
          }
          seen = step.visible ?? seen;
        }
      }
    }
    final bool inside = inModal || node == modal;
    final bool still = inert || tag.inert;
    final bool off =
        disabled ||
        tag.disabled && tag.isControl ||
        tag.disabled && tag.tag == 'fieldset';
    node
      ..laidOut = shows
      ..visible = seen
      ..inert = still || modal != null && !inside
      ..hushed = hushed || tag.semantics.hidden
      ..disabled = off;
    final bool folded = tag.tag == 'details' && !node.unfolded;
    for (final PageNode child in node.children) {
      final bool kept =
          !folded ||
          child.tag.tag == 'summary' &&
              child == node.children.firstWhere((c) => c.tag.tag == 'summary');
      _see(child, modal, shows && kept, seen, still, node.hushed, off, inside);
    }
  }

  List<_Showing> _showingOf(BoxStyle style) => _showing[style] ??= [
    for (final BoxLayer layer in layersOf([style]))
      if (layer.style.display != null || layer.style.visible != null)
        (
          when: layer.when,
          display: layer.style.display,
          visible: layer.style.visible,
        ),
  ];

  /// The display that the styles give a box, or null for that of its tag.
  BoxDisplay? displayOf(PageNode node) {
    BoxDisplay? display;
    for (final BoxStyle style in node.tag.styles) {
      for (final _Showing step in _showingOf(style)) {
        if (step.display == null) continue;
        if (step.when == null || holds(step.when!, node)) {
          display = step.display;
        }
      }
    }
    return display;
  }

  /// The styles whose conditions hold, laid over each other.
  BoxStyle styleOf(PageNode node) {
    BoxStyle whole = const BoxStyle();
    for (final BoxLayer layer in layersOf(node.tag.styles)) {
      if (layer.when == null || holds(layer.when!, node)) {
        whole = whole.under(layer.style);
      }
    }
    return whole;
  }

  /// Whether the box or one in it moves by itself.
  bool isAnimated(PageNode node) =>
      node.shows &&
      (node.tag.styles.isNotEmpty && styleOf(node).animation != null ||
          node.children.any(isAnimated));

  bool holds(BoxWhen when, PageNode node) => switch (when) {
    WindowAtLeast(:final double width) => host.window.width >= width,
    WindowAtMost(:final double width) => host.window.width <= width,
    BoxAtLeast(:final Length width, :final String container) =>
      _roomIn(container, node) >= _pixels(width),
    BoxAtMost(:final Length width, :final String container) =>
      _roomIn(container, node) <= _pixels(width),
    BoxIs(:final BoxState state) => isIn(state, node),
    GroupIs(:final String group, :final BoxState state) => node.ancestors.any(
      (box) => box.tag.groups.contains(group) && isIn(state, box),
    ),
    PartIs(:final String group, :final BoxState state, :final String? of) =>
      (of == null
              ? [node]
              : node.withAncestors.where((box) => box.tag.groups.contains(of)))
          .any(
            (around) => around.inside.any(
              (box) => box.tag.groups.contains(group) && isIn(state, box),
            ),
          ),
    DeviceIs(:final BoxDevice device) => switch (device) {
      BoxDevice.reducedMotion => host.appearance.reduceMotion,
      BoxDevice.forcedColors => host.appearance.highContrast,
      BoxDevice.dark => host.appearance.brightness == Brightness.dark,
      BoxDevice.coarsePointer => !host.window.hovers,
      BoxDevice.reducedTransparency ||
      BoxDevice.print ||
      BoxDevice.scriptless => false,
    },
    WhenAll(:final List<BoxWhen> of) => of.every((each) => holds(each, node)),
    WhenAny(:final List<BoxWhen> of) => of.any((each) => holds(each, node)),
    WhenNot(:final BoxWhen of) => !holds(of, node),
  };

  bool isIn(BoxState state, PageNode node) {
    final BoxSemantics s = node.tag.semantics;
    return switch (state) {
      BoxState.hovered => node.hovered,
      BoxState.focused => host.focus.node == node && host.focus.shows,
      BoxState.focusWithin => node.contains(host.focus.node),
      BoxState.pressed => node.pressed,
      BoxState.disabled => node.tag.disabled || s.disabled,
      BoxState.open => switch (node.tag.tag) {
        'details' => node.unfolded,
        'dialog' => true,
        _ => s.expanded ?? false,
      },
      BoxState.current => s.current != null,
      BoxState.selected => s.selected ?? false,
      BoxState.checked => !s.mixed && (s.checked ?? false),
      BoxState.invalid => s.invalid,
    };
  }

  /// The width inside the nearest container of that name, by the place that
  /// the test gave to it or to a box around it.
  double _roomIn(String container, PageNode node) {
    for (final PageNode box in node.ancestors) {
      final bool found = box.tag.styles.any(
        (style) => container.isEmpty
            ? style.container != null || style.containsHeight != null
            : style.container == container,
      );
      if (found) return host.window.roomAt(box).width;
    }
    return host.window.width;
  }

  double _pixels(Length length) =>
      length.resolve(
        LengthScale(
          viewportWidth: host.window.width,
          viewportHeight: host.window.height,
        ),
      ) ??
      0;
}
