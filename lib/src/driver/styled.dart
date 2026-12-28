import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// The element of a widget that owns its look. The [node] is the one on the
/// page once it is there.
PageTag drawStyled(Widget widget, PageHost host, PageNode Function() node) =>
    switch (widget) {
      final StyledBox box => drawBox(box, host, node),
      final StyledField field => _field(field, host, node),
      TextRun(:final String text) => PageTag.text(text),
      final StyledDrawing drawing => PageTag(
        'svg',
        semantics: BoxSemantics.decoration,
        styles: drawing.styles,
        groups: drawing.groups,
      ),
      _ => throw UnsupportedError('${widget.runtimeType} is no styled widget'),
    };

/// Reports the focus after the event, as the box may be gone by then.
void Function(bool inside, FocusMove move)? follow(
  ValueChanged<bool>? onFocus,
  PageNode Function() node,
) => onFocus == null
    ? null
    : (inside, _) => scheduleMicrotask(() {
        if (node().connected) onFocus(inside);
      });

PageTag drawBox(
  StyledBox box,
  PageHost host,
  PageNode Function() node, {
  PageRef? ref,
}) {
  final bool link = box.href != null && !box.disabled;
  final VoidCallback? onTap = box.disabled ? null : box.onTap;
  return PageTag(
    box.tag.name,
    ref: ref,
    role: box.semantics.role?.name,
    semantics: box.semantics,
    styles: [...box.styles, ?box.moving],
    groups: box.groups,
    flows: true,
    id: box.id,
    title: box.title,
    labelFor: box.labelFor,
    href: link ? box.href : null,
    newTab: box.newTab,
    // The box answers for its link, so the page stays.
    leads: box.onTap == null,
    tabIndex: box.tabIndex,
    tabPasses: box.tabPasses,
    disabled: box.disabled,
    inert: box.inert,
    open: box.open,
    onTap: onTap == null ? null : (_) => onTap(),
    onHeldTap: box.disabled ? null : box.onHeldTap,
    onMenu: box.disabled ? null : box.onMenu,
    onTapOutside: box.onTapOutside,
    onDismiss: box.onDismiss,
    onHover: box.onHover,
    onFocus: follow(box.onFocus, node),
    onKey: box.onKey == null
        ? null
        : (key, _) => box.onKey!(host.focus.pressOf(key, host.focus.node)),
    onFold: box.onToggle,
    drag: box.drag,
    onWheel: box.disabled ? null : box.onWheel,
    children: box.children,
  );
}

PageTag _field(StyledField field, PageHost host, PageNode Function() node) =>
    PageTag(
      field.lines == null ? 'input' : 'textarea',
      type: field.type.name,
      role: field.semantics.role?.name,
      semantics: field.semantics,
      styles: field.styles,
      groups: field.groups,
      id: field.id,
      placeholder: field.placeholder,
      text: field.value,
      keepsTyping: field.value != null,
      maxLength: field.maxLength,
      tabIndex: field.tabIndex,
      disabled: field.disabled,
      readOnly: field.readOnly,
      autofocus: field.autofocus,
      onTap: field.onTap == null ? null : (_) => field.onTap!(),
      onFocus: follow(field.onFocus, node),
      onText: field.onChanged,
      onPaste: field.onPaste,
      onKey: field.onKey == null && field.onSubmitted == null
          ? null
          : (key, at) {
              if (field.onKey?.call(host.focus.pressOf(key, at)) ?? false)
                return true;
              if (key.name != 'Enter' ||
                  field.lines != null ||
                  field.onSubmitted == null) {
                return false;
              }
              at.typed.settle();
              field.onSubmitted!(at.text);
              return true;
            },
    );
