import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/styled.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';
import 'package:arcane_ui_test/src/driver/themed.dart';

/// Builds a widget tree in memory, in the order in which the hosts build it:
/// parents first, and the end of a state after the build that dropped it.
final class PageTree {
  static const int _limit = 10000;

  final PageHost host;
  PageElement? root;

  /// Builds by the type of the widget.
  final Map<Type, int> builds = {};
  final List<StyledPage> pages = [];

  final List<PageElement> _dirty = [];
  final List<PageElement> _retired = [];
  final Map<Object, HeldElement> _held = {};
  PageElement? _building;

  PageTree(this.host);

  bool get isDirty => _dirty.isNotEmpty;

  /// Puts a widget at the root, over the one that is there.
  void show(Widget widget) => _run(() {
    final PageElement? old = root;
    if (old != null && PageElement.fits(old.widget, widget)) {
      if (!identical(old.widget, widget)) old.update(widget);
      return;
    }
    if (old != null) retire(old);
    root = create(widget)..mount(this, null);
  });

  /// Builds what has asked for it.
  void flush() {
    int rounds = 0;
    while (_dirty.isNotEmpty) {
      if (++rounds > _limit) {
        throw StateError('Each build of the page asks for another one');
      }
      _run(() {
        final List<PageElement> due = _dirty.toList();
        _dirty.clear();
        due.sort((a, b) => a.depth.compareTo(b.depth));
        for (final PageElement element in due) {
          if (element.alive && element.dirty) element.rebuild();
        }
      });
    }
  }

  void _run(void Function() build) {
    host.look.stale = true;
    try {
      build();
    } finally {
      _building = null;
      // A build may have asked for a place, and looked at half a page.
      host.look.stale = true;
      final List<PageElement> gone = _retired.toList();
      _retired.clear();
      gone.sort((a, b) => b.depth.compareTo(a.depth));
      for (final PageElement element in gone) {
        if (element.parent == null) element.unmount();
      }
    }
  }

  /// Takes an element off the page. Its state ends after the build, unless
  /// the build puts it somewhere else.
  void retire(PageElement element) {
    element.parent = null;
    element._rest();
    _retired.add(element);
  }

  void ask(PageElement element) {
    if (!element.alive || element.dirty) return;
    if (_building case final PageElement target?) {
      if (!element.isIn(target)) {
        throw StateError(
          'The build of ${target.widget.runtimeType} changes '
          '${element.widget.runtimeType}, which is not a part of it',
        );
      }
    }
    element.dirty = true;
    _dirty.add(element);
  }

  /// The widgets of a type that are on the page, or in [inside], parents
  /// first. A slot for the platform draws nothing here and always counts.
  List<T> widgets<T extends Widget>([PageNode? inside]) {
    final List<T> found = [];
    bool shows(PageElement element) {
      if (element is TagElement) return element.node?.shows ?? false;
      if (element.widget is PlatformSlot<Object?>) return true;
      bool shown = false;
      element.visit((child) => shown = shown || shows(child));
      return shown;
    }

    void look(PageElement element, bool within) {
      final bool counts = within || element.node == inside;
      if (element.widget case final T widget when counts && shows(element)) {
        found.add(widget);
      }
      element.visit((child) => look(child, counts));
    }

    host.look.refresh();
    if (root case final PageElement root?) look(root, inside == null);
    return found;
  }

  /// Builds the widget again that a node belongs to.
  void wake(PageNode node) {
    PageElement? owner;
    void seek(PageElement element, PageElement? state) {
      final PageElement? nearest = element is StateElement ? element : state;
      if (element is TagElement && element.node == node) owner = nearest;
      if (owner == null) element.visit((child) => seek(child, nearest));
    }

    if (root case final PageElement root?) seek(root, null);
    if (owner case final PageElement owner?) ask(owner);
  }

  /// Hands every node on the page to [link], parents first.
  void walk(
    void Function(PageNode node, PageNode? parent, List<PageNode> children)
    link,
  ) {
    void go(PageElement element, PageNode? parent) {
      PageElement? at = element;
      while (at is ComposedElement) {
        at = at.child;
      }
      if (at is! TagElement) return;
      final PageNode node = at.node!;
      link(node, parent, [
        for (final PageElement child in at.children) ?child.node,
      ]);
      for (final PageElement child in at.children) {
        go(child, node);
      }
    }

    if (root case final PageElement root?) go(root, null);
  }

  void close() {
    final PageElement? element = root;
    if (element == null) return;
    root = null;
    _run(() => retire(element));
  }

  static PageElement create(Widget widget) => switch (widget) {
    StatefulWidget() => StateElement(widget),
    StatelessWidget() => ComposedElement(widget),
    InheritedWidget() => ScopeElement(widget),
    StyledBox(tag: BoxTag.dialog) => ComposedElement(widget),
    PageTag() || StyledBox() || TextRun() => TagElement(widget),
    StyledField() || StyledDrawing() => TagElement(widget),
    StyledPage() => StyledPageElement(widget),
    HeldContent() => HeldElement(widget),
    _ => ComposedElement(widget),
  };
}

/// The place of a widget in the tree.
abstract class PageElement {
  Widget widget;
  late PageTree tree;
  PageElement? parent;
  int depth = 0;
  Map<Type, ScopeElement> scopes = const {}, scopesInside = const {};
  final Set<ScopeElement> _uses = {};
  bool _used = false;
  bool alive = false, dirty = false;

  /// An inherited widget that a build has asked for has changed.
  bool changedAround = false;

  PageElement(this.widget);

  static bool fits(Widget old, Widget next) =>
      old.runtimeType == next.runtimeType &&
      old.key == next.key &&
      _isDialog(old) == _isDialog(next);

  static bool _isDialog(Widget widget) =>
      widget is StyledBox && widget.tag == BoxTag.dialog;

  late final BuildContext context = BuildContext(
    _depend,
    services: tree.host.services,
    confirm: tree.host.confirm,
    notify: tree.host.messages.add,
    reveal: () => tree.host.window.revealNode(node),
    readAppearance: () {
      tree.host.appearanceReaders.add(this);
      return tree.host.appearance;
    },
  );

  InheritedWidget? _depend(Type type) {
    final ScopeElement? scope = scopes[type];
    if (scope == null) return null;
    _uses.add(scope);
    scope.users.add(this);
    return scope.widget as InheritedWidget;
  }

  bool isIn(PageElement other) {
    for (PageElement? at = this; at != null; at = at.parent) {
      if (at == other) return true;
    }
    return false;
  }

  /// The element on the page that stands for this widget.
  PageNode? get node;

  void visit(void Function(PageElement child) visitor);

  void mount(PageTree tree, PageElement? parent) {
    this.tree = tree;
    _place(parent);
    alive = true;
    start();
    rebuild();
  }

  void _place(PageElement? parent) {
    this.parent = parent;
    depth = parent == null ? 0 : parent.depth + 1;
    scopesInside = scopes = parent?.scopesInside ?? const {};
  }

  /// Runs once, ahead of the first build.
  void start() {}

  void update(Widget next) {
    widget = next;
    rebuild();
  }

  void rebuild() {
    changedAround = false;
    if (widget is! DriverPart) {
      tree.builds.update(
        widget.runtimeType,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final PageElement? outer = tree._building;
    tree._building = this;
    try {
      build();
    } finally {
      tree._building = outer;
    }
  }

  void build();

  /// Lets go of a child that another place takes.
  void forget(PageElement child);

  /// The child of the last build brought up to [next].
  PageElement updateChild(PageElement? old, Widget next) {
    if (old != null && old.parent == this) {
      if (identical(old.widget, next)) return old;
      if (fits(old.widget, next)) {
        old.update(next);
        return old;
      }
      tree.retire(old);
    }
    return inflate(next);
  }

  void drop(PageElement child) {
    if (child.parent == this) tree.retire(child);
  }

  PageElement inflate(Widget next) {
    if (next is HeldContent) {
      if (tree._held[next.slot] case final HeldElement held?) {
        held.parent?.forget(held);
        held._move(this);
        if (!identical(held.widget, next)) held.update(next);
        return held;
      }
    }
    return PageTree.create(next)..mount(tree, this);
  }

  /// Goes on in another place of the tree.
  void _move(PageElement parent) {
    final bool used = _used || _uses.isNotEmpty;
    _release();
    _used = false;
    _place(parent);
    alive = true;
    if (used) changedAround = true;
    if (used || dirty || this is StateElement) {
      dirty = false;
      tree.ask(this);
    }
    visit((child) => child._move(this));
  }

  void _rest() {
    _used = _uses.isNotEmpty;
    _release();
    alive = false;
    visit((child) => child._rest());
  }

  void _release() {
    for (final ScopeElement scope in _uses) {
      scope.users.remove(this);
    }
    _uses.clear();
    tree.host.appearanceReaders.remove(this);
  }

  void unmount() {
    visit((child) => child.unmount());
    stop();
  }

  /// Runs once, after the children have ended.
  void stop() {}
}

/// A widget that is drawn by another one.
class ComposedElement extends PageElement {
  PageElement? child;
  ComposedElement(super.widget);

  @override
  void visit(void Function(PageElement child) visitor) {
    if (child case final PageElement child?) visitor(child);
  }

  Widget compose() => switch (widget) {
    final StatelessWidget w => context.guard(
      () => drawInstead(w, context, tree.host) ?? w.build(context),
    ),
    final PlatformSlot<Object?> w =>
      tree.host.slots?.build(w, (inner) => inner) ?? w.fallback,
    _ => drawThemed(widget, context, tree.host),
  };

  @override
  PageNode? get node => child?.node;

  @override
  void forget(PageElement child) => this.child = null;

  @override
  void build() {
    final Widget next;
    try {
      next = compose();
    } finally {
      // What a build asks of itself has no effect, and later calls do.
      dirty = false;
    }
    child = updateChild(child, next);
  }
}

final class StateElement extends ComposedElement {
  late final StateBinding binding;
  StateElement(super.widget);

  @override
  void start() {
    binding = StateBinding(widget as StatefulWidget, context, (change) {
      change();
      tree.ask(this);
    });
    binding.state.didChangeDependencies();
  }

  @override
  void update(Widget next) {
    binding.update(next as StatefulWidget);
    super.update(next);
  }

  @override
  void rebuild() {
    if (changedAround) binding.state.didChangeDependencies();
    super.rebuild();
  }

  @override
  Widget compose() => binding.build();

  @override
  void stop() => binding.dispose();
}

final class ScopeElement extends ComposedElement {
  final Set<PageElement> users = {};
  ScopeElement(super.widget);

  @override
  void _place(PageElement? parent) {
    super._place(parent);
    scopesInside = {...scopes, widget.runtimeType: this};
  }

  @override
  void update(Widget next) {
    final InheritedWidget old = widget as InheritedWidget;
    widget = next;
    if ((next as InheritedWidget).updateShouldNotify(old)) {
      for (final PageElement user in users.toList()) {
        user.changedAround = true;
        tree.ask(user);
      }
    }
    rebuild();
  }

  @override
  Widget compose() => (widget as InheritedWidget).child;
}

/// Hands its page to the keys and links around it.
final class StyledPageElement extends ComposedElement {
  StyledPageElement(super.widget);

  StyledPage get _page => widget as StyledPage;

  @override
  void start() => tree.pages.add(_page);

  @override
  void update(Widget next) {
    tree.pages[tree.pages.indexOf(_page)] = next as StyledPage;
    super.update(next);
  }

  @override
  void stop() => tree.pages.remove(_page);

  @override
  Widget compose() =>
      PageWindowScope(window: tree.host.window, child: _page.child);
}

/// Keeps its content while other widgets come and go around it.
final class HeldElement extends ComposedElement {
  HeldElement(super.widget);

  Object get _slot => (widget as HeldContent).slot;

  @override
  void start() => tree._held[_slot] = this;

  @override
  void update(Widget next) {
    tree._held.remove(_slot);
    tree._held[(next as HeldContent).slot] = this;
    super.update(next);
  }

  @override
  void stop() {
    if (tree._held[_slot] == this) tree._held.remove(_slot);
  }

  @override
  Widget compose() => (widget as HeldContent).child;
}

/// A widget that is an element of the page itself.
final class TagElement extends PageElement {
  List<PageElement> children = const [];
  TagElement(super.widget);

  PageNode? _node;
  @override
  PageNode? get node => _node;

  @override
  void visit(void Function(PageElement child) visitor) =>
      children.forEach(visitor);

  @override
  void forget(PageElement child) => children = [...children]..remove(child);

  @override
  void build() {
    final PageTag tag = switch (widget) {
      final PageTag tag => tag,
      _ => drawStyled(widget, tree.host, () => _node!),
    };
    if (_node case final PageNode node?) {
      if (node.tag.ref != tag.ref) node.tag.ref?.node = null;
      node.take(tag);
    } else {
      _node = PageNode(tag)
        ..unfolded = tag.open
        ..write(tag.isField ? tag.text ?? '' : '');
      if (tag.autofocus) tree.host.focus.wants(_node!);
    }
    tag.ref?.node = _node;
    children = _updateChildren(children, tag.children);
  }

  @override
  void stop() {
    _node!.connected = false;
    if (_node!.tag.ref case final PageRef ref? when ref.node == _node) {
      ref.node = null;
    }
  }

  /// Pairs the children by type and key: from the top, then from the bottom,
  /// and what is left between them by key.
  List<PageElement> _updateChildren(List<PageElement> old, List<Widget> next) {
    if (next.isEmpty) {
      old.forEach(drop);
      return const [];
    }
    _rejectTwins(next);
    if (old.isEmpty) return [for (final Widget child in next) inflate(child)];

    int top = 0, oldEnd = old.length, end = next.length;
    final List<PageElement?> made = List<PageElement?>.filled(end, null);
    while (top < oldEnd &&
        top < end &&
        PageElement.fits(old[top].widget, next[top])) {
      made[top] = updateChild(old[top], next[top]);
      top++;
    }
    int below = 0;
    while (top < oldEnd &&
        top < end &&
        PageElement.fits(old[oldEnd - 1].widget, next[end - 1])) {
      oldEnd--;
      end--;
      below++;
    }
    final Map<Key, PageElement> keyed = {};
    for (final PageElement child in old.sublist(top, oldEnd)) {
      if (child.widget.key case final Key key?) {
        keyed[key] = child;
      } else {
        drop(child);
      }
    }
    for (; top < end; top++) {
      final Widget child = next[top];
      PageElement? match = child.key == null ? null : keyed[child.key];
      if (match != null && PageElement.fits(match.widget, child)) {
        keyed.remove(child.key);
      } else {
        match = null;
      }
      made[top] = updateChild(match, child);
    }
    for (int i = 0; i < below; i++) {
      made[end + i] = updateChild(old[oldEnd + i], next[end + i]);
    }
    keyed.values.forEach(drop);
    return made.cast<PageElement>();
  }

  void _rejectTwins(List<Widget> next) {
    Set<Key>? keys;
    for (final Widget child in next) {
      final Key? key = child.key;
      if (key == null || (keys ??= {}).add(key)) continue;
      final Object name = key is ValueKey<Object?> ? key.value ?? key : key;
      throw StateError(
        'Two children of one ${widget.runtimeType} have the key $name',
      );
    }
  }
}
