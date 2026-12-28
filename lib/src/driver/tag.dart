import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/node.dart';

/// A key as it goes down, by the name that a browser gives it.
final class PageKey {
  final String name;
  final bool shift, control, alt, meta;
  const PageKey(
    this.name, {
    this.shift = false,
    this.control = false,
    this.alt = false,
    this.meta = false,
  });

  bool get plain => !control && !alt && !meta;
  String? get character => name.runes.length == 1 ? name : null;

  /// The key as the widgets hear it.
  KeyPress press({
    bool apple = false,
    bool typing = false,
    bool covered = false,
  }) => KeyPress(
    switch (name) {
      'ArrowUp' => BoxKey.arrowUp,
      'ArrowDown' => BoxKey.arrowDown,
      'ArrowLeft' => BoxKey.arrowLeft,
      'ArrowRight' => BoxKey.arrowRight,
      'Home' => BoxKey.home,
      'End' => BoxKey.end,
      'PageUp' => BoxKey.pageUp,
      'PageDown' => BoxKey.pageDown,
      'Enter' => BoxKey.enter,
      ' ' => BoxKey.space,
      'Escape' => BoxKey.escape,
      'Tab' => BoxKey.tab,
      'Delete' => BoxKey.delete,
      'Backspace' => BoxKey.backspace,
      'F2' => BoxKey.f2,
      'ContextMenu' => BoxKey.contextMenu,
      _ => BoxKey.other,
    },
    character: character,
    place: RegExp(r'^([a-zA-Z0-9]|.{2,})$').hasMatch(name)
        ? name.toLowerCase()
        : null,
    shift: shift,
    control: control,
    alt: alt,
    meta: meta,
    apple: apple,
    typing: typing,
    covered: covered,
  );
}

/// Where the focus comes from and goes to.
typedef FocusMove = ({PageNode? from, PageNode? to, bool shows});

/// Remembers the node that a [PageTag] has on the page.
final class PageRef {
  PageNode? node;
}

/// Marks a widget that the driver has made up to draw another one. It has no
/// place in the counts of builds.
mixin DriverPart on Widget {}

/// An element of the page in memory. Whatever the driver draws ends in these.
class PageTag extends Widget with DriverPart {
  /// The native tag, or `#text`.
  final String tag;

  /// Beyond the names of [BoxRole], such as `switch`.
  final String? role;
  final BoxSemantics semantics;
  final List<BoxStyle> styles;
  final List<String> groups;
  final List<Widget> children;
  final String? id, title, alt, placeholder, labelFor, href;

  /// What a screen reader adds to the name.
  final String? hint;

  /// The text of a `#text`, or of a field.
  final String? text;

  /// The type of an `input`, and the group of a radio button.
  final String type;
  final String? name;

  /// Writes [text] into the field after each build, and not only after one
  /// that changes it.
  final bool rewrites;

  /// Asks about [text] at each build, so that the one of the app comes back
  /// once the reader has left, see [TypedText].
  final bool keepsTyping;

  /// The most letters that the reader can bring into a field.
  final int? maxLength;
  final int? tabIndex;

  /// See [StyledBox.tabPasses].
  final bool tabPasses;
  final bool disabled, inert, readOnly, autofocus, newTab, open;

  /// Whether the words of the children run on without a space.
  final bool flows;

  /// Whether a tap follows [href]. A tag that goes there itself says no.
  final bool leads;

  /// Takes part in nothing, like a `dialog` that is closed.
  final bool closed;

  /// Lies over the page like a `popover`, and not in the box around it.
  final bool floats;

  /// Leaves the focus where it is while the pointer presses inside.
  final bool keepsFocus;

  /// The height of a list that scrolls, and that of everything in it.
  final ({double height, double content})? extent;
  final PageRef? ref;

  /// Finds the element for the parts of the driver.
  final Object? mark;

  /// The tap comes from a key if `byKey` is set.
  final void Function(bool byKey)? onTap;

  /// Runs instead of [onTap] and the link while a key is held.
  final ValueChanged<HeldKeys>? onHeldTap;

  /// Runs for a right press, and for a long one of a finger.
  final ValueChanged<PointerSpot>? onMenu;
  final VoidCallback? onDoubleTap, onHold;
  final VoidCallback? onTapOutside;

  /// Runs for an Escape that nobody has used, while this is the dialog on top.
  final VoidCallback? onDismiss;
  final ValueChanged<bool>? onHover;
  final VoidCallback? onPress, onTouch;

  /// Follows the focus as it comes into the element or leaves it.
  final void Function(bool inside, FocusMove move)? onFocus;
  final bool Function(PageKey key, PageNode node)? onKey;
  final ValueChanged<String>? onText;
  final PasteHandler? onPaste;

  /// Follows the caret of a field, after [onText] if the text changes too.
  final VoidCallback? onSelect;
  final ValueChanged<bool>? onFold;
  final ValueChanged<double>? onScroll;
  final BoxDrag? drag;
  final WheelHandler? onWheel;

  const PageTag(
    this.tag, {
    this.role,
    this.semantics = const BoxSemantics(),
    this.styles = const [],
    this.groups = const [],
    this.children = const [],
    this.id,
    this.title,
    this.alt,
    this.placeholder,
    this.labelFor,
    this.href,
    this.hint,
    this.text,
    this.type = 'text',
    this.name,
    this.rewrites = false,
    this.keepsTyping = false,
    this.maxLength,
    this.tabIndex,
    this.tabPasses = false,
    this.disabled = false,
    this.inert = false,
    this.readOnly = false,
    this.autofocus = false,
    this.newTab = false,
    this.open = false,
    this.flows = false,
    this.leads = true,
    this.closed = false,
    this.floats = false,
    this.keepsFocus = false,
    this.extent,
    this.ref,
    this.mark,
    this.onTap,
    this.onHeldTap,
    this.onMenu,
    this.onDoubleTap,
    this.onHold,
    this.onTapOutside,
    this.onDismiss,
    this.onHover,
    this.onPress,
    this.onTouch,
    this.onFocus,
    this.onKey,
    this.onText,
    this.onPaste,
    this.onSelect,
    this.onFold,
    this.onScroll,
    this.drag,
    this.onWheel,
    super.key,
  });

  const PageTag.text(String this.text, {super.key})
    : tag = '#text',
      role = null,
      semantics = const BoxSemantics(),
      styles = const [],
      groups = const [],
      children = const [],
      id = null,
      title = null,
      alt = null,
      placeholder = null,
      labelFor = null,
      href = null,
      hint = null,
      type = 'text',
      name = null,
      rewrites = false,
      keepsTyping = false,
      maxLength = null,
      tabIndex = null,
      tabPasses = false,
      disabled = false,
      inert = false,
      readOnly = false,
      autofocus = false,
      newTab = false,
      open = false,
      flows = false,
      leads = true,
      closed = false,
      floats = false,
      keepsFocus = false,
      extent = null,
      ref = null,
      mark = null,
      onTap = null,
      onHeldTap = null,
      onMenu = null,
      onDoubleTap = null,
      onHold = null,
      onTapOutside = null,
      onDismiss = null,
      onHover = null,
      onPress = null,
      onTouch = null,
      onFocus = null,
      onKey = null,
      onText = null,
      onPaste = null,
      onSelect = null,
      onFold = null,
      onScroll = null,
      drag = null,
      onWheel = null;

  /// Leaves out a decoration.
  const PageTag.decoration({List<Widget> children = const [], Key? key})
    : this(
        'span',
        semantics: BoxSemantics.decoration,
        children: children,
        key: key,
      );

  bool get isText => tag == '#text';
  bool get isField => tag == 'textarea' || tag == 'input' && !_marks;
  bool get _marks => type == 'checkbox' || type == 'radio' || type == 'range';

  /// Whether the tag brings a stop for the Tab key.
  bool get isControl =>
      const {
        'button',
        'input',
        'textarea',
        'select',
        'summary',
      }.contains(tag) ||
      href != null;
}
