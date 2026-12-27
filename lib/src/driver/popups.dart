import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/buttons.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/parts.dart';
import 'package:arcane_ui_test/src/driver/styled.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// Marks the button that closes a dialog, which gets the focus last.
const Object closeMark = 'close';

/// The trigger of a popover or a hover card, inside the hint of its button.
class _HintedTrigger extends Widget {
  final Button button;
  final PageTag tag;
  const _HintedTrigger(this.button, this.tag);
}

/// A hint, hover card or popover with the control that it belongs to.
class FloatingPart extends StatefulWidget with DriverPart {
  final FloatingSurface surface;
  final PageHost host;
  final bool disabled;
  const FloatingPart(this.surface, this.host, {required this.disabled});
  @override
  State<FloatingPart> createState() => _FloatingPartState();
}

class _FloatingPartState extends State<FloatingPart> {
  late final String _fallback = widget.host.newId;
  final PageRef _root = PageRef(), _trigger = PageRef(), _popup = PageRef();
  late final PageLayer _layer = PageLayer(
    _root,
    onOutside: ({required byPress}) {
      if (_card.closeOnOutsideClick) _surface.dismiss();
    },
    onEscape: ({required within}) {
      if (!_card.closeOnEscape) return false;
      _escape();
      // A hint under the pointer goes too, and the key goes on.
      return within || !_surface.hover;
    },
  );

  /// The surface was open when the pointer came down on its trigger.
  bool _pressedOpen = false;

  FloatingSurface get _surface => widget.surface;
  ArcaneHoverCard get _card => _surface.card;
  PageHost get _host => widget.host;
  bool get _visible => _surface.open && !widget.disabled;

  @override
  void initState() {
    super.initState();
    if (_visible) _host.layers.add(_layer);
  }

  @override
  void didUpdateWidget(FloatingPart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_visible) {
      if (_host.layers.remove(_layer) && !_surface.hover) _leave();
    } else if (!_host.layers.contains(_layer)) {
      _host.layers.add(_layer);
      if (_card.triggerType == FloatingTrigger.click) {
        _host.afterBuild(() {
          if (_popup.node case final PageNode popup? when mounted) {
            _host.focus.give(popup);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _host.layers.remove(_layer);
    super.dispose();
  }

  /// Gives the focus back to the trigger if it was in the popup.
  void _leave() {
    if (_popup.node?.contains(_host.focus.node) != true) return;
    if (_trigger.node case final PageNode trigger?) {
      _host.afterBuild(() => _host.focus.give(trigger));
    }
  }

  void _escape() {
    _surface.dismiss();
    if (_surface.hover) return;
    if (_trigger.node case final PageNode trigger?) _host.focus.give(trigger);
  }

  Button? get _button => switch (_surface.trigger) {
    ButtonSource(:final Button button) => button,
    final Button button => button,
    _HintedTrigger(:final Button button) => button,
    _ => null,
  };

  StyledBox? get _box => switch (_surface.trigger) {
    final StyledBox box when _takesFocus(box) => box,
    _ => null,
  };

  /// The words of the trigger, which name a popover as well.
  String? get _name => switch (_surface.trigger) {
    Text(:final String data) => data,
    _ => _box?.semantics.label ?? _button?.accessibleName ?? _button?.words,
  };

  Widget _drawTrigger(BuildContext context, String id) {
    final Widget source = _surface.trigger;
    final NavigationAction? action = source is NavigationAction ? source : null;
    final Button? button = _button;
    final StyledBox? box = _box;
    final Widget content = _surface.content;
    final String? hint = _surface.tooltip && content is Text
        ? content.data
        : null;
    final bool tells = _surface.hover && (hint == null || hint != _name);
    final ButtonLinks links = ButtonLinks(
      ref: source is _HintedTrigger ? null : _trigger,
      location: action?.location,
      newTab: action?.external ?? false,
      tabIndex: action == null || action.tabStop ? null : -1,
      current: action?.selected ?? false ? BoxCurrent.page : null,
      disabled: widget.disabled,
      expanded: _surface.hover
          ? action?.expanded
          : _surface.expanded && !widget.disabled,
      popup: _surface.hover ? null : BoxPopup.dialog,
      controls: !_surface.hover && _visible ? id : null,
      describedBy: tells && _visible ? id : null,
      hint: tells ? hint : null,
    );
    if (source is _HintedTrigger) return linkTag(source.tag, links);
    if (button != null) {
      final PageTag tag = drawButton(button, context, _host, links);
      return switch (_surface.triggerHint) {
        final String hint => _surface.hinted(_HintedTrigger(button, tag), hint),
        null => tag,
      };
    }
    if (box != null) {
      return linkTag(drawStyled(box, _host, () => _trigger.node!), links);
    }
    return linkTag(
      PageTag('div', tabIndex: widget.disabled ? null : 0, children: [source]),
      links,
    );
  }

  static bool _takesFocus(StyledBox box) => switch (box) {
    StyledBox(tabIndex: int()) => true,
    StyledBox(tag: BoxTag.button || BoxTag.summary) => true,
    _ => box.href != null,
  };

  @override
  Widget build(BuildContext context) {
    final String id = _card.id ?? _fallback;
    final Widget source = _surface.trigger;
    final bool hovers = _surface.hover && !widget.disabled;
    final bool mouse = _host.window.hovers;
    return PageTag(
      'div',
      ref: _root,
      onHover: hovers && mouse ? _surface.enter : null,
      onTouch: hovers && source is! NavigationAction
          ? () {
              _surface.enter(false);
              if (!_pressedOpen) _surface.enter(true);
            }
          : null,
      onFocus: hovers
          ? (inside, move) {
              if (!inside || move.shows) _surface.focus(inside);
            }
          : null,
      onPress: hovers
          ? () {
              _pressedOpen = _visible;
              if (_card.closeOnPress || _card.onPress != null) {
                (_surface.press ?? _surface.dismiss)();
              }
            }
          : null,
      children: [
        _drawTrigger(context, id),
        if (_visible)
          PageTag(
            'div',
            key: const ValueKey<String>('popup'),
            ref: _popup,
            id: id,
            role: _surface.hover ? 'tooltip' : 'dialog',
            floats: true,
            tabIndex: _surface.hover ? null : -1,
            semantics: BoxSemantics(
              label: _surface.hover ? null : _name ?? 'Details',
            ),
            children: [_surface.content],
          ),
      ],
    );
  }
}

/// A dialog, sheet or drawer. Like a `dialog` it stays on the page while it is
/// closed, without its contents.
class PanelPart extends StatefulWidget with DriverPart {
  final Panel panel;
  final List<Widget> contents;
  final PageHost host;
  const PanelPart(this.panel, this.contents, this.host);
  @override
  State<PanelPart> createState() => _PanelPartState();
}

class _PanelPartState extends State<PanelPart> {
  final PageRef _dialog = PageRef();
  late final PageLayer _layer = PageLayer(_dialog, onOutside: _pressOutside);
  bool _shown = false;
  PageNode? _before;

  Panel get _panel => widget.panel;
  PageHost get _host => widget.host;

  @override
  void initState() {
    super.initState();
    if (_panel.isOpen) _host.afterBuild(_sync);
  }

  @override
  void didUpdateWidget(PanelPart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_panel.isOpen || _shown) _host.afterBuild(_sync);
  }

  @override
  void dispose() {
    _hide();
    super.dispose();
  }

  void _pressOutside({required bool byPress}) {
    if (!byPress || !_panel.barrierDismissible) return;
    // A press beside several dialogs lands on the backdrop of the last one.
    if (_panel.focusTrap && _host.modals.lastOrNull != _dialog) return;
    _panel.onClose?.call();
  }

  void _sync() {
    if (!mounted) return;
    if (!_panel.isOpen) return _hide();
    _host.modals.remove(_dialog);
    if (_panel.focusTrap) _host.modals.add(_dialog);
    if (!_host.layers.contains(_layer)) _host.layers.add(_layer);
    _host.look.stale = true;
    if (_shown) return;
    _shown = true;
    _before = _host.focus.node;
    _host.focus.give(null);
    _host.look.refresh();
    final List<PageNode> stops = [
      for (final PageNode node in _dialog.node!.inside)
        // The arrow keys lead to the others of a group, such as its tabs.
        if (node.takesFocus && (node.tag.tabIndex ?? 0) >= 0) node,
    ];
    final PageNode? first =
        stops.where((node) => node.tag.autofocus).firstOrNull ??
        stops.where((node) => node.tag.mark != closeMark).firstOrNull ??
        stops.firstOrNull;
    _host.focus.give(first ?? (_panel.focusTrap ? _dialog.node : null));
  }

  void _hide() {
    if (!_shown) return;
    _shown = false;
    _host.modals.remove(_dialog);
    _host.layers.remove(_layer);
    _host.look.stale = true;
    final PageNode? focus = _host.focus.node;
    final bool restores =
        _panel.restoreFocus &&
        (focus == null || _dialog.node?.contains(focus) != false);
    final PageNode? before = _before;
    _before = null;
    if (!restores) return;
    if (before == null || !before.connected) return _host.focus.give(null);
    _host.look.refresh();
    if (before.takesFocus) _host.focus.give(before);
  }

  @override
  Widget build(BuildContext context) => PageTag(
    'dialog',
    ref: _dialog,
    id: _panel.id,
    role: _panel.alert ? 'alertdialog' : null,
    closed: !_panel.isOpen,
    semantics: BoxSemantics(label: _panel.label, modal: _panel.focusTrap),
    onKey: (key, _) {
      if (key.name != 'Escape') return false;
      if (_panel.escapeCloses) _panel.onClose?.call();
      return true;
    },
    children: _panel.isOpen ? widget.contents : const [],
  );
}

/// The parts of a dialog in the order in which the themes show them.
List<Widget> dialogContents(ArcaneDialog d, ArcaneTheme theme) {
  final ArcaneSheet? sheet = d is ArcaneSheet ? d : null;
  final ArcaneDrawer? drawer = d is ArcaneDrawer ? d : null;
  final ButtonStyleId style = theme.controls.buttonStyle;
  final bool classic = style == ButtonStyleId.win95;
  final bool closes = d.closesFromTitle(theme);
  Widget? header = sheet?.header ?? drawer?.header;
  String? title = d.title;
  // Plain words in the place of the header are a title.
  if (header case final Text words
      when words is! TextSpan &&
          switch (style) {
            ButtonStyleId.shadcn =>
              words.style?.color == null && (title ?? words.data) == words.data,
            ButtonStyleId.minimalism ||
            ButtonStyleId.neucomic ||
            ButtonStyleId.ascii ||
            ButtonStyleId.neubrutalism ||
            ButtonStyleId.studio => title == null,
            _ => false,
          }) {
    title = words.displayed;
    header = null;
  }
  // A bar at the edge has the button beside what names it.
  final bool closesInBar =
      closes &&
      d.placement != PanelPlacement.center &&
      switch (style) {
        ButtonStyleId.minimalism ||
        ButtonStyleId.shadcn ||
        ButtonStyleId.ascii ||
        ButtonStyleId.win95 => false,
        ButtonStyleId.arcane ||
        ButtonStyleId.neucomic ||
        ButtonStyleId.studio => header != null || title == null,
        _ => true,
      };
  final Widget close = PageTag(
    'button',
    key: const ValueKey<String>('close'),
    mark: closeMark,
    semantics: BoxSemantics(label: d.closeLabel),
    onTap: (_) => d.onClose?.call(),
  );
  // A window of Windows 95 has all of it in its caption.
  final Widget? caption = classic && title == null ? header : null;
  final List<Widget> named = [
    ?caption,
    if (title != null) PageTag.text(title),
    ?sheet?.titleTrailing,
    if (classic && closes) close,
  ];
  final Widget? heading = named.isEmpty ? null : PageTag('h2', children: named);
  final bool inOneBar =
      header == null && (title != null || style == ButtonStyleId.knowledgeBase);
  return [
    if (caption == null) ?header,
    if (inOneBar) ?heading,
    if (closesInBar) close,
    if (!inOneBar) ?heading,
    if (sheet?.description case final String note?) wordsOf(note, tag: 'div'),
    PageTag(
      'div',
      key: const ValueKey<String>('body'),
      children: [?d.child, ...?d.children],
    ),
    ...?d.actions,
    ?sheet?.footer ?? drawer?.footer,
    if (closes && !classic && !closesInBar) close,
  ];
}

/// A toast on its way in, in sight and on its way out.
class ToastPart extends StatefulWidget with DriverPart {
  final ToastSurface toast;
  final PageHost host;
  const ToastPart(this.toast, this.host);
  @override
  State<ToastPart> createState() => _ToastPartState();
}

class _ToastPartState extends State<ToastPart> {
  final PageRef _root = PageRef();
  PageNode? _before;

  @override
  void initState() {
    super.initState();
    widget.host.afterBuild(() {
      if (mounted) widget.toast.onPresent();
    });
  }

  @override
  void dispose() {
    final PageNode? before = _before;
    final PageFocusView focus = (
      node: widget.host.focus.node,
      inside: _root.node?.contains(widget.host.focus.node) ?? false,
    );
    if (before != null &&
        before.connected &&
        (focus.node == null || focus.inside)) {
      widget.host.focus.giveTo(before);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ToastSurface toast = widget.toast;
    final VoidCallback? dismiss = toast.content.dismiss;
    return PageTag(
      'div',
      ref: _root,
      id: toast.stacked ? null : toast.id,
      inert: toast.isExiting,
      onHover: toast.onHover,
      onFocus: (inside, move) {
        if (inside) {
          _before = move.from ?? _before;
        } else if (move.to != null) {
          _before = null;
        }
        toast.onFocus(inside);
      },
      onKey: dismiss == null
          ? null
          : (key, _) {
              if (key.name != 'Escape') return false;
              dismiss();
              return true;
            },
      children: [toast.content],
    );
  }
}

/// What has the focus as a toast goes.
typedef PageFocusView = ({PageNode? node, bool inside});

Widget drawToasts(ToastStack w) => boxOf([
  for (final bool top in const [true, false])
    if (w.edge(top) case final List<ArcaneToast> toasts when toasts.isNotEmpty)
      boxOf(toasts, key: ValueKey<bool>(top)),
]);

Widget drawAlert(AlertBody w) => PageTag(
  'div',
  role: w.alert.urgent ? 'alert' : 'status',
  children: [
    if (w.alert.title case final String title?) wordsOf(title, tag: 'div'),
    if (w.alert.message case final String message?)
      wordsOf(message, tag: 'div'),
    ?w.alert.child,
    ...w.actions,
  ],
);

/// The button of a navigation bar that shows its links under the mouse.
class NavPart extends StatefulWidget with DriverPart {
  final ArcaneNavDropdown menu;
  final PageHost host;
  const NavPart(this.menu, this.host);
  @override
  State<NavPart> createState() => _NavPartState();
}

class _NavPartState extends State<NavPart> {
  late final String _id = widget.host.newId;
  final PageRef _root = PageRef(), _trigger = PageRef();
  late final PageLayer _layer = PageLayer(
    _root,
    onOutside: ({required byPress}) => _close(restores: false),
    onEscape: ({required within}) {
      _close();
      return true;
    },
  );
  bool _open = false;

  /// Only the mouse has opened it, so it goes with the mouse.
  bool _passing = false;
  Timer? _leaving;

  @override
  void dispose() {
    _leaving?.cancel();
    widget.host.layers.remove(_layer);
    super.dispose();
  }

  void _show({bool byHover = false}) {
    _leaving?.cancel();
    if (_open) {
      if (!byHover) _passing = false;
      return;
    }
    _passing = byHover;
    widget.host.layers.add(_layer);
    setState(() => _open = true);
  }

  void _close({bool restores = true}) {
    _leaving?.cancel();
    if (!_open || !mounted) return;
    widget.host.layers.remove(_layer);
    if (restores) widget.host.focus.give(_trigger.node);
    setState(() => _open = false);
  }

  void _hover(bool inside) {
    if (inside) return _show(byHover: true);
    if (!_passing) return;
    _leaving?.cancel();
    _leaving = Timer(const Duration(milliseconds: 180), () {
      if (_passing) _close(restores: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ArcaneNavDropdown menu = widget.menu;
    return PageTag(
      'div',
      ref: _root,
      onHover: widget.host.window.hovers ? _hover : null,
      onKey: (key, _) {
        if (!_open || key.name != 'Escape') return false;
        _close();
        return true;
      },
      children: [
        drawButton(
          menu.trigger(
            context.theme,
            () => _open && !_passing ? _close() : _show(),
          ),
          context,
          widget.host,
          ButtonLinks(
            ref: _trigger,
            expanded: _open,
            controls: _open ? _id : null,
          ),
        ),
        if (_open)
          PageTag(
            'nav',
            id: _id,
            tabIndex: -1,
            semantics: BoxSemantics(label: menu.label),
            onFocus: (inside, _) {
              if (inside) _passing = false;
            },
            children: [menu.panel(_close)],
          ),
      ],
    );
  }
}
