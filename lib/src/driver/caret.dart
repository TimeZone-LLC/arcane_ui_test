import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// A text field that the app can reach into.
class CaretPart extends StatefulWidget with DriverPart {
  final CaretField field;
  final PageHost host;
  const CaretPart(this.field, this.host);
  @override
  State<CaretPart> createState() => _CaretPartState();
}

class _CaretPartState extends State<CaretPart> implements CaretHost {
  /// Each letter counts as a box of this size, for want of a font.
  static const double _letterWidth = 8, _lineHeight = 16;

  final PageRef _ref = PageRef();
  VoidCallback? _detach;

  CaretField get _field => widget.field;
  PageHost get _host => widget.host;
  PageNode? get _node => _ref.node;

  @override
  void initState() {
    super.initState();
    _host.afterBuild(_attach);
  }

  void _attach() {
    if (mounted) _detach = _field.control?.attach(this);
  }

  @override
  void didUpdateWidget(CaretPart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.field.control == _field.control) return;
    _detach?.call();
    _host.afterBuild(_attach);
  }

  @override
  void dispose() {
    _detach?.call();
    super.dispose();
  }

  @override
  CaretText get value {
    final PageNode? node = _node;
    return node == null
        ? CaretText.empty
        : CaretText(node.text, anchor: node.anchor, caret: node.caret);
  }

  @override
  BoxArea? areaAt(int offset) {
    final PageNode? node = _node;
    if (node == null) return null;
    final BoxArea around = _host.window.roomAt(node);
    final String before = node.text.substring(
      0,
      offset.clamp(0, node.text.length),
    );
    final int line = '\n'.allMatches(before).length;
    final int column = before.length - (before.lastIndexOf('\n') + 1);
    return BoxArea(
      around.left + column * _letterWidth,
      around.top + line * _lineHeight,
      0,
      _lineHeight,
    );
  }

  void _tellCaret() => _field.onCaret?.call(value, areaAt(value.caret));

  @override
  void edit(CaretText next) {
    final PageNode? node = _node;
    if (node == null || _field.readOnly || _field.disabled) return;
    final bool changes = next.text != node.text;
    if (changes) node.history.keep(node);
    node
      ..text = next.text
      ..select(next.anchor, next.caret);
    focus();
    if (changes) {
      _host.focus.tellText(node, () => _field.onChanged?.call(value));
    }
    _tellCaret();
  }

  @override
  void select(int anchor, int caret, {required bool focuses}) {
    _node?.select(anchor, caret);
    if (focuses) focus();
    _tellCaret();
  }

  @override
  void reveal(int offset, {required bool centers}) {}

  @override
  void focus() {
    if (_node case final PageNode node?) _host.focus.give(node);
  }

  @override
  Widget build(BuildContext context) {
    final CaretField field = _field;
    return PageTag(
      field.multiline ? 'textarea' : 'input',
      ref: _ref,
      id: field.id,
      role: field.semantics.role?.name,
      semantics: field.semantics,
      placeholder: field.placeholder,
      text: field.text ?? '',
      keepsTyping: field.text != null,
      styles: field.styles,
      tabIndex: field.tabIndex,
      disabled: field.disabled,
      readOnly: field.readOnly,
      autofocus: field.autofocus,
      onText: (_) => field.onChanged?.call(value),
      onSelect: _tellCaret,
      onFocus: field.onFocus == null
          ? null
          : (inside, _) => field.onFocus!(inside),
      onKey: (key, node) {
        if (field.onKey?.call(_host.focus.pressOf(key, node)) ?? false) {
          return true;
        }
        if (key.name != 'Enter' || field.multiline) return false;
        node.typed.settle();
        field.onSubmitted?.call(node.text);
        return true;
      },
    );
  }
}
