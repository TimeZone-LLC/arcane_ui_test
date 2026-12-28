import 'dart:async';
import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';

/// What a test has said about the place of a box.
typedef _Place = ({BoxArea area, double contentWidth, double contentHeight});

/// An address that the page has been at, with how much the history of the app
/// held there.
typedef _Step = ({Uri at, int depth});

typedef _Watcher = ({String id, ValueChanged<bool> tell});

/// The window around a page in memory.
///
/// It has no layout. [areaOf] and [scrollOf] know a box after [place], and a
/// list that shows only the rows in sight needs that as well.
final class MemoryWindow implements PageWindow {
  final PageHost _host;
  double _width, _height;
  final bool _hovers;
  @override
  final bool isApple;

  /// The last text that went to the clipboard.
  String? clipboard;

  /// Whether the platform allows [copy].
  bool copies = true;

  /// The values that the page keeps for later visits.
  final Map<String, String> remembered;

  /// The addresses that the page has left to the platform, such as those of
  /// other sites and those with a tab of their own.
  final List<String> opened = [];

  /// The ids that the page has scrolled to.
  final List<String> revealed = [];

  /// Whether the page is kept from scrolling.
  bool get isHeld => _held;
  bool _held = false;

  /// By the id of a box, or by the box where it has none.
  final Map<Object, _Place> _places = {};
  final Map<Object, List<VoidCallback>> _scrolls = {};
  final List<VoidCallback> _sizes = [];
  final List<VoidCallback> _layouts = [];
  final Map<String, List<VoidCallback>> _boxSizes = {};
  final Map<_Watcher, bool?> _watchers = {};
  final List<_Step> _steps;
  int _asked = 0;
  double _pageX = 0, _pageY = 0;

  /// How much there is on the page to scroll.
  double contentWidth = 0, contentHeight = 0;

  MemoryWindow(
    this._host, {
    required this._width,
    required this._height,
    required this._hovers,
    required this.isApple,
    required this.remembered,
    required Uri address,
  }) : _steps = [(at: address, depth: 0)];

  /// Leads links to an address like `#/shop` into the history of the app, and
  /// keeps the address with it.
  void joinHistory() {
    final MemoryHistory history = _host.history;
    final Uri first = history.location;
    _steps.first = (
      at: first.path == '/' ? address : address.replace(fragment: '$first'),
      depth: _depth,
    );
    final VoidCallback? own = history.onStackChanged;
    history.onStackChanged = () {
      own?.call();
      _followHistory();
    };
    _joined = true;
  }

  bool _joined = false;
  int get _depth => _joined ? _host.history.snapshot().length : 0;

  void _followHistory() {
    final int depth = _depth;
    final Uri at = address.replace(fragment: '${_host.history.location}');
    if (depth > _steps.last.depth) return _steps.add((at: at, depth: depth));
    while (_steps.length > 1 && _steps.last.depth > depth) {
      _steps.removeLast();
    }
    if (_steps.last.depth == depth && _steps.last.at.fragment != at.fragment) {
      if (_isRoute(_steps.last.at)) _steps.last = (at: at, depth: depth);
    }
  }

  static bool _isRoute(Uri at) => at.fragment.startsWith('/');

  @override
  double get width => _width;
  @override
  double get height => _height;
  @override
  bool get hovers => _hovers;

  void resize(double width, double height) {
    _width = width;
    _height = height;
    _host.look.stale = true;
    _tell(_layouts);
    _tell(_sizes);
  }

  static void _tell(List<VoidCallback>? followers) {
    for (final VoidCallback follower in followers?.toList() ?? const []) {
      if (followers!.contains(follower)) follower();
    }
  }

  static VoidCallback _join(List<VoidCallback> followers, VoidCallback one) {
    // Wrapped, so the same callback can follow twice.
    void follower() => one();
    followers.add(follower);
    return () => followers.remove(follower);
  }

  /// Runs when the window or a known box has another size.
  VoidCallback onLayout(VoidCallback callback) => _join(_layouts, callback);

  PageNode? _find(String id) {
    _host.look.refresh();
    return _host.look.byId(id);
  }

  // Places

  /// Says where a box is and how much there is in it to scroll. Whatever asks
  /// for its size hears of the change.
  void place(
    String id,
    BoxArea area, {
    double? contentWidth,
    double? contentHeight,
  }) => _put(id, area, contentWidth, contentHeight);

  void placeNode(
    PageNode node,
    BoxArea area, {
    double? contentWidth,
    double? contentHeight,
  }) => _put(node.tag.id ?? node, area, contentWidth, contentHeight);

  void _put(Object box, BoxArea area, double? width, double? height) {
    _places[box] = (
      area: area,
      contentWidth: width ?? area.width,
      contentHeight: height ?? area.height,
    );
    _host.look.stale = true;
    _tell(_layouts);
    if (box is String) _tell(_boxSizes[box]);
    // On a real page its place was known from the first build on.
    final PageNode? node = box is String ? _find(box) : box as PageNode;
    if (node != null) _host.tree.wake(node);
  }

  _Place? _placeOf(PageNode? node) =>
      node == null ? null : _places[node.tag.id ?? node];

  /// The place that a test has given to a box. The only box in one that
  /// scrolls takes that of its contents.
  BoxArea? areaKnown(PageNode node) {
    if (_placeOf(node) case final _Place place?) return place.area;
    final PageNode? around = node.parent;
    final _Place? outer = _placeOf(around);
    if (around == null ||
        outer == null ||
        outer.contentHeight <= outer.area.height ||
        around.children.any(
          (child) => child != node && child.laidOut && !_floats(child),
        )) {
      return null;
    }
    return BoxArea(
      outer.area.left - around.scrollX,
      outer.area.top - around.scrollY,
      outer.contentWidth,
      outer.contentHeight,
    );
  }

  bool _floats(PageNode node) => switch (_host.look.styleOf(node).position) {
    BoxPosition.absolute || BoxPosition.fixed => true,
    _ => false,
  };

  /// Moves the known boxes along with what they are in.
  void _shift(Iterable<PageNode> nodes, double dx, double dy) {
    for (final PageNode node in nodes) {
      final Object box = node.tag.id ?? node;
      final _Place? place = _places[box];
      if (place == null) continue;
      final BoxArea area = place.area;
      _places[box] = (
        area: BoxArea(area.left + dx, area.top + dy, area.width, area.height),
        contentWidth: place.contentWidth,
        contentHeight: place.contentHeight,
      );
    }
  }

  /// The place of what is in the nearest known box around a node, or on the
  /// page, as far as it is scrolled.
  BoxArea contentsAround(PageNode node) {
    final PageNode? box = node.ancestors
        .where((PageNode box) => areaKnown(box) != null)
        .firstOrNull;
    final BoxArea area = roomAt(box);
    return BoxArea(
      area.left - (box?.scrollX ?? _pageX),
      area.top - (box?.scrollY ?? _pageY),
      area.width,
      area.height,
    );
  }

  /// The nearest known box around a node, or the window.
  BoxArea roomAt(PageNode? node) {
    for (final PageNode box in node?.withAncestors ?? const <PageNode>[]) {
      if (areaKnown(box) case final BoxArea area?) return area;
    }
    return BoxArea(0, 0, _width, _height);
  }

  @override
  BoxArea? areaOf(String id) {
    final PageNode? node = _find(id);
    return node == null || !node.laidOut ? null : areaKnown(node);
  }

  @override
  VoidCallback onSize(String id, VoidCallback callback) {
    final VoidCallback stop = _join(_boxSizes[id] ??= [], callback);
    // A browser reports the first size as well.
    if (_find(id) != null) _host.afterBuild(callback);
    return stop;
  }

  @override
  VoidCallback onResize(VoidCallback callback) => _join(_sizes, callback);

  // Scrolling

  @override
  PageScroll get scroll => _MemoryScroll(this, null);

  @override
  PageScroll? scrollOf(String id) {
    final PageNode? node = _find(id);
    return node == null || !node.laidOut ? null : _MemoryScroll(this, node);
  }

  PageScroll scrollIn(PageNode node) => _MemoryScroll(this, node);

  @override
  PageScroll scrollAround(String id) {
    for (final PageNode box in _find(id)?.ancestors ?? const <PageNode>[]) {
      final _Place? place = _placeOf(box);
      if (place != null && place.contentHeight > place.area.height) {
        return _MemoryScroll(this, box);
      }
    }
    return scroll;
  }

  @override
  void reveal(String id, {bool smooth = false, bool nearest = false}) {
    if (_find(id) != null) revealed.add(id);
  }

  void revealNode(PageNode? node) {
    if (node?.tag.id case final String id) revealed.add(id);
  }

  @override
  void holdScroll(bool held) => _held = held;

  @override
  VoidCallback watch(String id, ValueChanged<bool> onSight) {
    final _Watcher watcher = (id: id, tell: onSight);
    _watchers[watcher] = null;
    return () => _watchers.remove(watcher);
  }

  /// Tells those who watch a box whether it has come into sight.
  void lookAround() {
    for (final _Watcher watcher in _watchers.keys.toList()) {
      final PageNode? node = _find(watcher.id);
      final BoxArea? area = node == null ? null : areaKnown(node);
      final bool seen =
          node != null &&
          node.laidOut &&
          (area == null ||
              area.right > 0 &&
                  area.bottom > 0 &&
                  area.left < _width &&
                  area.top < _height);
      if (!_watchers.containsKey(watcher) || _watchers[watcher] == seen) {
        continue;
      }
      // Nobody hears of a box before it is on the page.
      if (node == null && _watchers[watcher] == null) continue;
      _watchers[watcher] = seen;
      watcher.tell(seen);
    }
  }

  // Keys and focus

  /// Those who hear the keys of the page, in the order in which they came.
  final List<KeyHandler> keys = [];

  @override
  VoidCallback onKey(KeyHandler handler) {
    keys.add(handler);
    return () => keys.remove(handler);
  }

  @override
  bool get hasFocus => _host.focus.node != null;
  @override
  bool holdsFocus(String id) {
    final PageNode? node = _host.focus.node;
    return node != null && (_find(id)?.contains(node) ?? false);
  }

  @override
  bool get showsFocus => _host.focus.shows;

  @override
  void focus(String id, {bool scrolls = true, bool selects = true}) {
    if (_find(id) case final PageNode node?) {
      _host.focus.giveTo(node, selects: selects);
    }
  }

  @override
  void moveFocus(List<String> ids, int step, {bool wraps = false}) {
    final List<PageNode> boxes = [for (final String id in ids) ?_find(id)];
    final List<PageNode> controls = [
      for (final PageNode node in _host.look.nodes)
        if (node.takesFocus &&
            (node.tag.isControl || (node.tag.tabIndex ?? -1) >= 0) &&
            boxes.any((box) => box.contains(node)))
          node,
    ];
    if (controls.isEmpty) return;
    final int last = controls.length - 1;
    final int at = controls.indexWhere((node) => node == _host.focus.node);
    _host.focus.giveTo(
      controls[at < 0
          ? (step < 0 ? last : 0)
          : wraps
          ? (at + step) % controls.length
          : (at + step).clamp(0, last)],
    );
  }

  // Addresses

  @override
  Uri get address => _steps.last.at;

  PageRoutes? get _routes => _host.tree.pages.lastOrNull?.routes;

  @override
  void open(String href) => follow(href);

  @override
  void rename(String href) => _rename(address.resolve(href));

  void _rename(Uri at) => _steps.last = (at: at, depth: _depth);
  void _add(Uri at) => _steps.add((at: at, depth: _depth));

  void follow(String href, {bool newTab = false}) {
    final Uri next = address.resolve(href);
    final PageRoutes? routes = _routes;
    final bool own =
        next.scheme == address.scheme && next.authority == address.authority;
    if (newTab || !own || routes == null && !_isHere(next)) {
      opened.add(href);
    } else if (_joined && _isRoute(next) && _isHere(next)) {
      _host.history.open(Uri.parse(next.fragment));
    } else if (_isHere(next)) {
      _add(next);
      _arrive();
    } else {
      _ask(routes!, next, () => _add(next), () => opened.add(href));
    }
  }

  /// Goes back one step. Returns false at the first page.
  bool back() {
    if (_steps.length < 2 ||
        _steps.last.depth > _steps[_steps.length - 2].depth) {
      if (!_host.history.canPop) return false;
      _host.history.back();
      return true;
    }
    final Uri next = _steps[_steps.length - 2].at;
    final PageRoutes? routes = _routes;
    if (_isHere(next) || routes == null) {
      _steps.removeLast();
      return true;
    }
    _ask(routes, next, _steps.removeLast, () => opened.add('$next'));
    return true;
  }

  bool _isHere(Uri other) =>
      other.scheme == address.scheme &&
      other.authority == address.authority &&
      other.path == address.path &&
      other.query == address.query;

  void _ask(
    PageRoutes routes,
    Uri next,
    VoidCallback onDrawn,
    VoidCallback onRefused,
  ) {
    final int run = ++_asked;
    void answer(bool drawn) {
      if (run != _asked) return;
      if (!drawn) return onRefused();
      onDrawn();
      _host.afterBuild(_arrive);
    }

    final FutureOr<bool> drawn = routes.open(next);
    if (drawn is Future<bool>) {
      unawaited(drawn.then(answer));
    } else {
      answer(drawn);
    }
  }

  void _arrive() {
    final String? id = address.fragment.isEmpty
        ? _routes?.focus
        : Uri.decodeComponent(address.fragment);
    if (id == null) return;
    if (address.fragment.isNotEmpty) reveal(id);
    focus(id);
  }

  // The platform

  @override
  void afterBuild(VoidCallback callback) => _host.afterBuild(callback);

  static const Duration _frame = Duration(microseconds: 16667);

  @override
  VoidCallback everyFrame(ValueChanged<Duration> onFrame) => _host.time.zone
      .run(() => Timer.periodic(_frame, (_) => onFrame(_host.time.now)))
      .cancel;

  @override
  Future<bool> copy(String text) async {
    if (copies) clipboard = text;
    return copies;
  }

  @override
  void remember(String name, String? value) {
    if (value == null) {
      remembered.remove(name);
    } else {
      remembered[name] = value;
    }
  }

  @override
  String? recall(String name) => remembered[name];

  @override
  final PageFullScreen fullScreen = _MemoryFullScreen();

  final List<
    ({ValueChanged<bool> onHover, ValueChanged<List<PageFile>> onDrop})
  >
  _files = [];

  @override
  bool get takesFiles => _hovers;

  @override
  VoidCallback onFiles({
    required ValueChanged<bool> onHover,
    required ValueChanged<List<PageFile>> onDrop,
  }) {
    final ({ValueChanged<bool> onHover, ValueChanged<List<PageFile>> onDrop})
    follower = (onHover: onHover, onDrop: onDrop);
    _files.add(follower);
    return () => _files.remove(follower);
  }

  /// Whether anything on the page waits for files.
  bool get awaitsFiles => _files.isNotEmpty;

  void hoverFiles(bool over) {
    for (final follower in _files.toList()) {
      follower.onHover(over && follower == _files.lastOrNull);
    }
  }

  void dropFiles(List<PageFile> files) {
    final follower = _files.lastOrNull;
    hoverFiles(false);
    follower?.onDrop(files);
  }
}

final class _MemoryFullScreen implements PageFullScreen {
  final List<VoidCallback> _followers = [];
  String? _box;

  @override
  bool get isSupported => true;
  @override
  String? get box => _box;

  void _set(String? box) {
    if (box == _box) return;
    _box = box;
    MemoryWindow._tell(_followers);
  }

  @override
  Future<bool> enter(String id) async {
    _set(id);
    return true;
  }

  @override
  Future<void> leave() async => _set(null);

  @override
  VoidCallback follow(VoidCallback onChange) =>
      MemoryWindow._join(_followers, onChange);
}

final class _MemoryScroll implements PageScroll {
  final MemoryWindow _window;

  /// Null for the page itself.
  final PageNode? _node;
  const _MemoryScroll(this._window, this._node);

  _Place? get _place => _window._placeOf(_node);

  double get _contentWidth =>
      _node == null ? _window.contentWidth : _place?.contentWidth ?? 0;
  double get _contentHeight => _node == null
      ? _window.contentHeight
      : _node.tag.extent?.content ?? _place?.contentHeight ?? 0;

  @override
  double get x => _node?.scrollX ?? _window._pageX;
  @override
  double get y => _node?.scrollY ?? _window._pageY;
  @override
  double get maxX => math.max(0, _contentWidth - width).toDouble();
  @override
  double get maxY => math.max(0, _contentHeight - height).toDouble();
  @override
  double get width => area.width;
  @override
  double get height => _node?.tag.extent?.height ?? area.height;
  @override
  BoxArea get area => _window.roomAt(_node);

  @override
  void moveTo({double? x, double? y, bool smooth = false}) {
    final double left = (x ?? this.x).clamp(0, maxX);
    final double top = (y ?? this.y).clamp(0, maxY);
    if (left == this.x && top == this.y) return;
    final double dx = this.x - left, dy = this.y - top;
    _window._host.look.refresh();
    _window._shift(_node?.inside ?? _window._host.look.nodes, dx, dy);
    if (_node case final PageNode node?) {
      node
        ..scrollX = left
        ..scrollY = top;
      node.tag.onScroll?.call(top);
    } else {
      _window
        .._pageX = left
        .._pageY = top;
    }
    MemoryWindow._tell(_window._scrolls[_node ?? _window]);
  }

  @override
  VoidCallback follow(VoidCallback onScroll) =>
      MemoryWindow._join(_window._scrolls[_node ?? _window] ??= [], onScroll);
}
