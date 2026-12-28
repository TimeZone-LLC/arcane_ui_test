import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/keys.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/pointer.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// Says what a test has looked for or tried, and shows the page as it was.
final class PageFailure implements Exception {
  final String message;
  const PageFailure(this.message);

  /// With the [host], the outline of its page follows the message.
  factory PageFailure.on(PageHost host, String message) {
    const int most = 120;
    final List<String> lines = host.names.outline();
    return PageFailure(
      [
        message,
        '',
        lines.isEmpty ? 'The page is empty.' : 'The page:',
        ...lines.take(most),
        if (lines.length > most) '... and ${lines.length - most} more lines',
      ].join('\n'),
    );
  }

  @override
  String toString() => message;
}

/// Whether [text] is what [wanted] asks for: all of it for a string, any part
/// of it for a [RegExp].
bool _fits(Pattern wanted, String text) => wanted is String
    ? text == wanted.replaceAll(RegExp(r'\s+'), ' ').trim()
    : text.contains(wanted);

String _quote(Pattern wanted) =>
    wanted is RegExp ? '/${wanted.pattern}/' : '"$wanted"';

/// Looks for elements on the page, or inside those that another search finds.
///
/// A string has to be the whole name or text, and a [RegExp] any part of it.
/// What is hidden, inert or behind a dialog is not found, except by [byId].
abstract class PageSearch {
  const PageSearch();

  PageHost get host;

  /// The elements to look through, in the order of the page.
  Iterable<PageNode> get searched;

  /// Follows the name of a search in this scope, or is empty.
  String get scopeName;

  PageFind _look(String what, bool Function(PageNode node) fits) => PageFind._(
    host,
    '$what$scopeName',
    () => searched.where((node) => node.spoken && fits(node)),
    () => searched.where((node) => !node.spoken && fits(node)),
  );

  /// Elements with a role such as `button`, `tab` or `treeitem`, or with a
  /// native tag such as `h2`, by the name that a screen reader says.
  PageFind role(String role, [Pattern? name]) => _roles({role}, role, name);

  PageFind _roles(Set<String> roles, String title, Pattern? name) => _look(
    name == null ? title : '$title ${_quote(name)}',
    (node) =>
        !node.isText &&
        (roles.contains(host.names.roleOf(node)) ||
            node.tag.role == null && roles.contains(node.tag.tag)) &&
        (name == null || _fits(name, host.names.nameOf(node))),
  );

  PageFind button([Pattern? name]) => role('button', name);
  PageFind link([Pattern? name]) => role('link', name);
  PageFind heading([Pattern? name]) => role('heading', name);
  PageFind tab([Pattern? name]) => role('tab', name);
  PageFind option([Pattern? name]) => role('option', name);

  /// Everything that holds a value: text fields, selects, sliders, switches,
  /// checkboxes and radio buttons.
  PageFind field([Pattern? name]) => _roles(
    const {
      'textbox',
      'searchbox',
      'spinbutton',
      'combobox',
      'slider',
      'switch',
      'checkbox',
      'radio',
    },
    'field',
    name,
  );

  /// The items of open menus, also those with a mark.
  PageFind menuItem([Pattern? name]) => _roles(
    const {'menuitem', 'menuitemcheckbox', 'menuitemradio'},
    'menu item',
    name,
  );

  PageFind dialog([Pattern? name]) =>
      _roles(const {'dialog', 'alertdialog'}, 'dialog', name);

  /// The innermost elements with this text, whatever their role is.
  PageFind text(Pattern words) {
    bool has(PageNode node) => _fits(words, host.names.wordsOf(node));
    Iterable<PageNode> search({required bool spoken}) {
      final Set<PageNode> all = searched.toSet();
      return all.where(
        (node) =>
            node.spoken == spoken &&
            has(node) &&
            // Words without an element of their own in here stand for it.
            (node.isText
                ? !all.contains(node.parent)
                : !node.children.any((child) => !child.isText && has(child))),
      );
    }

    return PageFind._(
      host,
      'text ${_quote(words)}$scopeName',
      () => search(spoken: true),
      () => search(spoken: false),
    );
  }

  /// A search for elements that the driver has already found.
  PageFind found(String what, Iterable<PageNode> Function() nodes) =>
      PageFind._(host, what, nodes, () => const []);

  /// The element with an id, also while it is hidden.
  PageFind byId(String id) => found(
    'element with the id "$id"$scopeName',
    () => searched.where((node) => node.tag.id == id),
  );

  /// The widgets of a type in here, as far as something of them shows, for
  /// what a test asks a widget itself. A [PlatformSlot] always counts.
  List<T> widgets<T extends Widget>() => host.tree.widgets<T>();
}

/// The elements that a search finds, looked up anew each time they are used.
///
/// Most members need exactly one element and fail with the outline of the page
/// otherwise. [first], [last] and [at] choose among several.
final class PageFind extends PageSearch {
  @override
  final PageHost host;
  final String _what;
  final Iterable<PageNode> Function() _found, _hidden;
  const PageFind._(this.host, this._what, this._found, this._hidden);

  @override
  Iterable<PageNode> get searched {
    final List<PageNode> around = _nodes;
    if (around.length == 1) return around.single.inside;
    final Set<PageNode> all = {
      for (final PageNode node in around) ...node.inside,
    };
    return all;
  }

  @override
  String get scopeName => ' in $_what';

  @override
  List<T> widgets<T extends Widget>() => [
    for (final PageNode node in _nodes) ...host.tree.widgets<T>(node),
  ];

  List<PageNode> get _nodes {
    host.look.refresh();
    return _found().toList();
  }

  /// What the search is for, with what it finds right now.
  @override
  String toString() {
    final List<PageNode> found = _nodes;
    return found.isEmpty
        ? '$_what (not on the page)'
        : '$_what: ${found.map(host.names.describe).join(', ')}';
  }

  // Choosing

  int get count => _nodes.length;
  bool get exists => _nodes.isNotEmpty;

  /// One search for each element found now.
  List<PageFind> get all => [
    for (final (int index, PageNode node) in _nodes.indexed)
      found('number ${index + 1} of $_what', () => [if (node.connected) node]),
  ];

  PageFind get first => at(0);
  PageFind get last => PageFind._(host, 'the last $_what', () {
    final PageNode? node = _found().lastOrNull;
    return [?node];
  }, _hidden);

  PageFind at(int index) => PageFind._(
    host,
    'number ${index + 1} of $_what',
    () => _found().skip(index).take(1),
    _hidden,
  );

  PageNode get _one {
    final List<PageNode> found = _nodes;
    if (found.length == 1) return found.single;
    if (found.isNotEmpty) {
      throw PageFailure.on(
        host,
        '${found.length} elements are $_what:\n'
        '${found.take(8).map((node) => '  ${_describe(node)}').join('\n')}',
      );
    }
    final List<PageNode> hidden = _hidden().take(3).toList();
    throw PageFailure.on(
      host,
      hidden.isEmpty
          ? 'Nothing on the page is $_what.'
          : 'Nothing in reach is $_what. This is ${_why(hidden.first)}:\n'
                '${hidden.map((node) => '  ${_describe(node)}').join('\n')}',
    );
  }

  static String _why(PageNode node) => !node.shows
      ? 'hidden'
      : node.inert
      ? 'behind a dialog, or inert'
      : 'kept from screen readers';

  /// An element with the nearest named one around it, to tell twins apart.
  String _describe(PageNode node) {
    final String self = host.names.describe(node);
    for (final PageNode box in node.ancestors) {
      final String? role = host.names.roleOf(box);
      final String name = role == null ? '' : host.names.nameOf(box);
      if (name.isNotEmpty) return '$self in $role "$name"';
    }
    return self;
  }

  /// Fails unless something is found, and shows the page then.
  void mustExist() {
    if (!exists) _one;
  }

  /// Fails while anything is found.
  void mustBeGone() {
    final List<PageNode> found = _nodes;
    if (found.isEmpty) return;
    throw PageFailure.on(
      host,
      'This should not be on the page: ${_describe(found.first)}',
    );
  }

  // Reading

  String get name => host.names.nameOf(_one);
  String? get roleName => host.names.roleOf(_one);

  /// Everything to read in the element, in one line.
  String get words => host.names.wordsOf(_one);

  /// The text in a field, the words of a slider or the choice of a select.
  String get value =>
      host.names.valueOf(_one) ??
      (throw PageFailure.on(host, '$_what holds no value'));

  /// What a screen reader adds to the name: hints, and the notes and problems
  /// that belong to a field.
  String get description {
    final PageTag tag = _one.tag;
    final Iterable<PageNode> notes = [
      for (final String id in (tag.semantics.describedBy ?? '').split(
        RegExp(r'\s+'),
      ))
        ?host.look.byId(id),
    ];
    return [?tag.hint, ...notes.map(host.names.wordsOf)].join(' ').trim();
  }

  String? get id => _one.tag.id;
  bool get isFocused => _one == host.focus.node;
  bool get isDisabled {
    final PageNode node = _one;
    return node.disabled || node.tag.disabled || node.tag.semantics.disabled;
  }

  /// Whether a field shows a text that nobody can change.
  bool get isReadOnly => _one.tag.readOnly;

  /// Whether it or something in it runs an animation right now, such as the
  /// light of a `WorkRow` that has just got another `lit`.
  bool get isAnimated => host.look.isAnimated(_one);

  /// Whether a reader sees it, for an element found by its id.
  bool get isShown => _one.shows;
  bool get isChecked {
    final BoxSemantics semantics = _one.tag.semantics;
    return !semantics.mixed && (semantics.checked ?? false);
  }

  /// Whether only some of what a checkbox stands for is chosen.
  bool get isMixed => _one.tag.semantics.mixed;
  bool get isSelected => _one.tag.semantics.selected ?? false;
  bool get isPressed => _one.tag.semantics.pressed ?? false;
  bool get isExpanded {
    final PageNode node = _one;
    return node.tag.tag == 'details'
        ? node.unfolded
        : node.tag.semantics.expanded ?? false;
  }

  /// Everything that the element says to a screen reader.
  BoxSemantics get semantics => _one.tag.semantics;

  /// The styles whose conditions hold right now, laid over each other. Only a
  /// widget with styles of its own has any.
  BoxStyle get style => host.look.styleOf(_one);

  // Pointer

  PageNode _enabled(String deed) {
    final PageNode node = _one;
    if (node.disabled ||
        node.tag.disabled && node.tag.isControl ||
        node.tag.semantics.disabled && node.tag.onTap == null) {
      throw PageFailure.on(host, 'Cannot $deed $_what: it is disabled.');
    }
    return node;
  }

  void _needsMouse(String deed) {
    if (host.window.hovers) return;
    throw PageFailure('Cannot $deed $_what: this page has a finger, no mouse.');
  }

  /// Taps it as a mouse or a finger does, with what the platform makes of it:
  /// the focus moves, menus elsewhere close, a link leads on, and a label
  /// hands the tap to its control.
  void tap({
    bool shift = false,
    bool control = false,
    bool alt = false,
    bool meta = false,
  }) {
    final PageNode node = _enabled('tap');
    final HeldKeys? held = shift || control || alt || meta
        ? HeldKeys(shift: shift, control: control, alt: alt, meta: meta)
        : null;
    host.pointer.tap(node, held: held);
  }

  void doubleTap() => host.pointer.doubleTap(_enabled('tap'));

  /// The right button of a mouse.
  void secondaryTap() {
    _needsMouse('press the right button on');
    host.pointer.secondaryTap(_one);
  }

  /// Turns the wheel over it, by pixels to the right and down. The page itself
  /// scrolls by [scrollTo].
  void wheel({double across = 0, double down = 0, HeldKeys? keys}) {
    _needsMouse('turn the wheel over');
    host.pointer.wheel(_one, across: across, down: down, keys: keys);
  }

  /// Rests on it for as long as a finger does to open a menu.
  void longPress() => host.pointer.longPress(_one);

  /// Lets the mouse rest over it until it goes somewhere else.
  void hover() {
    _needsMouse('hover over');
    final PageNode node = _one;
    host.act(() => host.pointer.rest(node));
  }

  /// Puts the pointer down on it for a drag. Places count from the middle of
  /// the box, where the test has given it one, and else from the corner of the
  /// window.
  PageGrip grab() {
    final PageNode node = _enabled('drag');
    host.pointer.down(node);
    return PageGrip._(host);
  }

  void drag(double dx, double dy) => grab()
    ..moveBy(dx, dy)
    ..release();

  /// Drags it onto the middle of another element. Both need a [place].
  void dragTo(PageFind target) => grab()
    ..moveTo(target)
    ..release();

  /// Scrolls the content of the box, as far as it goes.
  void scrollTo(double y) {
    final PageNode node = _one;
    host.act(() => host.window.scrollIn(node).moveTo(y: y));
  }

  // Places

  /// Says where it is in the window, and how much there is in it to scroll.
  /// What is placed inside moves along when it scrolls.
  void place(BoxArea area, {double? contentWidth, double? contentHeight}) {
    final PageNode node = _one;
    host.act(
      () => host.window.placeNode(
        node,
        area,
        contentWidth: contentWidth,
        contentHeight: contentHeight,
      ),
    );
  }

  /// Puts all that is found one under another, each with a [height], from the
  /// upper edge of the placed box around them. It is how rows get the places
  /// that a drag needs.
  void stack(double height) {
    final List<PageNode> found = _nodes;
    if (found.isEmpty) _one;
    final BoxArea around = host.window.contentsAround(found.first);
    host.act(() {
      for (final (int index, PageNode node) in found.indexed) {
        final BoxArea area = BoxArea(
          around.left,
          around.top + index * height,
          around.width,
          height,
        );
        // A row is often a box of its own around the control that has the name.
        for (final PageNode box in node.withAncestors) {
          if (box != node &&
              (host.names.roleOf(box) != null ||
                  found.any((other) => other != node && box.contains(other)))) {
            break;
          }
          host.window.placeNode(box, area);
        }
      }
    });
  }

  // Keyboard

  /// Gives it the focus without a press.
  void focus() {
    final PageNode node = _enabled('focus');
    host.act(() => host.focus.giveTo(node));
  }

  void _reach() {
    if (!isFocused) focus();
  }

  /// Presses a key while it has the focus, such as `Enter`, `ArrowDown` or
  /// `Mod+Shift+z`. See [PageKeys].
  void press(String keys) {
    _reach();
    PageKeys.press(host, keys);
  }

  PageNode _writable() {
    final PageNode node = _enabled('write into');
    if (node.tag.isField && !node.tag.readOnly) return node;
    throw PageFailure.on(
      host,
      node.tag.readOnly
          ? 'Cannot write into $_what: it is read only.'
          : '$_what is no text field: ${host.names.describe(node)}',
    );
  }

  /// Adds text at the end of what the field holds, letter by letter.
  void type(String words) {
    final PageNode node = _writable();
    if (host.focus.node != node) {
      host
        ..pointer.tap(node)
        ..act(() => node.select(node.text.length, node.text.length));
    }
    PageKeys.type(host, words);
  }

  /// Pastes [words] over what is selected in the field, or at the caret. A
  /// field with a [StyledField.onPaste] hears of them first.
  void paste(String words) {
    final PageNode node = _writable();
    if (host.focus.node != node) host.pointer.tap(node);
    host.act(() {
      if (node.tag.onPaste?.call(words) ?? false) return;
      host.focus.insert(node, words);
    });
  }

  /// Puts [words] in place of everything in the field, in one change.
  /// A slider takes a number and a date field `2026-01-31`.
  void edit(String words) {
    final PageNode node = _enabled('edit');
    if (node.tag.type == 'range') {
      host.act(() => node.tag.onText?.call(words));
      return;
    }
    _writable();
    if (host.focus.node != node) host.pointer.tap(node);
    if (node.text == words) return;
    host.act(() {
      node.select(0, node.text.length);
      host.focus.insert(node, words);
    });
  }

  void clear() => edit('');

  /// Opens it unless it is open, and takes one of what it offers: the option
  /// of a select, the item of a menu, the radio button of a group.
  void choose(Pattern option) {
    final PageNode node = _enabled('open');
    final BoxSemantics semantics = node.tag.semantics;
    if (semantics.popup != null && !(semantics.expanded ?? false)) tap();
    host.look.refresh();
    final PageNode? popup = switch (node.tag.semantics.controls) {
      final String id => host.look.byId(id),
      null => null,
    };
    found(_what, () => [popup ?? node])
        ._roles(
          const {
            'option',
            'menuitem',
            'menuitemcheckbox',
            'menuitemradio',
            'radio',
            'tab',
          },
          'choice',
          option,
        )
        .tap();
  }
}

/// A pointer that is down on a box.
final class PageGrip {
  final PageHost _host;
  const PageGrip._(this._host);

  PagePointer get _pointer => _host.pointer;

  /// Moves on in [steps], as a hand does.
  void moveBy(double dx, double dy, {int steps = 4}) {
    for (int step = 0; step < steps; step++) {
      _pointer.moveBy(dx / steps, dy / steps);
    }
  }

  /// Moves to the middle of another element, or of a [part] of its height: 0
  /// is its upper edge and 1 the lower one.
  void moveTo(PageFind target, {double part = .5}) {
    final PageNode node = target._one;
    final BoxArea? area = _host.window.areaKnown(node);
    if (area == null) {
      throw PageFailure(
        'Nobody has said where ${target._what} is. '
        'Call place() or stack() for it first.',
      );
    }
    moveToPoint(area.left + area.width / 2, area.top + area.height * part);
  }

  /// Moves to a point in the window.
  void moveToPoint(double x, double y) =>
      moveBy(x - _pointer.x, y - _pointer.y);

  /// Lets go. Without a drag before it, this is a tap.
  void release() => _pointer.release();

  /// Ends the press as a platform does that takes the pointer away.
  void cancel() => _pointer.up(lost: true);
}
