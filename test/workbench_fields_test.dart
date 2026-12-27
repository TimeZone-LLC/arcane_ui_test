import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

final ArcaneTheme _theme = workbenchTheme(
  'Fields',
  WorkAccent.sky,
).preferences(dark: true);

/// A text with a list of fruits under it.
class _Fruit extends StatefulWidget {
  const _Fruit();
  @override
  State<_Fruit> createState() => _FruitState();
}

class _FruitState extends State<_Fruit> {
  static const List<String> _all = ['Apple', 'Apricot', 'Banana'];
  String _text = '';

  @override
  Widget build(BuildContext context) => WorkSuggest<String>(
    label: 'Fruits',
    word: _text,
    matches: [
      for (final String fruit in _all)
        if (fruit.toLowerCase().startsWith(_text.toLowerCase()))
          WorkMatch(fruit, fruit),
    ],
    onChosen: (fruit) => setState(() => _text = fruit),
    builder: (onKey, semantics) => WorkText(
      label: 'Fruit',
      value: _text,
      onChanged: (text) => setState(() => _text = text),
      onKey: onKey,
      semantics: semantics,
    ),
  );
}

void main() {
  late PageDriver page;
  void open(Widget child, {bool hovers = true}) {
    page = PageDriver(
      WorkPage(theme: _theme, child: child),
      hovers: hovers,
    );
    addTearDown(page.dispose);
  }

  PageFind field() => page.field('Fruit');

  group('a list of matches', () {
    setUp(
      () => open(
        StyledBox(
          children: [
            const _Fruit(),
            Button(label: 'Next', onPressed: () {}),
          ],
        ),
      ),
    );

    test('should let the Tab key pass until the reader types', () {
      page.press('Tab');
      expect(page.focused.name, 'Fruit');
      expect(page.option().count, 3);
      page.press('Tab');
      expect(page.focused.name, 'Next');
      expect(field().value, isEmpty);
    });

    test('should take the first match of what was typed', () {
      field().type('ap');
      page.press('Tab');
      expect(field().value, 'Apple');
      expect(field().isFocused, isTrue);
    });

    test('should take the one that the arrows lead to', () {
      field().focus();
      page.press('ArrowDown');
      page.press('ArrowDown');
      page.press('Enter');
      expect(field().value, 'Apricot');
    });

    test('should forget what was typed once the focus has gone', () {
      field().type('b');
      page.press('Escape');
      page.press('Tab');
      expect(page.focused.name, 'Next');
      page.press('Shift+Tab');
      page.press('Tab');
      expect(page.focused.name, 'Next');
      expect(field().value, 'b');
    });
  });

  test('should read a setting whose control has no id', () {
    open(
      WorkProperty(
        label: 'Chance',
        problem: 'At most 1',
        control: WorkNumber(value: 2, onChanged: (_) {}),
      ),
    );
    final PageFind number = page.field('Chance');
    expect(number.description, 'At most 1');
    open(
      WorkProperty(
        label: 'Text',
        control: TextInput(value: 'Welcome', onChanged: (_) {}),
      ),
    );
    page.role('group', 'Text').mustExist();
  });

  test('should mark the input that a wrong setting names', () {
    open(
      WorkProperty(
        label: 'Reach',
        controlId: 'reach',
        problem: 'At most 9',
        control: StyledBox(
          children: [
            TextInput(id: 'reach', value: '12', onChanged: (_) {}),
            ToggleSwitch(value: true, label: 'Rounds', onChanged: (_) {}),
          ],
        ),
      ),
    );
    final PageFind reach = page.field('Reach');
    expect(reach.semantics.invalid, isTrue);
    expect(reach.description, 'At most 9');
    expect(page.role('switch', 'Rounds').semantics.invalid, isFalse);
  });

  test('should stop the Tab key once at a choice of icons', () {
    open(
      StyledBox(
        children: [
          WorkChoice<String>(
            label: 'Side',
            value: 'right',
            iconsOnly: true,
            options: const [
              WorkOption('left', 'Left', icon: ArcaneIcon.textAlignStart),
              WorkOption('right', 'Right', icon: ArcaneIcon.textAlignEnd),
              WorkOption('full', 'Full', icon: ArcaneIcon.textAlignJustify),
            ],
            onChanged: (_) {},
          ),
          Button(label: 'Next', onPressed: () {}),
        ],
      ),
    );
    page.press('Tab');
    expect(page.focused.name, 'Right');
    page.press('Tab');
    expect(page.focused.name, 'Next');
  });

  test('should read the unit of a number, also of an empty one', () {
    open(
      StyledBox(
        children: [
          WorkNumber(label: 'Gap', value: null, unit: 'px', onChanged: (_) {}),
          WorkNumber(
            label: 'Size',
            value: 4,
            min: 0,
            unit: 'px',
            onChanged: (_) {},
          ),
        ],
      ),
    );
    expect(page.field('Gap').description, 'px');
    expect(page.field('Size').description, isEmpty);
    expect(page.field('Size').value, isNotEmpty);
    page.mustBeSound();
  });

  test('should give the focus back when a popover closes itself', () {
    open(
      WorkPopover(
        label: 'Grid',
        trigger: IconButton(icon: ArcaneIcon.plus(), tooltip: 'Grid settings'),
        builder: (close) => Button(label: 'Done', onPressed: close),
      ),
    );
    page.button('Grid settings').tap();
    page.button('Done').tap();
    page.dialog().mustBeGone();
    expect(page.focused.name, 'Grid settings');
  });

  test('should keep the focus in a search that was cleared', () {
    String text = 'a';
    late void Function(void Function()) set;
    open(
      _Live((change) {
        set = change;
        return WorkSearch(
          label: 'Search fruits',
          value: text,
          onChanged: (next) => set(() => text = next),
        );
      }),
    );
    page.button('Clear').tap();
    expect(page.focused.name, 'Search fruits');
    expect(page.focused.value, isEmpty);
  });

  test('should paste three numbers into three fields', () {
    List<double?> place = [1, 2, 3];
    page = PageDriver(
      Builder(
        builder: (_) => WorkPage(
          theme: _theme,
          child: StyledBox(
            children: [
              for (final (int i, String letter) in ['X', 'Y', 'Z'].indexed)
                WorkNumber(
                  label: letter,
                  letter: letter,
                  value: place[i],
                  onChanged: (value) => place[i] = value,
                  onPaste: (text) {
                    final List<String> words = text.split(' ');
                    if (words.length != 3) return false;
                    place = words.map(WorkNumber.read).toList();
                    return true;
                  },
                ),
            ],
          ),
        ),
      ),
    );
    addTearDown(page.dispose);
    page.field('Y').paste('12 64.5 -8');
    expect(place, [12, 64.5, -8]);
    page.field('Y')
      ..edit('')
      ..paste('7');
    expect(place, [12, 7, -8]);
  });

  test('should say why an option is off', () {
    int value = 0;
    open(
      WorkChoice<int>(
        label: 'Mode',
        value: value,
        options: const [
          WorkOption(0, 'Off'),
          WorkOption(1, 'On', disabledBecause: 'Needs Folia'),
          WorkOption(2, 'Auto'),
        ],
        onChanged: (next) => value = next,
      ),
    );
    final PageFind on = page.role('radio', 'On');
    expect(on.isDisabled, isTrue);
    expect(on.tap, throwsA(anything));
    expect(value, 0);
    on.hover();
    page.pump(const Duration(seconds: 1));
    expect(page.screen, contains('Needs Folia'));
  });

  test('should rename a group with F2', () {
    String? name;
    open(
      WorkGroup(
        id: 'group',
        label: 'Flight',
        open: false,
        onToggle: (_) {},
        onRename: (next) => name = next,
        builder: () => const TextRun('inside'),
      ),
    );
    page.byId('group').focus();
    page.press('F2');
    page.field('Name').edit('Fall');
    page.press('Enter');
    expect(name, 'Fall');
    expect(page.byId('group').isFocused, isTrue);
  });
}

class _Live extends StatefulWidget {
  final Widget Function(void Function(void Function()) change) build;
  const _Live(this.build);
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  @override
  Widget build(BuildContext context) => widget.build(setState);
}
