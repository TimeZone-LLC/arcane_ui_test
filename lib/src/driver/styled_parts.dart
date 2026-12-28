import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/styled.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// A box with the tag [BoxTag.dialog], over the page for as long as the app
/// has it.
class DialogPart extends StatefulWidget with DriverPart {
  final StyledBox box;
  final PageHost host;
  const DialogPart(this.box, this.host);
  @override
  State<DialogPart> createState() => _DialogPartState();
}

class _DialogPartState extends State<DialogPart> {
  final PageRef _dialog = PageRef();
  PageNode? _before;

  PageHost get _host => widget.host;

  @override
  void initState() {
    super.initState();
    _host.afterBuild(_open);
  }

  void _open() {
    if (!mounted) return;
    _host.modals.add(_dialog);
    _host.look.stale = true;
    _host.look.refresh();
    _before = _host.focus.node;
    final List<PageNode> stops = <PageNode>[
      for (final PageNode node in _dialog.node!.inside)
        if (node.isStop) node,
    ];
    final PageNode? asked = stops
        .where((PageNode node) => node.tag.autofocus)
        .firstOrNull;
    _host.focus.give(asked ?? stops.firstOrNull ?? _dialog.node);
  }

  @override
  void dispose() {
    _host.modals.remove(_dialog);
    _host.look.stale = true;
    final PageNode? before = _before;
    if (_host.focus.node?.connected != true) {
      _host.look.refresh();
      final bool returns =
          before != null && before.connected && before.takesFocus;
      _host.focus.give(returns ? before : null);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      drawBox(widget.box, _host, () => _dialog.node!, ref: _dialog);
}

/// A [StyledSelect] with the list that a platform opens for it. The focus stays
/// on the select while the list is open.
class ChoicePart extends StatefulWidget with DriverPart {
  final StyledSelect select;
  final PageHost host;
  const ChoicePart(this.select, this.host);
  @override
  State<ChoicePart> createState() => _ChoicePartState();
}

class _ChoicePartState extends State<ChoicePart> {
  late final String _id = widget.host.newId;
  final PageRef _root = PageRef(), _select = PageRef();
  late final PageLayer _layer = PageLayer(
    _root,
    onOutside: ({required bool byPress}) => _close(),
    onEscape: ({required bool within}) {
      _close();
      return true;
    },
  );
  bool _isOpen = false;

  /// The entry that the keys have reached in the open list.
  int _active = -1;

  StyledSelect get select => widget.select;
  List<SelectItem> get _items => select.items;
  int get _chosen =>
      _items.indexWhere((SelectItem item) => item.value == select.value);

  static String _wordsOf(SelectItem item) => item.text ?? item.value;

  @override
  void didUpdateWidget(ChoicePart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!select.disabled && _active < _items.length) return;
    _isOpen = false;
    widget.host.layers.remove(_layer);
  }

  @override
  void dispose() {
    widget.host.layers.remove(_layer);
    super.dispose();
  }

  void _open() {
    widget.host.layers.add(_layer);
    setState(() {
      _isOpen = true;
      _active = _chosen < 0 ? _next(-1, 1) : _chosen;
    });
  }

  void _close() {
    if (!_isOpen) return;
    widget.host.layers.remove(_layer);
    setState(() => _isOpen = false);
  }

  void _choose(int index) {
    _close();
    final SelectItem? item = _items.elementAtOrNull(index);
    if (item == null || item.disabled || item.value == select.value) return;
    select.onChanged?.call(item.value);
  }

  /// The next entry from [at] on that the reader can choose, or [at] itself.
  int _next(int at, int step) {
    for (int i = at + step; i >= 0 && i < _items.length; i += step) {
      if (!_items[i].disabled) return i;
    }
    return at;
  }

  /// The next entry that begins with a letter, or [at] itself.
  int _nextWith(String letter, int at) {
    for (int step = 1; step <= _items.length; step++) {
      final int index = (at + step) % _items.length;
      final SelectItem item = _items[index];
      final String words = _wordsOf(item).trim().toLowerCase();
      if (!item.disabled && words.startsWith(letter.toLowerCase())) {
        return index;
      }
    }
    return at;
  }

  bool _onKey(PageKey key, PageNode node) {
    if (!key.plain) return false;
    final bool takes = key.name == 'Enter' || key.name == ' ';
    if (_isOpen && takes) {
      _choose(_active);
      return true;
    }
    if (!_isOpen &&
        (takes || key.name == 'ArrowDown' || key.name == 'ArrowUp')) {
      _open();
      return true;
    }
    final int at = _isOpen ? _active : _chosen;
    final int? next = switch (key.name) {
      'ArrowDown' => _next(at, 1),
      'ArrowUp' => _next(at, -1),
      'Home' when _isOpen => _next(-1, 1),
      'End' when _isOpen => _next(_items.length, -1),
      _ when key.character != null => _nextWith(key.name, at),
      _ => null,
    };
    if (next == null) return false;
    if (_isOpen) {
      setState(() => _active = next);
    } else {
      _choose(next);
    }
    return true;
  }

  Widget _row(int index) {
    final SelectItem item = _items[index];
    return PageTag(
      'div',
      key: ValueKey<int>(index),
      id: '$_id-$index',
      role: 'option',
      semantics: BoxSemantics(
        selected: item.value == select.value,
        disabled: item.disabled,
      ),
      onTap: item.disabled ? null : (_) => _choose(index),
      children: <Widget>[PageTag.text(_wordsOf(item))],
    );
  }

  @override
  Widget build(BuildContext context) {
    final BoxSemantics words = select.semantics;
    final String shown = select.value == null
        ? select.placeholder
        : _chosen < 0
        ? ''
        : _wordsOf(_items[_chosen]);
    return PageTag(
      'div',
      ref: _root,
      children: <Widget>[
        PageTag(
          'select',
          ref: _select,
          role: 'combobox',
          id: select.id,
          name: select.name,
          semantics: BoxSemantics(
            label: words.label,
            labelledBy: words.labelledBy,
            describedBy: words.describedBy,
            invalid: words.invalid,
            disabled: words.disabled,
            hidden: words.hidden,
            popup: BoxPopup.listbox,
            expanded: _isOpen,
            controls: _isOpen ? _id : null,
            activeChild: _isOpen && _active >= 0 ? '$_id-$_active' : null,
          ),
          styles: select.styles,
          groups: select.groups,
          tabIndex: select.tabIndex,
          disabled: select.disabled,
          onTap: select.disabled ? null : (_) => _isOpen ? _close() : _open(),
          onFocus: follow(select.onFocus, () => _select.node!),
          onKey: select.disabled ? null : _onKey,
          children: <Widget>[PageTag.text(shown)],
        ),
        if (_isOpen)
          PageTag(
            'div',
            id: _id,
            role: 'listbox',
            floats: true,
            keepsFocus: true,
            children: <Widget>[
              for (int index = 0; index < _items.length; index++) _row(index),
            ],
          ),
      ],
    );
  }
}
