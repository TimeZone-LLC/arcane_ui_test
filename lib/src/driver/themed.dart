import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/comic_face.dart';
import 'package:arcane_ui/meter_face.dart';
import 'package:arcane_ui/picker_face.dart';
import 'package:arcane_ui_test/src/driver/buttons.dart';
import 'package:arcane_ui_test/src/driver/caret.dart';
import 'package:arcane_ui_test/src/driver/data.dart';
import 'package:arcane_ui_test/src/driver/fields.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/menus.dart';
import 'package:arcane_ui_test/src/driver/parts.dart';
import 'package:arcane_ui_test/src/driver/pickers.dart';
import 'package:arcane_ui_test/src/driver/popups.dart';
import 'package:arcane_ui_test/src/driver/styled_parts.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// What a host makes of a widget that takes its look from the theme: the
/// elements, names and states, without the look.
Widget drawThemed(Widget w, BuildContext context, PageHost host) =>
    _drawText(w, context) ??
    _drawControl(w, context, host) ??
    _drawPopup(w, context, host) ??
    _drawPart(w, context, host) ??
    _drawLayout(w, host) ??
    (throw UnsupportedError(
      'The driver does not know how to draw ${w.runtimeType}',
    ));

/// What a host draws in place of the build of [w], or null.
Widget? drawInstead(StatelessWidget w, BuildContext context, PageHost host) {
  final bool themed = context.theme.colors.roles != null;
  switch (w) {
    case ComboboxControl() || DatePickerControl()
        when themed && (w as PickerControl).trigger.face != null:
      return PickerPart(w, host);
    case ArcaneDialog():
      final Widget built = w.build(context);
      if (built is! Panel) return built;
      final bool faced = themed && w.child is! CommandRegion;
      return PanelPart(
        built,
        faced ? dialogContents(w, context.theme) : [built.content],
        host,
      );
    case ArcaneMenubar():
      return PageTag('div', mark: menubarMark, children: [w.build(context)]);
    default:
      return null;
  }
}

final RegExp _letters = RegExp(r'[\p{L}\p{N}]', unicode: true);

String _tagOf(TextRole role, {bool heading = false}) => switch (role) {
  TextRole.title => 'h1',
  TextRole.section => 'h2',
  TextRole.subsection => 'h3',
  TextRole.minorHeading => 'h4',
  TextRole.code => 'code',
  TextRole.paragraph => 'p',
  TextRole.inline => heading ? 'h2' : 'span',
};

Widget _picture(String? label, {String tag = 'span'}) => PageTag(
  tag,
  role: label == null ? null : 'img',
  semantics: BoxSemantics(label: label, hidden: label == null),
);

Widget? _drawText(Widget w, BuildContext context) => switch (w) {
  Text() => PageTag(
    _tagOf(w.role, heading: w.heading),
    semantics: BoxSemantics(
      hidden: w.excludeSemantics || !w.selectable && !_letters.hasMatch(w.data),
    ),
    children: [PageTag.text(w.displayed)],
  ),
  RichText() => PageTag(_tagOf(w.role), flows: true, children: w.children),
  ArcaneItem() => switch (linkDestination(w.href)) {
    null => w.child,
    final Uri destination => PageTag(
      'a',
      href: '$destination',
      newTab: w.external,
      leads: destination.hasScheme || w.onNavigate == null,
      semantics: BoxSemantics(label: w.semanticLabel),
      onTap: destination.hasScheme || w.onNavigate == null
          ? null
          : (_) => w.onNavigate!(destination),
      children: [w.linkContent(context.theme)],
    ),
  },
  ArcaneGlyph() || InkStars() => const PageTag.decoration(),
  Icon(:final String label) => _picture(label.isEmpty ? null : label),
  Image(:final String alt) ||
  CardImage(:final String alt) => PageTag('img', alt: alt),
  AsciiText(:final String text) => PageTag(
    'span',
    role: 'img',
    semantics: BoxSemantics(label: text),
  ),
  AsciiArt(heading: true, :final String label?) => PageTag(
    'h1',
    semantics: BoxSemantics(label: label),
  ),
  AsciiArt(:final String? label, :final int? percent) =>
    percent == null
        ? _picture(label)
        : PageTag(
            'span',
            role: 'meter',
            tabIndex: label == null || w.picture != null || w.clip ? null : 0,
            semantics: BoxSemantics(
              label: label,
              hidden: label == null,
              range: BoxRange(percent.toDouble()),
            ),
          ),
  AsciiSignal() => boxOf([SignalSeries(w).plot(w)]),
  AsciiField(:final Widget? child, :final String? label) =>
    child == null
        ? _picture(label)
        : PageTag('div', children: [if (label != null) _picture(label), child]),
  ArcaneCheckList(:final Iterable<Widget> rows) => PageTag(
    'ul',
    children: [
      for (final Widget row in rows) PageTag('li', children: [row]),
    ],
  ),
  ListMarker(:final String? label) => _picture(label),
  ArcaneKbd(:final String label) => PageTag(
    'span',
    role: 'group',
    semantics: BoxSemantics(label: label),
    children: [for (final String part in w.parts) wordsOf(part, tag: 'kbd')],
  ),
  ArcaneStatusBadge(:final String label) => PageTag(
    'span',
    children: [?w.icon, PageTag.text(label)],
  ),
  ArcaneSkeleton() => const PageTag.decoration(),
  ArcaneSeparator() => PageTag(
    'div',
    role: w.decorative ? 'none' : 'separator',
    semantics: BoxSemantics(
      label: w.decorative ? null : w.semantics,
      axis: w.vertical ? Axis.vertical : null,
    ),
    children: [
      if (w.caption case final String words? when words.isNotEmpty)
        PageTag.text(words),
    ],
  ),
  ArcaneSlotCounter() => PageTag(
    'span',
    role: 'img',
    semantics: BoxSemantics(label: w.description(w.fixedValue ?? w.minValue)),
  ),
  ArcaneSlotCounterRow(:final List<Widget> counters) => boxOf(counters),
  MinimalismDatum(:final String label, :final String? value) => PageTag(
    'span',
    children: [PageTag.text(label), if (value != null) wordsOf(value)],
  ),
  MinimalismText(:final String text) => wordsOf(text),
  MinimalismOrbit(:final List<Widget> children) => boxOf(children),
  MinimalismReveal(:final Widget child) => boxOf([child]),
  _ => null,
};

PageTag _meter(double? value, String? label) => PageTag(
  'div',
  role: 'progressbar',
  semantics: BoxSemantics(
    label: label ?? 'Progress',
    busy: value == null,
    range: value == null ? null : BoxRange((value * 100).roundToDouble()),
  ),
);

Widget? _drawControl(Widget w, BuildContext context, PageHost host) =>
    switch (w) {
      Button(tooltip: final String tip?) => ArcaneTooltip(
        text: tip,
        child: Button.from(w, tipped: false),
      ),
      Button() => drawButton(w, context, host),
      Card() => drawCard(w),
      NavigationAction() => drawNavigation(w, context, host),
      TextInput() => drawTextInput(w, context, host),
      CaretField() => CaretPart(w, host),
      Checkbox() => drawCheckbox(w, context, host),
      ArcaneRadioGroup<Object?>() => drawRadioGroup(w, context, host),
      ArcaneSelect() => drawSelect(w, context, host),
      SliderTrack() => drawSlider(w, context),
      Slider() => SliderTrack(
        ArcaneSlider(
          value: w.value,
          min: w.min,
          max: w.max,
          ariaLabel: w.label,
          disabled: w.onChanged == null,
          onChanged: w.onChanged,
        ),
      ),
      DatePicker() => drawDate(w, context, host),
      OtpSlots() => drawOtp(w, context, host),
      ArcaneFormField() => WithId(host, (_, id) => w.scope(id)),
      FieldLayout() => drawFieldLayout(w, context),
      ArcaneFieldLabel() => drawFieldLabel(w, context),
      ArcaneFieldDescription() => drawFieldNote(w, context),
      ArcaneFieldError() => drawFieldError(w, context),
      ArcaneFieldSet() => PageTag(
        'fieldset',
        disabled: w.disabled,
        children: [?w.legend, w.content],
      ),
      ArcaneFieldLegend(:final String text) => wordsOf(text, tag: 'legend'),
      DisclosureTrigger() => PageTag(
        'button',
        semantics: BoxSemantics(expanded: w.expanded),
        onTap: (_) => w.onPressed(),
        children: [w.summary],
      ),
      OnGesture() => drawGesture(w, host),
      OnHover() => PageTag('div', onHover: w.action, children: [w.child]),
      GalleryGrip() => const PageTag.decoration(),
      _ => null,
    };

Widget? _drawPopup(Widget w, BuildContext context, PageHost host) =>
    switch (w) {
      ArcaneDropdownMenu() => MenuPart(w, host),
      FloatingSurface() => FloatingPart(
        w,
        host,
        disabled: ArcaneFieldScope.maybeOf(context)?.disabled ?? false,
      ),
      Tooltip(:final String message, :final Widget child) => ArcaneTooltip(
        text: message,
        child: child,
      ),
      Panel() => PanelPart(w, [w.content], host),
      ToastStack() => drawToasts(w),
      ToastSurface() => ToastPart(w, host),
      AlertBody() => drawAlert(w),
      ArcaneNavDropdown() => NavPart(w, host),
      CommandRegion() => drawCommands(w, host),
      AreaLayer() => PageTag(
        'div',
        floats: true,
        keepsFocus: w.keepsFocus,
        children: [w.child],
      ),
      _ => null,
    };

Widget? _drawPart(Widget w, BuildContext context, PageHost host) => switch (w) {
  ArcaneTabBar() => drawTabs(w, host),
  BreadcrumbTrail() => drawTrail(w),
  ListView() => ListPart(w),
  DataTableView() => drawDataTable(w, context.theme),
  StaticTable() => drawTable(w),
  ProseTable() => drawProseTable(w),
  KeyValueTable() => drawFacts(w),
  LeaderRow() => boxOf([w.label, w.value]),
  ResizableLayout() => drawResizable(w),
  MeterBar() => _meter(w.indeterminate ? null : w.value, w.label),
  ProgressBar() => _meter(w.indeterminate ? null : w.value, w.label),
  ArcaneCircularProgress() => _meter(w.amount, w.label),
  ArcaneLoadingSpinner(:final String label) => PageTag(
    'span',
    role: 'status',
    semantics: BoxSemantics(label: label),
  ),
  ArcaneAvatar(:final VoidCallback? onTap) => PageTag(
    onTap == null ? 'span' : 'button',
    role: onTap == null ? 'img' : null,
    semantics: BoxSemantics(label: w.semantics),
    onTap: onTap == null ? null : (_) => onTap(),
  ),
  ArcaneAvatarBadge() => _picture(w.semantics),
  CarouselRegion() => PageTag(
    'section',
    semantics: BoxSemantics(label: w.label, roleDescription: 'carousel'),
    onHover: host.window.hovers ? w.onHover : null,
    onFocus: (inside, _) => w.onFocus(inside),
    children: [w.child],
  ),
  CarouselTrack() => PageTag(
    'div',
    children: [
      for (final (int index, Widget slide) in w.config.children.indexed)
        PageTag(
          'div',
          role: 'group',
          semantics: BoxSemantics(
            label: '${index + 1} of ${w.length}',
            roleDescription: 'slide',
          ),
          inert: w.scrollable && !w.interactive(index),
          children: [slide],
        ),
    ],
  ),
  GalleryRegion() => PageTag(
    'section',
    id: w.id,
    semantics: BoxSemantics(label: w.label),
    children: [w.child],
  ),
  GalleryBoard() => boxOf([
    for (int index = 0; index < w.keys.length; index++)
      boxOf([w.handle(index), w.tile(index, w.width)]),
  ]),
  FlexiCardRun() => boxOf([
    for (int index = 0; index < w.group.items.length; index++)
      PageTag(
        'div',
        onHover: (inside) => w.hover(index, inside),
        onFocus: (inside, _) => w.focus(index, inside),
        onKey: (key, _) {
          if (key.name != 'Escape' || w.active == null) return false;
          w.dismiss();
          return true;
        },
        children: [w.content(index)],
      ),
  ]),
  _ => null,
};

Widget? _drawLayout(Widget w, PageHost host) => switch (w) {
  Flex(:final List<Widget> children) ||
  Wrap(:final List<Widget> children) ||
  Stack(:final List<Widget> children) ||
  ResponsiveGrid(:final List<Widget> children) ||
  Carpet(:final List<Widget> children) ||
  ArcaneDirection(:final List<Widget> children) => boxOf(children),
  Flexible(:final Widget child) ||
  Positioned(:final Widget child) ||
  AspectRatio(:final Widget child) ||
  SafeArea(:final Widget child) ||
  SingleChildScrollView(:final Widget child) ||
  DisclosureContent(:final Widget child) ||
  AsciiFrame(:final Widget child) => boxOf([child]),
  Align(:final Widget? child) ||
  Container(:final Widget? child) => boxOf([?child]),
  LayoutBuilder() => LayoutPart(w, host),
  ControlGroup() => PageTag(
    'div',
    id: w.id,
    role: 'group',
    semantics: BoxSemantics(label: w.label),
    children: [w.child],
  ),
  NavigationRegion() => PageTag(
    'nav',
    semantics: BoxSemantics(label: w.label),
    children: [w.child],
  ),
  ArcaneScrollArea() => PageTag(
    'div',
    role: w.label == null ? null : 'region',
    tabIndex: 0,
    semantics: BoxSemantics(label: w.label),
    children: [w.child],
  ),
  ArcanePage() => PageTag(
    w.standalone ? 'main' : 'section',
    id: w.id,
    semantics: BoxSemantics(label: w.semanticLabel ?? w.title),
    children: [w.content],
  ),
  ScreenFrame(:final FillScreen screen) => _drawScreen(screen),
  StyledImage() => ImagePart(w, host),
  StyledSelect() => ChoicePart(w, host),
  StyledBox() => DialogPart(w, host),
  _ => null,
};

Widget _drawScreen(FillScreen s) => boxOf([
  if (s.background case final Widget part?)
    PageTag('div', inert: true, children: [part]),
  if (s.sidebar case final Widget part?) PageTag('aside', children: [part]),
  if (s.header case final Widget part?) PageTag('header', children: [part]),
  PageTag('div', key: const ValueKey<String>('body'), children: [s.child]),
  if (s.fab case final Widget part?) boxOf([part]),
  if (s.footer case final Widget part?) PageTag('footer', children: [part]),
  if (s.foreground case final Widget part?)
    PageTag('div', inert: true, children: [part]),
]);

/// Builds again when the window or a known box around it changes its size.
class LayoutPart extends StatefulWidget with DriverPart {
  final LayoutBuilder layout;
  final PageHost host;
  const LayoutPart(this.layout, this.host);
  @override
  State<LayoutPart> createState() => _LayoutPartState();
}

class _LayoutPartState extends State<LayoutPart> {
  final PageRef _ref = PageRef();
  late final VoidCallback _stop;
  BoxArea? _built;

  BoxArea get _room => widget.host.window.roomAt(_ref.node);

  @override
  void initState() {
    super.initState();
    _stop = widget.host.window.onLayout(_measure);
    widget.host.afterBuild(_measure);
  }

  void _measure() {
    widget.host.look.refresh();
    if (mounted && _built != _room) setState(() {});
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final BoxArea room = _built = _room;
    return PageTag(
      'div',
      ref: _ref,
      children: [
        widget.layout.builder(
          context,
          BoxConstraints(
            viewportWidth: widget.host.window.width,
            touch: !widget.host.window.hovers,
            maxWidth: room.width,
            maxHeight: room.height,
          ),
        ),
      ],
    );
  }
}

/// A picture that is there as soon as it is on the page.
class ImagePart extends StatefulWidget with DriverPart {
  final StyledImage image;
  final PageHost host;
  const ImagePart(this.image, this.host);
  @override
  State<ImagePart> createState() => _ImagePartState();
}

class _ImagePartState extends State<ImagePart> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ImagePart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image.source != widget.image.source) _load();
  }

  void _load() => widget.host.afterBuild(() {
    if (mounted) widget.image.onLoaded?.call();
  });

  @override
  Widget build(BuildContext context) {
    final StyledImage image = widget.image;
    return PageTag(
      'img',
      id: image.id,
      alt: image.alt,
      styles: [...image.styles, ?image.moving],
      groups: image.groups,
    );
  }
}
