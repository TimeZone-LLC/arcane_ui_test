import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/calendar_face.dart';
import 'package:arcane_ui/sidebar_face.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/parts.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// A drawn box with what it opens. The rest of it stays as it is.
PageTag linkTag(PageTag tag, ButtonLinks links) => PageTag(
  tag.tag,
  key: tag.key,
  role: tag.role,
  semantics: BoxSemantics(
    role: tag.semantics.role,
    label: tag.semantics.label,
    labelledBy: tag.semantics.labelledBy,
    describedBy: idsOf([tag.semantics.describedBy, links.describedBy]),
    controls: links.controls ?? tag.semantics.controls,
    activeChild: tag.semantics.activeChild,
    roleDescription: tag.semantics.roleDescription,
    expanded: links.expanded ?? tag.semantics.expanded,
    selected: tag.semantics.selected,
    pressed: tag.semantics.pressed,
    checked: tag.semantics.checked,
    current: tag.semantics.current,
    live: tag.semantics.live,
    popup: links.popup ?? tag.semantics.popup,
    range: tag.semantics.range,
    axis: tag.semantics.axis,
    atomic: tag.semantics.atomic,
    busy: tag.semantics.busy,
    invalid: tag.semantics.invalid,
    modal: tag.semantics.modal,
    disabled: tag.semantics.disabled,
    hidden: tag.semantics.hidden,
  ),
  styles: tag.styles,
  groups: tag.groups,
  id: tag.id,
  title: tag.title,
  labelFor: tag.labelFor,
  href: tag.href,
  hint: links.hint ?? tag.hint,
  newTab: tag.newTab,
  leads: tag.leads,
  tabIndex: tag.tabIndex,
  disabled: tag.disabled,
  inert: tag.inert,
  open: tag.open,
  autofocus: tag.autofocus,
  ref: links.ref ?? tag.ref,
  mark: tag.mark,
  onTap: tag.onTap,
  onHeldTap: tag.onHeldTap,
  onMenu: tag.onMenu,
  onTapOutside: tag.onTapOutside,
  onHover: tag.onHover,
  onFocus: tag.onFocus,
  onKey: tag.onKey,
  onFold: tag.onFold,
  drag: tag.drag,
  children: tag.children,
);

/// What the owner of a button adds to it, such as the menu that it opens.
final class ButtonLinks {
  final String? id, controls, describedBy, hint;
  final BoxPopup? popup;
  final bool? expanded;
  final BoxCurrent? current;
  final int? tabIndex;
  final bool disabled, newTab;

  /// Where a navigation leads that has a button for a face.
  final Uri? location;
  final PageRef? ref;
  final Object? mark;
  final bool Function(PageKey key, PageNode node)? onKey;
  final ValueChanged<PointerSpot>? onMenu;
  const ButtonLinks({
    this.id,
    this.controls,
    this.describedBy,
    this.hint,
    this.popup,
    this.expanded,
    this.current,
    this.tabIndex,
    this.disabled = false,
    this.newTab = false,
    this.location,
    this.ref,
    this.mark,
    this.onKey,
    this.onMenu,
  });
}

/// The button of a choice, a menu or a form.
PageTag drawButton(
  Button w,
  BuildContext context,
  PageHost host, [
  ButtonLinks links = const ButtonLinks(),
]) {
  final Uri? location = links.location ?? w.destination;
  final bool link = location != null;
  final bool managed =
      w.type != ButtonType.button &&
      w.href == null &&
      !link &&
      FormActions.of(context) != null;
  final VoidCallback? formAction = managed ? w.action(context) : null;
  final bool disabled =
      links.disabled || !w.enabled || managed && formAction == null;
  final VoidCallback? press = formAction ?? w.onPressed;
  final ChoiceTrigger? choice = w is ChoiceTrigger ? w : null;
  final PageRef ref = links.ref ?? PageRef();
  final bool local = link && !location.hasScheme && w.onNavigate != null;

  void follow(bool _) {
    if (w.preserveDefaultAction) w.onPressed?.call();
    if (local) w.onNavigate!(location);
  }

  void run(bool _) {
    if (w is ClearButton) _focusField(host, ref.node);
    press!();
  }

  final String? words = w.caption;
  final ArcaneGlyph? icon = w.loading ? null : w.icon;
  return PageTag(
    link ? 'a' : 'button',
    id: links.id ?? w.id,
    ref: ref,
    mark: links.mark,
    href: link ? '$location' : null,
    newTab: links.newTab && link,
    leads: !local,
    disabled: !link && disabled,
    tabIndex: switch (w) {
      MonthButton(date: DateTime(), :final bool tabStop) => tabStop ? 0 : -1,
      _ => links.tabIndex,
    },
    hint: links.hint,
    autofocus: w.autofocus,
    semantics: BoxSemantics(
      label: w.semanticLabel != null || icon != null
          ? w.accessibleName ?? w.words
          : null,
      pressed: w.pressed,
      busy: w.loading,
      popup: choice != null ? BoxPopup.dialog : links.popup,
      expanded: choice?.expanded ?? links.expanded,
      controls: choice?.expanded == true ? choice!.dialogId : links.controls,
      describedBy: links.describedBy,
      current: switch (w) {
        PageButton(current: true) => BoxCurrent.page,
        CalendarButton(today: true) => BoxCurrent.item,
        _ => links.current,
      },
      invalid: choice?.invalid ?? false,
    ),
    onKey: links.onKey,
    onMenu: links.onMenu,
    onTap: link
        ? (w.preserveDefaultAction && w.onPressed != null || local
              ? follow
              : null)
        : disabled || press == null
        ? null
        : run,
    children: [
      if (icon != null) const PageTag.decoration(),
      if (words != null)
        PageTag.text(words)
      else if (w.child case final Widget child?)
        child,
      if (w case SidebarButton(:final String? detail, :final String? note))
        for (final String extra in [?detail, ?note]) wordsOf(extra),
    ],
  );
}

/// A way through the app, with its hint around it.
Widget drawNavigation(NavigationAction w, BuildContext context, PageHost host) {
  if (w.tooltip case final String tip?) {
    return ArcaneTooltip(
      text: tip,
      child: NavigationAction(
        button: w.button,
        location: w.location,
        tabStop: w.tabStop,
        external: w.external,
        selected: w.selected,
        expanded: w.expanded,
      ),
    );
  }
  return drawButton(w.button, context, host, linksOf(w));
}

ButtonLinks linksOf(NavigationAction w) => ButtonLinks(
  location: w.location,
  newTab: w.external,
  tabIndex: w.tabStop ? null : -1,
  current: w.selected ? BoxCurrent.page : null,
  expanded: w.expanded,
);

/// A button that empties a field leaves the reader in it.
void _focusField(PageHost host, PageNode? button) {
  for (final PageNode around in button?.ancestors ?? const <PageNode>[]) {
    for (final PageNode node in around.inside) {
      if (!node.takesFocus) continue;
      if (node.tag.isField || node.tag.semantics.popup == BoxPopup.dialog) {
        return host.focus.giveTo(node);
      }
    }
  }
}

PageTag drawCard(Card w) {
  final Uri? destination = w.destination;
  final VoidCallback? onTap = w.onTap;
  final bool local =
      destination != null && !destination.hasScheme && w.onNavigate != null;
  return PageTag(
    destination != null
        ? 'a'
        : onTap != null
        ? 'button'
        : 'section',
    href: destination?.toString(),
    newTab: w.isExternal && !local,
    leads: !local,
    semantics: BoxSemantics(
      label: w.ariaLabel,
      pressed: w.pressed,
      current: w.currentPage ? BoxCurrent.page : null,
    ),
    onTap: onTap != null
        ? (_) => onTap()
        : local
        ? (_) => w.onNavigate!(destination)
        : null,
    children: [w.content],
  );
}

/// The gestures have a button around them, so that keys reach them as well.
PageTag drawGesture(OnGesture w, PageHost host) {
  final bool asksMenu = w.type == GestureType.secondaryPress;
  return PageTag(
    'div',
    role: 'button',
    tabIndex: 0,
    onTap: w.type == GestureType.press ? (_) => w.action() : null,
    onMenu: asksMenu ? (_) => w.action() : null,
    onDoubleTap: w.type == GestureType.doublePress ? w.action : null,
    onHold: w.type == GestureType.longPress ? w.action : null,
    onKey: (key, node) {
      if (host.focus.node != node || !key.plain) return false;
      if (key.name != 'Enter' && key.name != ' ') return false;
      w.action();
      return true;
    },
    children: [w.child],
  );
}
