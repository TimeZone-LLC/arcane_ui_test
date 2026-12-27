import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/parts.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// The id of a control, and those of the messages below it.
final class FieldLinks {
  final ArcaneFieldScope? scope;
  final String fallback;
  final String? error, helper, more;
  final bool marked;
  const FieldLinks(
    this.scope,
    this.fallback, {
    this.error,
    this.helper,
    this.more,
    this.marked = false,
  });

  String get id => scope?.controlId ?? fallback;
  bool get disabled => scope?.disabled ?? false;
  bool get invalid => marked || scope?.invalid == true || error != null;
  String? get describedBy => idsOf([
    ...?scope?.describedByIds,
    more,
    if (helper != null) '$id-help',
    if (error != null) '$id-invalid',
  ]);

  /// The control with its label above and its messages below.
  PageTag around(String? label, Widget control, {Widget? beside}) => boxOf([
    if (label != null)
      PageTag('label', labelFor: id, children: [PageTag.text(label)]),
    // Stays while the parts around it come and go.
    PageTag(
      'div',
      key: const ValueKey<String>('editor'),
      children: [control, ?beside],
    ),
    if (error case final String error?)
      PageTag(
        'span',
        id: '$id-invalid',
        role: 'alert',
        children: [PageTag.text(error)],
      ),
    if (helper case final String helper?) wordsOf(helper, id: '$id-help'),
  ]);
}

Widget drawTextInput(TextInput w, BuildContext context, PageHost host) {
  final ArcaneFieldScope? scope = ArcaneFieldScope.forControl(context, w);
  final Widget? action = FieldAction.of(context)?.action;
  return WithId(host, (context, fallback) {
    final FieldLinks links = FieldLinks(
      scope,
      w.id ?? fallback,
      error: w.error,
      helper: w.helperText,
    );
    final bool several = w is TextArea;
    final int? digits = w is OtpField ? w.length : null;
    final PageRef ref = PageRef();
    final Widget editor = PageTag(
      several ? 'textarea' : 'input',
      key: const ValueKey<String>('field'),
      ref: ref,
      id: links.id,
      type: several ? 'text' : w.type.name,
      name: w.name,
      text: w.value ?? '',
      rewrites:
          w.value != null &&
          (digits != null || w.type == TextInputType.password),
      placeholder: w.placeholder,
      disabled: w.disabled || links.disabled,
      readOnly: w.readOnly,
      autofocus: w.autofocus && !w.disabled && !links.disabled,
      semantics: BoxSemantics(
        label: w.label == null && scope?.label == null ? w.name : null,
        describedBy: links.describedBy,
        invalid: links.invalid,
      ),
      onText: (text) {
        if (digits == null) return w.onChanged?.call(text);
        final String clean = OtpField.normalize(text, digits);
        ref.node?.write(clean);
        w.onChanged?.call(clean);
      },
      onFocus: (inside, _) => (inside ? w.onFocus : w.onBlur)?.call(),
      onKey: several || w.onSubmitted == null
          ? null
          : (key, node) {
              if (key.name != 'Enter') return false;
              w.onSubmitted!(node.text);
              return true;
            },
    );
    return links.around(
      w.label,
      PageTag('span', children: [?w.prefix, editor, ?w.suffix]),
      beside: action,
    );
  });
}

Widget drawCheckbox(Checkbox w, BuildContext context, PageHost host) {
  final ArcaneFieldScope? scope = ArcaneFieldScope.forControl(context, w);
  final ToggleSwitch? toggle = w is ToggleSwitch ? w : null;
  return WithId(host, (context, fallback) {
    final FieldLinks links = FieldLinks(
      scope,
      w.id ?? fallback,
      helper: w.description,
      more: toggle?.describedBy,
      marked: toggle?.invalid ?? false,
    );
    final ValueChanged<bool>? change = links.disabled || w.disabled
        ? null
        : w.onChanged;
    final bool helpInside = toggle == null && w.description != null;
    final Widget input = PageTag(
      'input',
      key: const ValueKey<String>('field'),
      type: 'checkbox',
      role: toggle == null ? null : 'switch',
      id: links.id,
      name: w.group,
      disabled: change == null,
      semantics: BoxSemantics(
        label:
            w.ariaLabel ??
            (helpInside && w.label.isNotEmpty
                ? w.label
                : w.label.isEmpty && scope?.label == null
                ? w.group
                : null),
        checked: w.value,
        describedBy: links.describedBy,
        invalid: links.invalid,
      ),
      onTap: change == null ? null : (_) => change(!w.value),
    );
    final Widget words = PageTag(
      'span',
      key: const ValueKey<String>('words'),
      children: [
        if (w.label.isNotEmpty) PageTag.text(w.label),
        if (helpInside) wordsOf(w.description!, id: '${links.id}-help'),
      ],
    );
    final PageTag label = PageTag(
      'label',
      labelFor: links.id,
      children: toggle?.labelLeft ?? false ? [words, input] : [input, words],
    );
    return helpInside || w.description == null
        ? label
        : links.around(null, label);
  });
}

Widget drawRadioGroup(
  ArcaneRadioGroup<Object?> w,
  BuildContext context,
  PageHost host,
) {
  final ArcaneFieldScope? scope = ArcaneFieldScope.forControl(context, w);
  return WithId(host, (context, fallback) {
    final FieldLinks links = FieldLinks(
      scope,
      w.id ?? scope?.controlId ?? fallback,
      error: w.error,
      helper: w.helperText,
    );
    final String group = w.name ?? w.id ?? fallback;
    return PageTag(
      'fieldset',
      role: 'radiogroup',
      id: links.id,
      disabled: scope?.disabled == true || w.disabled,
      semantics: BoxSemantics(
        labelledBy: scope?.groupLabelId,
        describedBy: links.describedBy,
        invalid: links.invalid,
      ),
      children: [
        if (w.label case final String label?) wordsOf(label, tag: 'legend'),
        for (final (int index, RadioOption<Object?> option)
            in w.options.indexed)
          PageTag(
            'label',
            key: ValueKey<Object?>(option.value),
            children: [
              PageTag(
                'input',
                type: 'radio',
                name: group,
                id: option.id,
                disabled: !w.enabledAt(index),
                semantics: BoxSemantics(checked: index == w.selectedIndex),
                onTap: (_) {
                  if (index != w.selectedIndex) w.select(index);
                },
                onKey: (key, node) => _moveChoice(host, key, node),
              ),
              ?option.icon,
              PageTag(
                'span',
                children: [
                  PageTag.text(option.label),
                  if (option.description case final String note?) wordsOf(note),
                ],
              ),
            ],
          ),
        if (w.helperText case final String help?)
          wordsOf(help, tag: 'div', id: '${links.id}-help'),
        if (w.error case final String error?)
          PageTag(
            'div',
            id: '${links.id}-invalid',
            role: 'alert',
            children: [PageTag.text(error)],
          ),
      ],
    );
  });
}

/// The arrows go round the radio buttons of a group and choose at once.
bool _moveChoice(PageHost host, PageKey key, PageNode node) {
  final int step = switch (key.name) {
    'ArrowDown' || 'ArrowRight' => 1,
    'ArrowUp' || 'ArrowLeft' => -1,
    _ => 0,
  };
  if (step == 0 || !key.plain) return false;
  final List<PageNode> peers = [
    for (final PageNode other in host.look.nodes)
      if (other.tag.type == 'radio' &&
          other.tag.name == node.tag.name &&
          other.takesFocus)
        other,
  ];
  final PageNode next = peers[(peers.indexOf(node) + step) % peers.length];
  host.focus.give(next, shows: true);
  host.pointer.click(next, byKey: true);
  return true;
}

Widget drawSlider(SliderTrack w, BuildContext context) {
  final ArcaneSlider s = w.slider;
  final ArcaneFieldScope? scope = ArcaneFieldScope.forControl(context, w);
  final String? id = s.id ?? scope?.controlId;
  final String label = s.ariaLabel ?? scope?.label?.text ?? s.name;
  final bool off =
      scope?.disabled == true ||
      s.disabled ||
      (s.isRange ? s.onRangeChanged == null : s.onChanged == null);

  PageTag thumb(
    double value, {
    required String name,
    required String? id,
    required String? text,
    required ValueChanged<double> change,
  }) {
    // A slider without steps moves by a hundredth in a browser.
    final double step = s.step ?? (s.max - s.min) / 100;
    void go(double next) {
      final double inside = next.clamp(s.min, s.max);
      if (inside != value) change(inside);
    }

    return PageTag(
      'input',
      type: 'range',
      id: id,
      disabled: off,
      semantics: BoxSemantics(
        label: name,
        labelledBy: s.isRange ? null : scope?.groupLabelId,
        describedBy: scope?.describedBy,
        invalid: scope?.invalid ?? false,
        range: BoxRange(
          value,
          min: s.min,
          max: s.max,
          text: text ?? s.format(value),
        ),
      ),
      onText: (text) => go(double.parse(text)),
      onKey: (key, _) {
        if (!key.plain) return false;
        final double? next = switch (key.name) {
          'ArrowRight' || 'ArrowUp' => value + step,
          'ArrowLeft' || 'ArrowDown' => value - step,
          'PageUp' => value + step * 10,
          'PageDown' => value - step * 10,
          'Home' => s.min,
          'End' => s.max,
          _ => null,
        };
        if (next == null) return false;
        go(next);
        return true;
      },
    );
  }

  if (!s.isRange) {
    return thumb(
      s.effectiveValue,
      name: label,
      id: id,
      text: s.ariaValueText,
      change: s.change,
    );
  }
  return PageTag(
    'div',
    role: 'group',
    semantics: BoxSemantics(
      label: scope?.groupLabelId == null ? label : null,
      labelledBy: scope?.groupLabelId,
    ),
    children: [
      thumb(
        s.effectiveMin,
        name: '$label minimum',
        id: id == null ? null : '$id-min',
        text: null,
        change: (next) => s.changeRange(next, s.effectiveMax),
      ),
      thumb(
        s.effectiveMax,
        name: '$label maximum',
        id: id == null ? null : '$id-max',
        text: null,
        change: (next) => s.changeRange(s.effectiveMin, next),
      ),
    ],
  );
}

Widget drawDate(DatePicker w, BuildContext context, PageHost host) {
  final ArcaneFieldScope? scope = ArcaneFieldScope.forControl(context, w);
  String two(int part) => '$part'.padLeft(2, '0');
  return WithId(host, (context, fallback) {
    final FieldLinks links = FieldLinks(scope, fallback);
    return links.around(
      w.label,
      PageTag(
        'input',
        type: 'date',
        id: links.id,
        text: '${w.value.year}-${two(w.value.month)}-${two(w.value.day)}',
        disabled: links.disabled,
        semantics: BoxSemantics(
          describedBy: links.describedBy,
          invalid: links.invalid,
        ),
        onText: (text) {
          if (DateTime.tryParse(text) case final DateTime date?) {
            w.onChanged(date);
          }
        },
      ),
    );
  });
}

Widget drawOtp(OtpSlots w, BuildContext context, PageHost host) {
  final ArcaneOtpInput config = w.config;
  final ArcaneFieldScope? scope = ArcaneFieldScope.forControl(context, w);
  return WithId(host, (context, fallback) {
    final FieldLinks links = FieldLinks(scope, fallback, error: config.error);
    final PageRef group = PageRef();
    PageNode? slot(int index) => group.node?.marked(index);
    return links.around(
      config.label,
      PageTag(
        'div',
        role: 'group',
        ref: group,
        semantics: BoxSemantics(
          label: config.label ?? scope?.label?.text ?? 'Verification code',
        ),
        children: [
          for (final (int index, String value) in w.values.indexed)
            PageTag(
              'input',
              mark: index,
              id: index == 0 ? links.id : '${links.id}-$index',
              type: config.obscure ? 'password' : 'text',
              text: value,
              rewrites: true,
              disabled: config.disabled || links.disabled,
              semantics: BoxSemantics(
                label: w.name(index, scope?.label?.text),
                describedBy: links.describedBy,
                invalid: links.invalid,
              ),
              onText: (text) {
                final OtpEdit? edit = w.edit(index, text);
                if (edit == null) return slot(index)?.write(value);
                slot(index)?.write(edit.value);
                final int? to = edit.focus;
                if (to == null) return;
                if (slot(to) case final PageNode next?) host.focus.giveTo(next);
              },
              onKey: (key, node) {
                final int? next = switch (key.name) {
                  'ArrowLeft' => index - 1,
                  'ArrowRight' => index + 1,
                  'Home' => 0,
                  'End' => w.values.length - 1,
                  'Backspace' when node.text.isEmpty => index - 1,
                  _ => null,
                };
                if (next == null || !key.plain) return false;
                if (slot(next) case final PageNode other?) {
                  host.focus.giveTo(other);
                }
                return true;
              },
            ),
        ],
      ),
    );
  });
}

Widget drawFieldLabel(ArcaneFieldLabel w, BuildContext context) {
  final ArcaneFieldScope? scope = ArcaneFieldScope.maybeOf(context);
  final String? group = w.forId == null ? scope?.groupLabelId : null;
  final Widget words = w.child ?? PageTag.text(w.text!);
  final PageTag label = PageTag(
    group == null ? 'label' : 'span',
    id: group,
    labelFor: group == null ? w.forId ?? scope?.controlId : null,
    children: [
      words,
      if (w.required) const PageTag.decoration(children: [PageTag.text('*')]),
    ],
  );
  return w.trailing.isEmpty
      ? label
      : PageTag('div', children: [label, ...w.trailing]);
}

Widget drawFieldNote(ArcaneFieldDescription w, BuildContext context) => PageTag(
  'div',
  id: ArcaneFieldScope.maybeOf(context)?.idOf(w) ?? w.id,
  children: [w.child ?? PageTag.text(w.text!)],
);

Widget drawFieldError(ArcaneFieldError w, BuildContext context) {
  if (!w.hasContent) return const PageTag('div');
  final List<String> messages = w.messages;
  return PageTag(
    'div',
    id: ArcaneFieldScope.maybeOf(context)?.idOf(w) ?? w.id,
    role: 'alert',
    children: [
      if (w.child case final Widget child?)
        child
      else if (messages.length == 1)
        PageTag.text(messages.single)
      else
        PageTag(
          'ul',
          children: [
            for (final String message in messages) wordsOf(message, tag: 'li'),
          ],
        ),
    ],
  );
}

Widget drawFieldLayout(FieldLayout w, BuildContext context) {
  final ArcaneFieldScope? scope = ArcaneFieldScope.maybeOf(context);
  final bool grouped = scope?.grouped ?? false;
  return PageTag(
    grouped ? 'fieldset' : 'div',
    role: 'group',
    disabled: grouped && scope!.disabled,
    children: [?w.label, w.content],
  );
}
