import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/picker_face.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/parts.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

const Object _triggerMark = 'picker';

/// A field that opens a list with a search, or a month.
class PickerPart extends StatefulWidget with DriverPart {
  final PickerControl control;
  final PageHost host;
  const PickerPart(this.control, this.host);
  @override
  State<PickerPart> createState() => _PickerPartState();
}

class _PickerPartState extends State<PickerPart> {
  late final String _fallback = widget.host.newId;
  final PageRef _root = PageRef(), _popup = PageRef();
  late final PageLayer _layer = PageLayer(
    _root,
    onOutside: ({required byPress}) {
      _leftOutside = true;
      _close();
    },
    onEscape: ({required within}) {
      _close();
      if (!_isDate) _focusTrigger();
      return true;
    },
  );
  bool _leftOutside = false;

  PickerControl get _control => widget.control;
  ArcaneDialog get _panel => _control.panel;
  PageHost get _host => widget.host;
  bool get _isDate => _control is DatePickerControl;
  String get _id => _panel.id ?? _fallback;

  void _close() => _panel.onClose?.call();

  void _focusTrigger() {
    if (_root.node?.marked(_triggerMark) case final PageNode trigger?) {
      _host.focus.give(trigger);
    }
  }

  @override
  void initState() {
    super.initState();
    if (_panel.isOpen) _attach();
  }

  @override
  void didUpdateWidget(PickerPart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool wasOpen = oldWidget.control.panel.isOpen;
    if (_panel.isOpen == wasOpen) return;
    if (_panel.isOpen) return _attach();
    _host.layers.remove(_layer);
    if (_isDate && !_leftOutside) _host.afterBuild(_focusTrigger);
  }

  @override
  void dispose() {
    _host.layers.remove(_layer);
    super.dispose();
  }

  /// The search has the focus of an open list, and the day that the arrows
  /// start from that of a month.
  void _attach() {
    _leftOutside = false;
    _host.layers.add(_layer);
    _host.afterBuild(() {
      final PageNode? popup = _popup.node;
      if (popup == null || !mounted) return;
      _host.look.refresh();
      final PageNode? first = popup.inside
          .where((node) => node.takesFocus)
          .where((node) => _isDate ? node.tag.tabIndex == 0 : node.tag.isField)
          .firstOrNull;
      _host.focus.give(first ?? popup);
    });
  }

  @override
  Widget build(BuildContext context) => PageTag(
    'div',
    ref: _root,
    children: [
      ..._drawTrigger(context),
      for (final Widget part in _control.children)
        if (part != _control.trigger && part != _panel)
          noteOf(part, '$_id-note'),
      if (_panel.isOpen)
        PageTag(
          'div',
          key: const ValueKey<String>('popup'),
          ref: _popup,
          id: _id,
          role: 'dialog',
          floats: true,
          tabIndex: -1,
          semantics: BoxSemantics(label: _panel.title ?? _panel.defaultLabel),
          onKey: _isDate ? null : _listKey,
          children: _isDate ? [_panel.child!] : _drawList(),
        ),
    ],
  );

  List<Widget> _drawTrigger(BuildContext context) {
    final ChoiceTrigger trigger = _control.trigger;
    final PickerFace face = trigger.face!;
    final ArcaneFieldScope? scope = ArcaneFieldScope.forControl(
      context,
      trigger,
    );
    final VoidCallback? toggle = !_isDate && _panel.isOpen
        ? _close
        : trigger.onPressed;
    final VoidCallback? clear = face.clear;
    return [
      if (face.caption case final String caption?) wordsOf(caption),
      PageTag(
        'button',
        mark: _triggerMark,
        id: trigger.id ?? scope?.controlId,
        disabled: !trigger.enabled,
        semantics: BoxSemantics(
          label: trigger.accessibleName,
          popup: BoxPopup.dialog,
          expanded: trigger.expanded,
          controls: trigger.expanded ? _id : null,
          invalid: trigger.invalid || scope?.invalid == true,
          describedBy: idsOf([
            ...?scope?.describedByIds,
            if (trigger.note != null) '$_id-note',
          ]),
        ),
        onTap: trigger.enabled ? (_) => toggle?.call() : null,
        children: [PageTag.text(trigger.label!)],
      ),
      if (clear != null)
        PageTag(
          'button',
          disabled: !trigger.enabled,
          semantics: BoxSemantics(label: face.clearLabel),
          onTap: (_) {
            clear();
            _host.afterBuild(_focusTrigger);
          },
        ),
    ];
  }

  List<Widget> _drawList() {
    final List<Widget> content = _panel.children!;
    final Widget? footer = _control is ComboboxControl
        ? (_control as ComboboxControl).footer
        : null;
    final Widget? first = content.firstOrNull;
    final TextInput? search = first is TextInput && first != footer
        ? first
        : null;
    final String list = '$_id-options';
    return [
      if (search != null)
        PageTag(
          'input',
          key: const ValueKey<String>('search'),
          type: 'search',
          text: search.value ?? '',
          placeholder: search.label,
          semantics: BoxSemantics(label: search.label, controls: list),
          onText: search.onChanged,
        ),
      PageTag(
        'div',
        id: list,
        role: 'listbox',
        semantics: BoxSemantics(label: _panel.title ?? _panel.defaultLabel),
        children: _drawOptions([
          for (final Widget item in content)
            if (item != search && item != footer) item,
        ]),
      ),
      ?footer,
    ];
  }

  /// The notes that follow an option belong into it.
  List<Widget> _drawOptions(List<Widget> items) {
    final List<Widget> rows = [];
    for (int index = 0; index < items.length; index++) {
      final Widget item = items[index];
      if (item is! Button || item.pressed == null || item.label == null) {
        rows.add(item);
        continue;
      }
      final List<Text> notes = [];
      while (index + 1 < items.length) {
        final Widget next = items[index + 1];
        if (next is! Text || !next.muted) break;
        notes.add(next);
        index++;
      }
      rows.add(
        PageTag(
          'button',
          role: 'option',
          tabIndex: -1,
          disabled: !item.enabled,
          semantics: BoxSemantics(selected: item.pressed),
          onTap: (_) {
            _focusTrigger();
            item.onPressed?.call();
          },
          children: [
            ?item.icon,
            wordsOf(item.label!),
            for (final Text note in notes) wordsOf(note.data),
          ],
        ),
      );
    }
    return rows;
  }

  bool _listKey(PageKey key, PageNode popup) {
    final PageNode? from = _host.focus.node;
    if (from == null || !key.plain) return false;
    final bool inSearch = from.tag.type == 'search';
    if (!inSearch && from.tag.role != 'option') return false;
    if (!inSearch && _writes(key)) {
      _focusField(_host, popup);
      return false;
    }
    if (key.shift) return false;
    final List<PageNode> options = [
      for (final PageNode node in popup.inside)
        if (node.tag.role == 'option' && node.takesFocus) node,
    ];
    if (inSearch && key.name == 'Enter') {
      _host.pointer.click(options.firstOrNull, byKey: true);
      return true;
    }
    if (options.isEmpty) return false;
    final int at = options.indexOf(from);
    final int? next = switch (key.name) {
      'ArrowDown' => (at + 1) % options.length,
      'ArrowUp' => at <= 0 ? options.length - 1 : at - 1,
      'Home' when !inSearch => 0,
      'End' when !inSearch => options.length - 1,
      _ => null,
    };
    if (next == null) return false;
    _host.focus.give(options[next]);
    return true;
  }
}

/// A note of a picker with the id by which its trigger knows it.
Widget noteOf(Widget part, String id) => switch (part) {
  ArcaneFieldError(:final String? message) => ArcaneFieldError(message, id: id),
  ArcaneFieldDescription(:final String text?) => ArcaneFieldDescription(
    text,
    id: id,
  ),
  _ => part,
};

bool _writes(PageKey key) =>
    key.name == 'Backspace' || key.character != null && key.name != ' ';

/// Hands the key that is on its way to the search field.
void _focusField(PageHost host, PageNode root) {
  final PageNode? field = root.inside
      .where((node) => node.tag.isField)
      .firstOrNull;
  if (field != null) host.focus.give(field);
}

/// The search and the results of a command palette.
Widget drawCommands(CommandRegion w, PageHost host) {
  final PageRef root = PageRef();
  return PageTag(
    'div',
    ref: root,
    onKey: (key, node) {
      if (!key.plain) return false;
      final int step = switch (key.name) {
        _ when key.shift => 0,
        'ArrowDown' => 1,
        'ArrowUp' => -1,
        _ => 0,
      };
      if (step == 0) {
        if (_writes(key)) _focusField(host, node);
        return false;
      }
      final List<PageNode> controls = [
        for (final PageNode control in node.inside)
          if (control.tag.isControl && control.takesFocus) control,
      ];
      final int at = controls.indexOf(host.focus.node ?? node);
      if (at < 0) return false;
      host.focus.give(controls[(at + step) % controls.length]);
      return true;
    },
    children: _commandRows(w.child),
  );
}

List<Widget> _commandRows(Widget content) {
  if (content is! Collection || content.children.firstOrNull is! TextInput) {
    return [content];
  }
  return [
    content.children.first,
    for (final Widget item in content.children.skip(1))
      if (item is Button) _command(item) else item,
  ];
}

Widget _command(Button action) {
  final String? label = action.label;
  if (label == null ||
      action.href != null ||
      action.child != null ||
      action.type != ButtonType.button ||
      action.loading ||
      action.semanticLabel != null) {
    return action;
  }
  // A command joins its caption and its shortcut with two spaces.
  final int split = label.lastIndexOf('  ');
  return PageTag(
    'button',
    disabled: !action.enabled,
    onTap: (_) => action.onPressed?.call(),
    children: [
      wordsOf(split < 0 ? label : label.substring(0, split)),
      if (split >= 0) wordsOf(label.substring(split + 2), tag: 'kbd'),
    ],
  );
}
