import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

const Duration _second = Duration(seconds: 1);

/// Holds the value of one control for a test.
class _Live<T> extends StatefulWidget {
  final T initial;
  final List<T> log;
  final Widget Function(T value, ValueChanged<T> change) control;
  const _Live(this.initial, this.log, this.control);
  @override
  State<_Live<T>> createState() => _LiveState<T>();
}

class _LiveState<T> extends State<_Live<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) => widget.control(_value, (next) {
    widget.log.add(next);
    setState(() => _value = next);
  });
}

const List<ArcaneSelectOption> _fruits = [
  ArcaneSelectOption(value: 'a', label: 'Apple'),
  ArcaneSelectOption(value: 'b', label: 'Banana'),
  ArcaneSelectOption(value: 'c', label: 'Cherry', disabled: true),
  ArcaneSelectOption(value: 'd', label: 'Date'),
];

/// The Studio family of the kit, and one with a look of its own for each part.
const Map<String, ArcaneTheme> _themes = {
  'studio': ArcaneTheme.studio,
  'shadcn': ArcaneTheme.shadcn,
};

void main() {
  for (final MapEntry<String, ArcaneTheme> theme in _themes.entries) {
    group('In ${theme.key}', () => _controls(theme.value));
  }
}

void _controls(ArcaneTheme theme) {
  PageDriver open(Widget child, {double width = 1280, bool hovers = true}) {
    final PageDriver page = PageDriver(
      Theme(data: theme, child: child),
      width: width,
      hovers: hovers,
    );
    addTearDown(() {
      page.dispose();
      expect(page.waitingTimers, 0);
    });
    return page;
  }

  test('should type into fields', () {
    final List<String> log = [];
    final PageDriver page = open(
      Column(
        children: [
          TextInput(
            label: 'Name',
            helperText: 'As on the card',
            error: 'Too short',
            onChanged: log.add,
            onSubmitted: (name) => log.add('sent $name'),
          ),
          TextArea(label: 'Notes', onChanged: log.add),
          const TextInput(label: 'Locked', value: 'fixed', readOnly: true),
          const Search(label: 'Find'),
        ],
      ),
    );
    final PageFind name = page.field('Name')..type('Al');
    page.press('Enter');
    expect(log, ['A', 'Al', 'sent Al']);
    expect(name.description, 'As on the card Too short');
    expect(name.semantics.invalid, isTrue);
    final PageFind notes = page.field('Notes')..type('a\nb');
    expect(notes.value, 'a\nb');
    expect(() => page.field('Locked').type('x'), throwsA(isA<PageFailure>()));
    page.field('Find').mustExist();
  });

  test('should turn a switch, a checkbox and a radio button', () {
    final List<Object> log = [];
    final PageDriver page = open(
      Column(
        children: [
          _Live<bool>(
            false,
            [],
            (value, change) => ToggleSwitch(
              value: value,
              label: 'Glow',
              onChanged: (next) {
                log.add(next);
                change(next);
              },
            ),
          ),
          _Live<bool>(
            false,
            [],
            (value, change) => Checkbox(
              value: value,
              label: 'Shared',
              description: 'For everybody',
              onChanged: change,
            ),
          ),
          _Live<String>(
            'left',
            [],
            (value, change) => ArcaneRadioGroup<String>(
              label: 'Side',
              value: value,
              onChanged: change,
              options: const [
                RadioOption(value: 'left', label: 'Left'),
                RadioOption(value: 'right', label: 'Right'),
              ],
            ),
          ),
        ],
      ),
    );
    // The words of a label hand the tap to their control.
    page.text('Glow').tap();
    page.field('Glow').press('Space');
    expect(log, [true, false]);

    page.role('checkbox', 'Shared').tap();
    expect(page.field('Shared').isChecked, isTrue);

    final PageFind side = page.role('radiogroup', 'Side');
    side.choose('Right');
    expect(side.role('radio', 'Right').isChecked, isTrue);
    page.press('ArrowDown');
    expect(page.focused.name, 'Left');
    expect(side.role('radio', 'Left').isChecked, isTrue);
  });

  test('should move a slider', () {
    final List<double> log = [];
    final PageDriver page = open(
      _Live<double>(
        20,
        log,
        (value, change) => ArcaneSlider(
          label: 'Volume',
          value: value,
          min: 0,
          max: 100,
          step: 5,
          onChanged: change,
        ),
      ),
    );
    final PageFind volume = page.role('slider', 'Volume')
      ..press('ArrowRight')
      ..press('End')
      ..press('ArrowRight')
      ..edit('40');
    expect(log, [25, 100, 40]);
    expect(volume.semantics.range!.value, 40);
  });

  test('should choose in a select', () {
    final List<String?> log = [];
    final PageDriver page = open(
      _Live<String?>(
        'a',
        log,
        (value, change) => ArcaneSelect(
          label: 'Fruit',
          options: _fruits,
          value: value,
          onChanged: change,
        ),
      ),
    );
    final PageFind fruit = page.field('Fruit');
    expect(fruit.value, 'Apple');
    fruit.tap();
    expect(fruit.isExpanded, isTrue);
    expect(page.focused.name, 'Apple');
    expect(page.option('Cherry').isDisabled, isTrue);
    page
      ..press('ArrowDown')
      ..press('ArrowDown')
      ..press('Enter');
    expect(fruit.value, 'Date');
    expect(fruit.isFocused, isTrue);

    fruit.choose('Banana');
    expect(fruit.value, 'Banana');
    fruit.press('ArrowDown');
    page.press('Escape');
    page.option().mustBeGone();
    expect(log, ['d', 'b']);
  });

  test('should search in a combobox', () {
    final List<String?> log = [];
    final PageDriver page = open(
      _Live<String?>(
        null,
        log,
        (value, change) => ArcaneCombobox(
          label: 'Fruit',
          options: const [
            ComboboxOption(value: 'a', label: 'Apple'),
            ComboboxOption(value: 'b', label: 'Banana'),
            ComboboxOption(value: 'd', label: 'Date'),
          ],
          value: value,
          onChanged: change,
        ),
      ),
    );
    final PageFind field = page.button(RegExp('Fruit')).first..tap();
    page.type('an');
    expect(page.option().count, 1);
    page.press('Enter');
    page.pump(_second);
    expect(log, ['b']);
    expect(field.name, contains('Banana'));
    field.choose('Date');
    expect(log.last, 'd');
  });

  test('should go through a menu and into its submenu', () {
    final List<String> log = [];
    Widget menu() => ArcaneDropdownMenu(
      trigger: const Button(label: 'File'),
      items: [
        MenuItemAction(
          label: 'New',
          shortcut: 'Ctrl N',
          onSelect: () => log.add('new'),
        ),
        const MenuItemSeparator(),
        MenuItemSubmenu(
          label: 'Export',
          children: [
            MenuItemAction(label: 'As text', onSelect: () => log.add('text')),
            MenuItemAction(label: 'As JSON', onSelect: () => log.add('json')),
          ],
        ),
        MenuItemCheckbox(
          label: 'Wrap lines',
          checked: true,
          onChanged: (wraps) => log.add('$wraps'),
        ),
      ],
    );
    final PageDriver page = open(menu());
    final PageFind file = page.button('File');
    file.press('ArrowDown');
    expect(page.focused.name, 'New');
    page
      ..press('e')
      ..press('ArrowRight');
    expect(page.focused.name, 'As text');
    page
      ..press('ArrowDown')
      ..press('Enter');
    expect(log, ['json']);
    page.menuItem().mustBeGone();
    expect(file.isFocused, isTrue);

    file.tap();
    page.menuItem('Export').hover();
    page.menuItem('As text').mustBeGone();
    page.pump(const Duration(milliseconds: 200));
    page.menuItem('As text').tap();
    file.choose('Wrap lines');
    expect(log, ['json', 'text', 'false']);
    file.tap();
    page.tapBeside();
    page.menuItem().mustBeGone();

    // A narrow page has one level at a time.
    final PageDriver phone = open(menu(), width: 390, hovers: false);
    phone.button('File').tap();
    phone.menuItem('Export').tap();
    phone.menuItem('New').mustBeGone();
    phone.menuItem(RegExp('^Back to')).tap();
    phone.menuItem('New').tap();
    expect(log.last, 'new');
  });

  test('should keep the reader in a dialog', () {
    final List<bool> log = [];
    final PageDriver page = open(
      _Live<bool>(
        false,
        log,
        (open, change) => Column(
          children: [
            Button(label: 'Ask', onPressed: () => change(true)),
            ArcaneDialog(
              title: 'Rename',
              isOpen: open,
              onClose: () => change(false),
              actions: [Button(label: 'Done', onPressed: () => change(false))],
              child: const TextInput(label: 'New name'),
            ),
          ],
        ),
      ),
    );
    final PageFind ask = page.button('Ask')..tap();
    page.pump(_second);
    final PageFind dialog = page.dialog('Rename');
    expect(dialog.field('New name').isFocused, isTrue);
    expect(
      ask.tap,
      throwsA(
        isA<PageFailure>().having(
          (failure) => failure.message,
          'message',
          contains('behind a dialog'),
        ),
      ),
    );
    page.press('Escape');
    page.pump(_second);
    dialog.mustBeGone();
    expect(ask.isFocused, isTrue);

    ask.tap();
    dialog.button('Done').tap();
    page.pump(_second);
    ask.tap();
    page
      ..pump(_second)
      ..tapBeside()
      ..pump(_second);
    dialog.mustBeGone();
    expect(log, [true, false, true, false, true, false]);
  });

  test('should switch tabs by tap and by key', () {
    final PageDriver page = open(
      const ArcaneTabs(
        label: 'Views',
        tabs: [
          ArcaneTabItem(label: 'Edit', content: Text('Editor')),
          ArcaneTabItem(label: 'Off', disabled: true, content: Text('Never')),
          ArcaneTabItem(label: 'Preview', content: Text('Picture')),
        ],
      ),
    );
    page.tab('Edit').press('ArrowRight');
    expect(page.tab('Preview').isSelected, isTrue);
    expect(page.role('tabpanel').name, 'Preview');
    page.role('tabpanel').text('Picture').mustExist();
    page.press('Tab');
    expect(page.focused.roleName, 'tabpanel');
    page.tab('Edit').tap();
    page.text('Editor').mustExist();
  });

  test('should show a hint for the mouse and for the keyboard', () {
    final PageDriver page = open(
      Column(
        children: [
          IconButton(
            icon: ArcaneIcon.plus(),
            tooltip: 'Add a row',
            onPressed: () {},
          ),
          ArcaneTooltip(
            text: 'Goes to everybody',
            child: Button(label: 'Send', onPressed: () {}),
          ),
          ArcanePopover(
            content: Button(label: 'Copy the link', onPressed: () {}),
            trigger: const Button(label: 'Share'),
          ),
        ],
      ),
    );
    page.button('Add a row').mustExist();
    final PageFind send = page.button('Send');
    expect(send.description, 'Goes to everybody');
    page.role('tooltip').mustBeGone();
    send.hover();
    page.pump(_second);
    page.role('tooltip', 'Goes to everybody').mustExist();
    page
      ..leave()
      ..pump(_second);
    page.role('tooltip').mustBeGone();
    while (!page.focused.exists || page.focused.name != 'Send') {
      page.press('Tab');
    }
    page.pump(_second);
    page.role('tooltip').mustExist();
    page.press('Escape');
    page.role('tooltip').mustBeGone();

    final PageFind share = page.button('Share')..tap();
    page.pump(_second);
    page.dialog('Share').button('Copy the link').mustExist();
    page
      ..press('Escape')
      ..pump(_second);
    page.button('Copy the link').mustBeGone();
    expect(share.isFocused, isTrue);
  });

  test('should show the hint of a trigger until its popup is open', () {
    final PageDriver page = open(
      Column(
        children: [
          ArcanePopover(
            content: Button(label: 'Copy the link', onPressed: () {}),
            trigger: const Button(label: 'Share', tooltip: 'Send it on'),
          ),
          ArcaneHoverCard.hovercard(
            content: const Text('Three pages'),
            trigger: IconButton(
              icon: ArcaneIcon.plus(),
              tooltip: 'Pages',
              onPressed: () {},
            ),
          ),
        ],
      ),
    );
    final PageFind share = page.button('Share');
    expect(share.description, 'Send it on');
    share.hover();
    page.role('tooltip', 'Send it on').mustExist();
    share.tap();
    page
      ..role('tooltip').mustBeGone()
      ..button('Copy the link').mustExist();
    expect(share.isExpanded, isTrue);
    page.press('Escape');
    page.role('tooltip').mustBeGone();
    expect(share.isExpanded, isFalse);
    page.leave();
    share.hover();
    page.role('tooltip', 'Send it on').mustExist();

    page.button('Pages').hover();
    page.role('tooltip', 'Pages').mustExist();
    page.pump(_second);
    page.role('tooltip', 'Pages').mustBeGone();
    page.role('tooltip', 'Three pages').mustExist();
  });

  test('should show a toast for its time and act on it', () {
    final List<String> log = [];
    final ToastManager toasts = ToastManager();
    addTearDown(toasts.dispose);
    final PageDriver page = open(ArcaneSonner(manager: toasts));
    page.run(
      () => toasts.success(
        'Saved',
        action: ToastAction(label: 'Undo', onPressed: () => log.add('undo')),
      ),
    );
    page.pump(const Duration(milliseconds: 400));
    page.text('Saved').mustExist();
    page.button('Undo').tap();
    expect(log, ['undo']);
    page.run(() => toasts.info('Later'));
    page.pump(const Duration(seconds: 30));
    page.text('Later').mustBeGone();
  });

  test('should open what is folded', () {
    final PageDriver page = open(
      const ArcaneDisclosureGroup(
        items: [
          ArcaneDisclosureItem(summary: Text('More'), content: Text('Inside')),
        ],
      ),
    );
    final PageFind more = page.button('More');
    expect(more.isExpanded, isFalse);
    page.text('Inside').mustBeGone();
    more.tap();
    page.pump(_second);
    expect(more.isExpanded, isTrue);
    page.text('Inside').mustExist();
  });

  test('should run the shared menu probes', () {
    final List<String> events = [];
    final PageDriver page = open(menuFormProbe(events));
    page.button('Save record').tap();
    page.button('Reset record').tap();
    expect(events, ['submit', 'press', 'reset']);
    page.button('Save record').secondaryTap();
    page.menuItem('Inspect').tap();
    page.button('Options').tap();
    page.menuItem('Inspect').tap();
    expect(events.skip(3), ['inspect', 'inspect']);
  });
}
