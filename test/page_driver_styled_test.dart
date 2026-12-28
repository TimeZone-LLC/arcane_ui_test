import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

/// Builds what [builder] makes of the state that its test keeps.
class _Live extends StatefulWidget {
  final Widget Function(void Function(VoidCallback change) set) builder;
  const _Live(this.builder);
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  @override
  Widget build(BuildContext context) => widget.builder(setState);
}

void main() {
  final List<String> notes = <String>[];
  setUp(notes.clear);

  PageDriver open(
    List<Widget> Function(void Function(VoidCallback change) set) builder, {
    KeyHandler? onKey,
  }) {
    final PageDriver page = PageDriver(
      _Live(
        (void Function(VoidCallback change) set) => StyledPage(
          style: const BoxStyle(),
          onKey: onKey,
          child: StyledBox(children: builder(set)),
        ),
      ),
    );
    addTearDown(page.dispose);
    return page;
  }

  group('A field with several lines', () {
    PageDriver openNote({int? maxLength}) => open(
      (_) => <Widget>[
        StyledField(
          id: 'note',
          lines: 3,
          maxLength: maxLength,
          semantics: const BoxSemantics(label: 'Note'),
          onChanged: notes.add,
          onSubmitted: (String text) => notes.add('sent $text'),
        ),
      ],
    );

    test('should begin a new line with Enter and send nothing', () {
      final PageDriver page = openNote();
      final PageFind note = page.field('Note');
      note
        ..type('a')
        ..press('Enter')
        ..type('b');
      expect(note.value, 'a\nb');
      expect(notes, <String>['a', 'a\n', 'a\nb']);
      note
        ..press('ArrowUp')
        ..press('Home');
      page.press('x');
      expect(note.value, 'xa\nb');
    });

    test('should take no more letters than it may have', () {
      final PageFind note = openNote(maxLength: 4).field('Note');
      note.type('abcde');
      expect(note.value, 'abcd');
      expect(notes, hasLength(4));
      note.paste('xy');
      expect(note.value, 'abcd');
      note.edit('longer');
      expect(note.value, 'long');
    });
  });

  group('A field that code gives the focus', () {
    PageDriver openSearch({required bool selects}) => open(
      (_) => <Widget>[
        Builder(
          builder: (BuildContext context) => StyledBox(
            tag: BoxTag.button,
            onTap: () =>
                PageWindow.of(context).focus('search', selects: selects),
            children: const <Widget>[TextRun('Search')],
          ),
        ),
        const StyledField(
          id: 'search',
          value: 'iris',
          semantics: BoxSemantics(label: 'Words'),
        ),
      ],
    );

    for (final (bool selects, String text) in const <(bool, String)>[
      (true, 's'),
      (false, 'iriss'),
    ]) {
      test('should ${selects ? '' : 'not '}have its text selected', () {
        final PageDriver page = openSearch(selects: selects);
        page.button('Search').tap();
        expect(page.focused.name, 'Words');
        page.press('s');
        expect(page.field('Words').value, text);
      });
    }
  });

  group('A dialog', () {
    PageDriver openShop({KeyHandler? onKey}) {
      bool isOpen = false, asks = false;
      return open(
        onKey: onKey,
        (void Function(VoidCallback change) set) => <Widget>[
          StyledBox(
            tag: BoxTag.button,
            onTap: () => set(() => isOpen = true),
            children: const <Widget>[TextRun('Buy')],
          ),
          if (isOpen)
            StyledBox(
              tag: BoxTag.dialog,
              semantics: const BoxSemantics(label: 'Order'),
              onDismiss: () => set(() => isOpen = false),
              children: <Widget>[
                StyledBox(
                  tag: BoxTag.button,
                  onTap: () => set(() => asks = true),
                  children: const <Widget>[TextRun('Cancel')],
                ),
                if (asks)
                  StyledBox(
                    tag: BoxTag.dialog,
                    semantics: const BoxSemantics(label: 'Sure?'),
                    onDismiss: () => set(() => asks = false),
                    children: const <Widget>[TextRun('Leaves the order')],
                  ),
              ],
            ),
        ],
      );
    }

    test('should keep the reader from the page and give the focus back', () {
      final PageDriver page = openShop();
      page.button('Buy').tap();
      page.dialog('Order').mustExist();
      page.button('Buy').mustBeGone();
      expect(page.focused.name, 'Cancel');
      page.press('Tab');
      page.press('Tab');
      expect(page.button('Cancel').isFocused, isTrue);

      page.press('Escape');
      page.dialog().mustBeGone();
      expect(page.focused.name, 'Buy');
    });

    test('should close the one on top first', () {
      final PageDriver page = openShop();
      page.button('Buy').tap();
      page.button('Cancel').tap();
      page.dialog('Sure?').mustExist();
      page.button('Cancel').mustBeGone();
      expect(page.dialog('Sure?').isFocused, isTrue);

      page.press('Escape');
      expect(page.dialog().name, 'Order');
      expect(page.focused.name, 'Cancel');
    });

    test('should leave an Escape to a page that uses it', () {
      final PageDriver page = openShop(
        onKey: (KeyPress press) => press.key == BoxKey.escape,
      );
      page.button('Buy').tap();
      page.press('Escape');
      page.dialog('Order').mustExist();
    });

    test('should be an open box for its styles', () {
      const BoxStyle opened = BoxStyle(
        display: BoxDisplay.none,
        on: <BoxOn>[
          BoxOn(
            BoxWhen.around('sheet', BoxState.open),
            BoxStyle(display: BoxDisplay.block),
          ),
        ],
      );
      final PageDriver page = open(
        (_) => const <Widget>[
          StyledBox(
            tag: BoxTag.dialog,
            groups: <String>['sheet'],
            children: <Widget>[
              StyledBox(
                tag: BoxTag.button,
                styles: <BoxStyle>[opened],
                children: <Widget>[TextRun('Pay')],
              ),
            ],
          ),
        ],
      );
      page.button('Pay').mustExist();
    });

    test('should come up in place of a box without the tag', () {
      Widget build(BoxTag tag) => StyledPage(
        style: const BoxStyle(),
        child: StyledBox(
          children: <Widget>[
            const TextRun('Behind'),
            StyledBox(tag: tag, children: const <Widget>[TextRun('Words')]),
          ],
        ),
      );
      final PageDriver page = PageDriver(build(BoxTag.div));
      addTearDown(page.dispose);
      expect(page.outline, contains('Behind'));
      page.show(build(BoxTag.dialog));
      expect(page.outline, isNot(contains('Behind')));
      page.show(build(BoxTag.div));
      expect(page.outline, contains('Behind'));
    });
  });

  group('A select of the platform', () {
    PageDriver openSelect({bool disabled = false}) {
      String? choice;
      return open(
        (void Function(VoidCallback change) set) => <Widget>[
          const StyledBox(
            tag: BoxTag.label,
            labelFor: 'speech',
            children: <Widget>[TextRun('Language')],
          ),
          StyledSelect(
            id: 'speech',
            value: choice,
            placeholder: 'Choose',
            disabled: disabled,
            items: const <SelectItem>[
              SelectItem('dart', text: 'Dart'),
              SelectItem('java', text: 'Java', disabled: true),
              SelectItem('kotlin', text: 'Kotlin'),
              SelectItem('rust', text: 'Rust'),
            ],
            onChanged: (String value) {
              notes.add(value);
              set(() => choice = value);
            },
            onFocus: (bool inside) => notes.add(inside ? 'in' : 'out'),
          ),
        ],
      );
    }

    test('should show and change what is chosen', () {
      final PageDriver page = openSelect();
      final PageFind select = page.field('Language');
      expect((select.roleName, select.value), ('combobox', 'Choose'));
      page.option().mustBeGone();
      select.choose('Kotlin');
      expect(select.value, 'Kotlin');
      page.option().mustBeGone();
      select.choose('Kotlin');
      expect(notes, <String>['in', 'kotlin']);
    });

    test('should open its list and follow the keys', () {
      final PageDriver page = openSelect();
      final PageFind select = page.field('Language');
      select.press('Space');
      expect(select.isExpanded, isTrue);
      expect(page.option().count, 4);
      expect(page.option('Java').isDisabled, isTrue);
      select
        ..press('ArrowDown')
        ..press('Enter');
      expect(select.value, 'Kotlin');
      expect(select.isExpanded, isFalse);

      select
        ..press('ArrowDown')
        ..press('Home')
        ..press('Escape');
      expect(select.value, 'Kotlin');
      expect(select.isFocused, isTrue);
      select.press('r');
      expect(select.value, 'Rust');
    });

    test('should close its list for a press somewhere else', () {
      final PageDriver page = openSelect();
      page.field('Language').tap();
      expect(page.option().count, 4);
      page.tapBeside();
      page.option().mustBeGone();
      expect(notes, <String>['in', 'out']);
    });

    test('should take the focus from its label without opening', () {
      final PageDriver page = openSelect();
      page.text('Language').tap();
      expect(page.field('Language').isFocused, isTrue);
      page.option().mustBeGone();
    });

    test('should show what the app says and nothing it does not know', () {
      final PageDriver page = open(
        (_) => <Widget>[
          for (final String value in const <String>['a', 'z'])
            StyledSelect(
              value: value,
              items: const <SelectItem>[SelectItem('a'), SelectItem('b')],
              semantics: BoxSemantics(label: 'List $value'),
              onChanged: notes.add,
            ),
        ],
      );
      page.field('List a').choose('b');
      expect(notes, <String>['b']);
      expect(page.field('List a').value, 'a');
      expect(page.field('List z').value, '');
    });

    test('should not open while it is disabled', () {
      final PageDriver page = openSelect(disabled: true);
      expect(page.field('Language').isDisabled, isTrue);
      expect(page.field('Language').tap, throwsA(isA<PageFailure>()));
    });
  });

  test('should ask a box that only measures its height for its width', () {
    const BoxStyle roomy = BoxStyle(
      on: <BoxOn>[
        BoxOn(
          BoxWhen.boxAtMost(Length.px(300)),
          BoxStyle(display: BoxDisplay.none),
        ),
      ],
    );
    final PageDriver page = open(
      (_) => const <Widget>[
        StyledBox(
          id: 'room',
          styles: <BoxStyle>[BoxStyle(containsHeight: true)],
          children: <Widget>[
            StyledBox(
              tag: BoxTag.button,
              styles: <BoxStyle>[roomy],
              children: <Widget>[TextRun('More')],
            ),
          ],
        ),
      ],
    );
    page.button('More').mustExist();
    page.place('room', const BoxArea(0, 0, 200, 100));
    page.button('More').mustBeGone();
  });

  test('should tell a check box that is mixed from one with a check', () {
    final PageDriver page = open(
      (_) => const <Widget>[
        StyledBox(
          tag: BoxTag.button,
          semantics: BoxSemantics(
            role: BoxRole.checkbox,
            checked: true,
            mixed: true,
          ),
          styles: <BoxStyle>[
            BoxStyle(
              on: <BoxOn>[BoxOn(BoxWhen.checked, BoxStyle(opacity: .5))],
            ),
          ],
          children: <Widget>[TextRun('All')],
        ),
        StyledBox(
          tag: BoxTag.button,
          semantics: BoxSemantics(role: BoxRole.toggle, checked: true),
          children: <Widget>[TextRun('Dark')],
        ),
      ],
    );
    final PageFind all = page.role('checkbox', 'All');
    expect((all.isChecked, all.isMixed), (false, true));
    expect(all.style.opacity, isNull);
    expect(page.role('switch', 'Dark').isChecked, isTrue);
    expect(page.outline, contains('checkbox "All" (mixed)'));
  });

  test('should read a name in the line where it stands', () {
    final PageDriver page = open(
      (_) => <Widget>[
        StyledBox(
          tag: BoxTag.p,
          children: <Widget>[
            StyledBox.text('Iris', tag: BoxTag.b),
            const TextRun('es'),
          ],
        ),
      ],
    );
    expect(page.screen, 'Irises');
  });

  test('should know the search of a page and an old price', () {
    final PageDriver page = open(
      (_) => const <Widget>[
        StyledBox(
          tag: BoxTag.search,
          children: <Widget>[
            StyledField(semantics: BoxSemantics(label: 'Find')),
          ],
        ),
        StyledBox(
          tag: BoxTag.p,
          children: <Widget>[
            StyledBox(tag: BoxTag.s, children: <Widget>[TextRun(r'$12')]),
            TextRun(r' $9'),
            StyledBox(
              styles: <BoxStyle>[BoxStyle(display: BoxDisplay.contents)],
              children: <Widget>[TextRun('.99')],
            ),
          ],
        ),
      ],
    );
    page.role('search').field('Find').mustExist();
    expect(page.screen, r'$12 $9.99');
  });

  test('should follow the state of fields, pictures and drawings', () {
    BoxStyle seen(BoxState state) => BoxStyle(
      on: <BoxOn>[
        BoxOn(BoxWhen.inside('part', state), const BoxStyle(opacity: .5)),
      ],
    );
    PageDriver openPart(Widget part, BoxState state) => open(
      (_) => <Widget>[
        StyledBox(
          id: 'around',
          styles: <BoxStyle>[seen(state)],
          children: <Widget>[part],
        ),
      ],
    );
    const List<String> groups = <String>['part'];

    PageDriver page = openPart(
      const StyledField(id: 'part', groups: groups),
      BoxState.focusWithin,
    );
    expect(page.byId('around').style.opacity, isNull);
    page.byId('part').focus();
    expect(page.byId('around').style.opacity, .5);

    page = openPart(
      const StyledImage('a.png', alt: 'A face', id: 'part', groups: groups),
      BoxState.hovered,
    );
    page.byId('part').hover();
    expect(page.byId('around').style.opacity, .5);
  });
}
