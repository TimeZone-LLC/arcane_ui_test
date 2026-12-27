import 'dart:async';
import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/menu_face.dart';
import 'package:arcane_ui_test/src/driver/buttons.dart';
import 'package:arcane_ui_test/src/driver/fields.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/parts.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// Marks the bar whose menus the arrows go through.
const Object menubarMark = 'menubar';

/// A trigger with the menu that hangs from it. A select is one as well, with
/// its options for items.
class MenuPart extends StatefulWidget with DriverPart {
  final ArcaneDropdownMenu menu;
  final PageHost host;
  final ArcaneSelect? field;
  final FieldLinks? links;
  const MenuPart(this.menu, this.host, {this.field, this.links});
  @override
  State<MenuPart> createState() => _MenuPartState();
}

class _MenuPartState extends State<MenuPart> {
  late final String _fallback = widget.host.newId;
  final PageRef _root = PageRef(), _trigger = PageRef();
  late final PageLayer _layer = PageLayer(
    _root,
    onOutside: ({required byPress}) => _close(restores: false),
    onEscape: ({required within}) {
      _back();
      return true;
    },
  );

  /// The submenus that lead to the last level on the page.
  final List<String> _path = [];
  bool _open = false;
  bool _wasOpen = false;

  /// A mouse gets each submenu beside its row, with its parents in view.
  bool _cascades = false;

  /// The level that has the focus while several are in view.
  int _reached = 0;
  int? _active;
  Timer? _intent;

  /// What had the focus before a menu that hangs away from its trigger.
  PageNode? _before;

  ArcaneDropdownMenu get _menu => widget.menu;
  PageHost get _host => widget.host;
  String get _id => _menu.id ?? _fallback;
  String get _triggerId =>
      widget.links?.id ?? _menu.triggerButton(_toggle).id ?? '$_id-trigger';

  List<MenuItemSubmenu> get _parents {
    final List<MenuItemSubmenu> found = [];
    List<ArcaneMenuItem> level = _menu.items;
    for (final String key in _path) {
      final MenuItemSubmenu? next = level
          .whereType<MenuItemSubmenu>()
          .where((item) => _keyOf(item) == key && item.enabled)
          .firstOrNull;
      if (next == null) break;
      found.add(next);
      level = next.children;
    }
    return found;
  }

  static String _keyOf(MenuItemSubmenu item) => item.id ?? item.label;

  List<ArcaneMenuItem> _level(int depth) => depth == 0
      ? _menu.items
      : _parents.elementAtOrNull(depth - 1)?.children ?? _menu.items;
  int get _depth => _cascades ? _reached : _path.length;

  @override
  void initState() {
    super.initState();
    _open = (_menu.isOpen ?? _menu.initiallyOpen) && _menu.enabled;
    if (_open) _hang();
  }

  @override
  void didUpdateWidget(MenuPart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool asked = _menu.isOpen ?? (oldWidget.menu.isOpen == null && _open);
    final bool visible = _menu.enabled && asked;
    if (visible != _open) {
      _open = visible;
      _fold(0);
      if (visible) {
        _hang();
      } else {
        _host.layers.remove(_layer);
      }
      return;
    }
    if (!_open) return;
    final int depth = _parents.length;
    final bool changed = _cascades ? _reached > depth : depth != _path.length;
    _fold(depth);
    final List<ArcaneMenuItem> level = _level(_depth);
    final bool lost =
        _active != null &&
        _active! >= 0 &&
        (_active! >= level.length || !level[_active!].reachable);
    if (changed || lost) _enter();
  }

  @override
  void dispose() {
    _intent?.cancel();
    _host.layers.remove(_layer);
    super.dispose();
  }

  void _hang() {
    _before = _menu.at == null ? null : _host.focus.node;
    _cascades = _host.window.width >= 640 && _host.window.hovers;
    if (!_host.layers.contains(_layer)) _host.layers.add(_layer);
    _enter();
  }

  /// Moves the focus into the level that has just opened.
  void _enter({int? index, bool last = false}) => _host.afterBuild(() {
    if (!mounted || !_open) return;
    final List<ArcaneMenuItem> items = _level(_depth);
    final int chosen = items.indexWhere(
      (item) => item is MenuItemRadio && item.selected && item.reachable,
    );
    final int target =
        index ??
        (last
            ? items.lastIndexWhere((item) => item.reachable)
            : chosen >= 0
            ? chosen
            : items.indexWhere((item) => item.reachable));
    _focusRow(_depth, target);
  });

  void _focusRow(int depth, int index) {
    _host.look.refresh();
    final PageNode? row =
        _root.node?.marked((depth, index)) ??
        _root.node?.marked((depth, 'panel'));
    if (row != null) _host.focus.give(row);
  }

  void _fold(int depth) {
    _intent?.cancel();
    if (_path.length > depth) _path.length = depth;
    _reached = math.min(_reached, depth);
  }

  void _show({bool last = false}) {
    if (!_menu.enabled) return;
    final bool wasOpen = _open;
    setState(() {
      _open = true;
      _fold(0);
    });
    _hang();
    if (last) _enter(last: true);
    if (!wasOpen) _menu.onOpenChange?.call(true);
  }

  void _close({bool restores = true}) {
    if (!_open || !mounted) return;
    _host.layers.remove(_layer);
    if (restores) {
      final PageNode? home = _menu.at == null ? _trigger.node : _before;
      _host.focus.give(home?.connected == true ? home : null);
    }
    setState(() {
      _open = false;
      _fold(0);
    });
    _menu.onOpenChange?.call(false);
  }

  void _toggle() => _open ? _close() : _show();

  void _back() {
    final int depth = _depth;
    if (depth == 0) return _close();
    final String key = _path[depth - 1];
    setState(() => _fold(depth - 1));
    _enter(
      index: _level(_depth)
          .indexWhere((item) => item is MenuItemSubmenu && _keyOf(item) == key),
    );
  }

  /// Goes to the next trigger of the menu bar, and on to its menu if this one
  /// was open.
  void _turn(int step) {
    final bool wasOpen = _open;
    final PageNode? bar = _trigger.node?.ancestors
        .where((node) => node.tag.mark == menubarMark)
        .firstOrNull;
    if (bar == null) return;
    final List<PageNode> triggers = [
      for (final PageNode node in bar.inside)
        if (node.tag.mark == #menuTrigger && !node.disabled) node,
    ];
    final int at = triggers.indexOf(_trigger.node!);
    _close(restores: false);
    final PageNode next = triggers[(at + step) % triggers.length];
    _host.focus.give(next, shows: true);
    if (wasOpen) _host.pointer.click(next, byKey: true);
  }

  void _select(ArcaneMenuItem item, int depth, {required bool enters}) {
    if (!_open || !item.enabled) return;
    if (item is MenuItemSubmenu) {
      setState(() {
        final int before = _reached;
        _fold(depth);
        _path.add(_keyOf(item));
        _reached = _cascades && enters ? _path.length : math.min(before, depth);
      });
      if (enters) _enter();
      return;
    }
    if (!_menu.keepOpenOnAction) _close();
    item.activate();
  }

  /// Opens the submenu under the mouse, or closes one that it has left. The
  /// pause lets the mouse cross other rows on its way into the submenu.
  void _point(ArcaneMenuItem item, int index, int depth) {
    _intent?.cancel();
    final bool leads = item is MenuItemSubmenu && item.enabled;
    if (leads
        ? _path.elementAtOrNull(depth) == _keyOf(item)
        : _path.length <= depth) {
      return;
    }
    _intent = Timer(const Duration(milliseconds: 150), () {
      if (!mounted || !_open || _path.length < depth) return;
      if (leads) return _select(item, depth, enters: false);
      final bool lost = _reached > depth;
      setState(() => _fold(depth));
      if (lost) _enter(index: index);
    });
  }

  bool _rowKey(PageKey key, int from, int depth) {
    if (!key.plain) return false;
    final List<ArcaneMenuItem> items = _level(depth);
    switch (key.name) {
      case 'Tab':
        _close();
        return false;
      case 'ArrowLeft' when depth == 0:
        if (_menu.inMenubar) _turn(-1);
        return _menu.inMenubar;
      case 'Escape' || 'ArrowLeft':
        _back();
        return true;
      case 'ArrowRight' when from >= 0 && items[from] is MenuItemSubmenu:
        _select(items[from], depth, enters: true);
        return true;
      case 'ArrowRight' when _menu.inMenubar:
        _turn(1);
        return true;
    }
    final List<int> rows = [
      if (!_cascades && depth > 0) -1,
      for (final (int index, ArcaneMenuItem item) in items.indexed)
        if (item.reachable) index,
    ];
    if (rows.isEmpty) return false;
    final int at = rows.indexOf(from);
    int? next = switch (key.name) {
      'Home' => rows.first,
      'End' => rows.last,
      'ArrowDown' => rows[(at + 1) % rows.length],
      'ArrowUp' => rows[(at - 1) % rows.length],
      _ => null,
    };
    if (next == null && key.character != null && key.name != ' ') {
      final String letter = key.name.toLowerCase();
      for (int step = 1; step <= rows.length && next == null; step++) {
        final int index = rows[(at + step) % rows.length];
        if (index < 0) continue;
        if (items[index].label.toLowerCase().startsWith(letter)) next = index;
      }
    }
    if (next == null) return false;
    if (_path.length > depth) setState(() => _fold(depth));
    _focusRow(depth, next);
    return true;
  }

  Widget _row(ArcaneMenuItem item, int index, int depth) {
    if (item is MenuItemSeparator) {
      return const PageTag('div', role: 'separator');
    }
    if (item is MenuItemLabel) {
      return PageTag(
        'div',
        role: 'presentation',
        children: [PageTag.text(item.label)],
      );
    }
    final bool option = widget.field != null && item is MenuItemRadio;
    final MenuItemAction? action = item is MenuItemAction ? item : null;
    final Uri? destination = action?.destination;
    final String? shortcut = keysOnDevice(
      item.shortcut,
      apple: _host.window.isApple,
      hovers: _host.window.hovers,
      names: WorkKeyNames.of(context),
    );
    final String? words = item.description;
    final String note = '$_id-hint-$index';
    void leave(bool _) {
      if (!_menu.keepOpenOnAction) _close();
      if (!destination!.hasScheme) action!.onNavigate?.call(destination);
    }

    return PageTag(
      destination == null ? 'button' : 'a',
      key: ValueKey<(int, int)>((depth, index)),
      mark: (depth, index),
      href: destination?.toString(),
      leads: action?.onNavigate == null || destination!.hasScheme,
      role: option
          ? 'option'
          : switch (item) {
              MenuItemCheckbox() => 'menuitemcheckbox',
              MenuItemRadio() => 'menuitemradio',
              _ => 'menuitem',
            },
      tabIndex: -1,
      disabled: destination == null && !item.reachable,
      semantics: BoxSemantics(
        label: item.label,
        disabled: item.reachable && !item.enabled,
        selected: option ? item.selected : null,
        checked: switch (item) {
          MenuItemCheckbox(:final bool checked) => checked,
          MenuItemRadio(:final bool selected) when !option => selected,
          _ => null,
        },
        popup: item is MenuItemSubmenu ? BoxPopup.menu : null,
        expanded: item is MenuItemSubmenu && _cascades
            ? _path.elementAtOrNull(depth) == _keyOf(item)
            : null,
        describedBy: words == null ? null : note,
      ),
      onFocus: (inside, _) {
        if (!inside) return;
        _active = index;
        if (_cascades) _reached = depth;
      },
      onHover: (inside) {
        if (!inside || !item.enabled) return;
        _focusRow(depth, index);
        if (_cascades) _point(item, index, depth);
      },
      onKey: (key, _) => _rowKey(key, index, depth),
      onTap: destination != null
          ? leave
          : !item.enabled
          ? null
          : index < 0
          ? (_) => _back()
          : (byKey) => _select(item, depth, enters: !_cascades || byKey),
      children: [
        ?item.icon,
        PageTag(
          'span',
          children: [
            PageTag.text(item.label),
            if (words != null) wordsOf(words, tag: 'small', id: note),
          ],
        ),
        if (shortcut != null) wordsOf(shortcut, tag: 'kbd'),
      ],
    );
  }

  Widget _panel(int depth, String name) {
    final List<MenuItemSubmenu> parents = _parents;
    final MenuItemSubmenu? parent = depth == 0
        ? null
        : parents.elementAtOrNull(depth - 1);
    final bool beside = _cascades && depth > 0;
    final String? label = parent?.label ?? _menu.menuLabel;
    return PageTag(
      'div',
      key: ValueKey<String>(beside ? _path[depth - 1] : ''),
      id: beside ? '$_id-$depth' : _id,
      mark: (depth, 'panel'),
      role: widget.field == null ? 'menu' : 'listbox',
      floats: true,
      tabIndex: -1,
      semantics: BoxSemantics(
        label: label,
        labelledBy: label == null ? _triggerId : null,
      ),
      children: [
        if (parent != null && !_cascades)
          _row(
            MenuItemAction(
              label:
                  parent.backLabel ??
                  'Back to ${depth > 1 ? parents[depth - 2].label : name}',
              onSelect: _back,
            ),
            -1,
            depth,
          ),
        for (final (int index, ArcaneMenuItem item) in _level(depth).indexed)
          _row(item, index, depth),
        if (parent == null && _menu.footer != null)
          PageTag('div', role: 'presentation', children: [_menu.footer!]),
        if (_cascades && _path.length > depth) _panel(depth + 1, name),
      ],
    );
  }

  bool _triggerKey(PageKey key, PageNode node) {
    if (_host.focus.node?.withAncestors.contains(node) != true) return false;
    if (_menu is ArcaneContextMenu) return false;
    final bool opens =
        key.name == 'ArrowDown' ||
        key.name == 'ArrowUp' ||
        widget.field != null && key.name == 'F4';
    if (opens) {
      _show(last: widget.field == null && key.name == 'ArrowUp');
      return true;
    }
    if (!_menu.inMenubar) return false;
    if (key.name != 'ArrowRight' && key.name != 'ArrowLeft') return false;
    _turn(key.name == 'ArrowRight' ? 1 : -1);
    return true;
  }

  Widget _drawTrigger(BuildContext context, Button button) {
    final bool enabled = _menu.enabled;
    final bool contextual = _menu is ArcaneContextMenu;
    final String? controls = _open ? _id : null;
    final ValueChanged<PointerSpot>? onMenu = contextual && enabled
        ? (_) => _show()
        : null;
    if (widget.field case final ArcaneSelect field?) {
      final FieldLinks links = widget.links!;
      final String? chosen = field.options
          .where((option) => option.value == field.value)
          .firstOrNull
          ?.label;
      return PageTag(
        'button',
        ref: _trigger,
        id: _triggerId,
        role: 'combobox',
        disabled: !enabled,
        semantics: BoxSemantics(
          label: field.ariaLabel,
          describedBy: links.describedBy,
          invalid: links.invalid,
          popup: BoxPopup.listbox,
          expanded: _open,
          controls: controls,
        ),
        onTap: enabled ? (_) => _toggle() : null,
        onKey: enabled ? _triggerKey : null,
        children: [PageTag.text(chosen ?? field.placeholder ?? '')],
      );
    }
    if (_menu.triggerLabel case final String label? when !contextual) {
      return PageTag(
        'button',
        ref: _trigger,
        id: _triggerId,
        mark: #menuTrigger,
        disabled: !enabled,
        hint: _menu.triggerDescription,
        semantics: BoxSemantics(
          label: label,
          popup: enabled ? BoxPopup.menu : null,
          expanded: enabled ? _open : null,
          controls: controls,
        ),
        onTap: enabled ? (_) => _toggle() : null,
        onKey: enabled ? _triggerKey : null,
        children: [?_menu.trigger],
      );
    }
    if (contextual && _menu.trigger is! Button) {
      return PageTag(
        'div',
        ref: _trigger,
        id: _triggerId,
        tabIndex: enabled ? 0 : null,
        semantics: BoxSemantics(
          popup: enabled ? BoxPopup.menu : null,
          expanded: enabled ? _open : null,
          controls: controls,
        ),
        onMenu: onMenu,
        children: [?_menu.trigger],
      );
    }
    return drawButton(
      button,
      context,
      _host,
      ButtonLinks(
        id: _triggerId,
        ref: _trigger,
        mark: #menuTrigger,
        popup: enabled ? BoxPopup.menu : null,
        expanded: enabled ? _open : null,
        controls: controls,
        onKey: enabled ? _triggerKey : null,
        onMenu: onMenu,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Button button = _menu.triggerButton(_toggle);
    final String name =
        _menu.menuLabel ??
        _menu.triggerLabel ??
        button.accessibleName ??
        button.words ??
        'menu';
    if (!_open && _wasOpen) _active = null;
    _wasOpen = _open;
    return PageTag(
      'div',
      ref: _root,
      children: [
        if (_menu.trigger != null) _drawTrigger(context, button),
        if (_open) _panel(_cascades ? 0 : _path.length, name),
      ],
    );
  }
}

Widget drawSelect(ArcaneSelect w, BuildContext context, PageHost host) {
  final ArcaneFieldScope? scope = ArcaneFieldScope.forControl(context, w);
  return WithId(host, (context, fallback) {
    final FieldLinks links = FieldLinks(
      scope,
      w.id ?? fallback,
      error: w.error,
      more: w.describedBy,
      marked: w.invalid,
    );
    final bool off = !w.enabled || links.disabled;
    final String name =
        w.ariaLabel ?? w.label ?? scope?.label?.text ?? 'Options';
    return links.around(
      w.label,
      MenuPart(
        ArcaneDropdownMenu(
          id: '${links.id}-listbox',
          trigger: w,
          triggerLabel: name,
          menuLabel: name,
          items: [
            for (final ArcaneSelectOption option in w.options)
              MenuItemRadio(
                label: option.label,
                group: links.id,
                value: option.value,
                selected: option.value == w.selection,
                disabled: off || option.disabled,
                onChanged: w.select,
              ),
          ],
        ),
        host,
        field: w,
        links: links,
      ),
    );
  });
}
