import 'dart:async';

import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

void _nothing() {}

StyledPage _page(List<Widget> children) => StyledPage(
  style: const BoxStyle(),
  child: StyledBox(children: children),
);

PageDriver _open(Widget child, {MemoryHistory? history}) {
  final PageDriver page = PageDriver(child, history: history);
  addTearDown(page.dispose);
  return page;
}

/// Takes digits and nothing else.
class _Digits extends StatefulWidget {
  const _Digits();
  @override
  State<_Digits> createState() => _DigitsState();
}

class _DigitsState extends State<_Digits> {
  String _text = '';
  @override
  Widget build(BuildContext context) => StyledField(
    id: 'digits',
    value: _text,
    onChanged: (String next) =>
        setState(() => _text = next.replaceAll(RegExp('[^0-9]'), '')),
  );
}

/// Shows where its history is, and goes there by a link.
class _Places extends StatefulWidget {
  const _Places();
  @override
  State<_Places> createState() => _PlacesState();
}

class _PlacesState extends State<_Places> {
  @override
  Widget build(BuildContext context) => _page(const <Widget>[
    StyledBox(tag: BoxTag.a, href: '#/shop', children: [TextRun('Shop')]),
    StyledBox(tag: BoxTag.a, href: '#below', children: [TextRun('Below')]),
    StyledBox(id: 'below', tabIndex: -1, children: [TextRun('The end')]),
  ]);
}

const BoxStyle _pulse = BoxStyle(
  animation: BoxAnimation([
    BoxFrame(0, BoxStyle(opacity: 0)),
    BoxFrame(1, BoxStyle(opacity: 1)),
  ], duration: Duration(milliseconds: 800)),
);

/// Builds at each letter, but has the text itself a second later.
class _Stored extends StatefulWidget {
  const _Stored();

  @override
  State<_Stored> createState() => _StoredState();
}

class _StoredState extends State<_Stored> {
  final Map<String, String> _texts = <String, String>{};
  int _heard = 0;

  void _hear(String id, String text) {
    setState(() => _heard++);
    Timer(const Duration(seconds: 1), () => setState(() => _texts[id] = text));
  }

  @override
  Widget build(BuildContext context) => StyledBox(
    children: <Widget>[
      StyledField(
        id: 'bare',
        value: _texts['bare'] ?? '',
        onChanged: (String text) => _hear('bare', text),
      ),
      CaretField(
        id: 'caret',
        text: _texts['caret'] ?? '',
        onChanged: (CaretText now) => _hear('caret', now.text),
      ),
      TextInput(
        id: 'input',
        value: _texts['input'] ?? '',
        onChanged: (String text) => _hear('input', text),
      ),
      TextRun('$_heard'),
    ],
  );
}

void main() {
  group('A field', () {
    test('should keep what is typed over an older text of the app', () {
      Widget build(String text) => _page(<Widget>[
        StyledField(id: 'field', value: text, onChanged: (String _) {}),
      ]);
      final PageDriver page = _open(build('a'));
      page.byId('field').type('bc');
      page.show(build('a'));
      expect(page.byId('field').value, 'abc');
      page.show(build('ab'));
      expect(page.byId('field').value, 'abc');
      page.show(build('Undone'));
      expect(page.byId('field').value, 'Undone');
    });

    test('should keep the letters in order while their text is stored', () {
      final PageDriver page = _open(_page(const <Widget>[_Stored()]));
      for (final String id in <String>['bare', 'caret', 'input']) {
        page.byId(id).type('abc');
        expect(page.byId(id).value, 'abc', reason: id);
        page.pump(const Duration(seconds: 1));
        expect(page.byId(id).value, 'abc', reason: id);
      }
    });

    test('should show what the app makes of a text', () {
      final PageDriver page = _open(_page(const <Widget>[_Digits()]));
      page.byId('digits').type('1x2');
      expect(page.byId('digits').value, '12');
    });

    test('should take the text of the app again once it is left', () {
      Widget build(int run) => _page(<Widget>[
        CaretField(id: 'field', text: 'a', onChanged: (CaretText _) {}),
        TextRun('Run $run'),
      ]);
      final PageDriver page = _open(build(1));
      page.byId('field').type('bc');
      page.show(build(2));
      expect(page.byId('field').value, 'abc');
      page.tapBeside();
      page.show(build(3));
      expect(page.byId('field').value, 'a');
    });

    test('should say whether it can only be read', () {
      final PageDriver page = _open(
        _page(const <Widget>[
          StyledField(id: 'open'),
          StyledField(id: 'read', readOnly: true),
        ]),
      );
      expect(page.byId('open').isReadOnly, isFalse);
      expect(page.byId('read').isReadOnly, isTrue);
    });
  });

  test('should show a dialog that stands in what it covers', () {
    final PageDriver page = _open(
      _page(<Widget>[
        const TextRun('Behind'),
        StyledBox(
          children: [
            ArcaneDialog(
              isOpen: true,
              title: 'Delete',
              onClose: () {},
              children: const [TextRun('For good')],
            ),
          ],
        ),
      ]),
    );
    expect(page.outline, contains('dialog "Delete"'));
    expect(page.outline, contains('"For good"'));
    expect(page.outline, isNot(contains('Behind')));
    expect(page.screen, contains('For good'));
    expect(page.screen, isNot(contains('Behind')));
  });

  test('should reach the menu of a trigger that nobody sees', () {
    final PageDriver page = _open(
      _page(<Widget>[
        StyledBox(
          styles: const [BoxStyle(visible: false)],
          children: [
            ArcaneDropdownMenu(
              trigger: const Button(label: 'More'),
              at: const PointerSpot(4, 4, at: Duration.zero),
              isOpen: true,
              items: [MenuItemAction(label: 'Copy', onSelect: () {})],
            ),
          ],
        ),
      ]),
    );
    page.menuItem('Copy').mustExist();
  });

  test('should find the widgets of a type as far as they show', () {
    final PageDriver page = _open(
      _page(const <Widget>[
        StyledBox(id: 'left', children: [_Digits()]),
        StyledBox(
          styles: [BoxStyle(display: BoxDisplay.none)],
          children: [StyledField(id: 'gone')],
        ),
        StyledField(id: 'free'),
      ]),
    );
    expect(page.widgets<StyledField>().map((StyledField field) => field.id), [
      'digits',
      'free',
    ]);
    expect(page.byId('left').widgets<StyledField>(), hasLength(1));
    expect(page.widgets<ArcaneDialog>(), isEmpty);
  });

  test('should tell whether a row shines', () {
    final PageDriver page = _open(
      _page(const <Widget>[
        StyledBox(
          id: 'lit',
          children: [
            StyledBox(styles: [_pulse]),
          ],
        ),
        StyledBox(id: 'plain', children: [TextRun('Plain')]),
      ]),
    );
    expect(page.byId('lit').isAnimated, isTrue);
    expect(page.byId('plain').isAnimated, isFalse);
  });

  test('should start a menu of radios at the checked one', () {
    final PageDriver page = _open(
      _page(<Widget>[
        ArcaneDropdownMenu(
          trigger: const Button(label: 'Theme'),
          items: <ArcaneMenuItem>[
            for (final String name in <String>['Light', 'Dark'])
              MenuItemRadio(
                label: name,
                group: 'theme',
                value: name,
                selected: name == 'Dark',
                onChanged: (_) {},
              ),
          ],
        ),
      ]),
    );
    page.button('Theme').tap();
    expect(page.role('menuitemradio', 'Dark').isFocused, isTrue);
  });

  test('should open a menu that only tells why it is off', () {
    final PageDriver page = _open(
      _page(const <Widget>[
        ArcaneDropdownMenu(
          trigger: Button(label: 'More'),
          items: <ArcaneMenuItem>[
            MenuItemAction(
              label: 'Delete',
              disabled: true,
              description: 'The server is off',
            ),
          ],
        ),
      ]),
    );
    page.button('More').tap();
    expect(page.menuItem('Delete').isDisabled, isTrue);
    expect(page.menuItem('Delete').isFocused, isTrue);
    expect(page.menuItem('Delete').words, contains('The server is off'));
    expect(page.menuItem('Delete').tap, throwsA(isA<PageFailure>()));
  });

  test('should hang a menu without a trigger at a point', () {
    final PageDriver page = _open(
      _page(const <Widget>[
        ArcaneDropdownMenu(
          menuLabel: 'Stage',
          at: PointerSpot(40, 30, at: Duration.zero),
          isOpen: true,
          items: <ArcaneMenuItem>[
            MenuItemAction(label: 'Fit', onSelect: _nothing),
          ],
        ),
      ]),
    );
    expect(page.menuItem('Fit').isFocused, isTrue);
    page.role('menu', 'Stage').mustExist();
    page.role('button').mustBeGone();
  });

  test('should show why a button is off', () {
    final PageDriver page = _open(
      _page(const <Widget>[
        Button(label: 'Start', disabled: true, tooltip: 'Choose a world first'),
      ]),
    );
    page.role('tooltip', 'Choose a world first').mustBeGone();
    page.button('Start').hover();
    page.role('tooltip', 'Choose a world first').mustExist();
  });

  test('should hand a link to the history of the app', () {
    final MemoryHistory history = MemoryHistory();
    final List<Uri> heard = <Uri>[];
    history.changes.listen(heard.add);
    final PageDriver page = _open(const _Places(), history: history);
    page.link('Shop').tap();
    expect('${history.location}', '/shop');
    expect('${page.window.address}', 'https://page.test/#/shop');
    page.link('Below').tap();
    expect(history.location.path, '/shop');
    expect(page.byId('below').isFocused, isTrue);
    page
      ..back()
      ..back();
    expect(history.location.path, '/');
    expect('${page.window.address}', 'https://page.test/');
    expect(heard.map((Uri at) => at.path), ['/shop', '/']);
    expect(page.back(), isFalse);
  });

  test('should know where a moving box is and how a table is sorted', () {
    final PageDriver page = _open(
      _page(const <Widget>[
        StyledBox(
          id: 'mark',
          styles: [BoxStyle(left: Length.px(300), top: Length.px(5))],
          moving: BoxStyle(left: Length.px(10)),
        ),
        StyledBox(
          semantics: BoxSemantics(role: BoxRole.table, label: 'Worlds'),
          children: [
            StyledBox(
              semantics: BoxSemantics(role: BoxRole.row),
              children: [
                StyledBox(
                  semantics: BoxSemantics(
                    role: BoxRole.columnHeader,
                    sort: BoxSort.descending,
                  ),
                  children: [TextRun('Size')],
                ),
              ],
            ),
          ],
        ),
      ]),
    );
    final BoxStyle style = page.byId('mark').style;
    expect((style.left, style.top), (const Length.px(10), const Length.px(5)));
    expect(page.outline, contains('columnheader "Size" (descending)'));
  });

  test('should name the keys of a menu as the computer does', () {
    const List<MenuItemAction> entries = [
      MenuItemAction(label: 'Copy', shortcut: 'Mod+D', onSelect: _nothing),
      MenuItemAction(label: 'Up', shortcut: 'Alt+Up', onSelect: _nothing),
      MenuItemAction(
        label: 'New',
        shortcut: 'Control + Shift + N',
        onSelect: _nothing,
      ),
      MenuItemAction(label: 'World', shortcut: 'Offline', onSelect: _nothing),
    ];
    List<String> words({
      bool isApple = false,
      bool hovers = true,
      Map<String, String> names = const {},
    }) {
      final PageDriver page = PageDriver(
        WorkKeyNames(
          names: names,
          child: _page([
            const ArcaneDropdownMenu(
              trigger: Button.outline(label: 'More'),
              items: entries,
            ),
          ]),
        ),
        isApple: isApple,
        hovers: hovers,
      );
      addTearDown(page.dispose);
      page.button('More').tap();
      return [for (final PageFind item in page.menuItem().all) item.words];
    }

    expect(words(), [
      'Copy Ctrl+D',
      'Up Alt+Up',
      'New Ctrl+Shift+N',
      'World Offline',
    ]);
    expect(words(isApple: true).take(2), ['Copy Cmd+D', 'Up Option+Up']);
    expect(words(names: {'Ctrl': 'Strg'}).first, 'Copy Strg+D');
    expect(words(hovers: false), ['Copy', 'Up', 'New', 'World Offline']);
  });

  test('should turn the wheel over a box', () {
    final List<String> notes = [];
    final PageDriver page = PageDriver(
      StyledPage(
        style: const BoxStyle(),
        child: StyledBox(
          onWheel: (turn) {
            notes.add('map ${turn.down}');
            return true;
          },
          children: [
            StyledBox(
              id: 'mark',
              onWheel: (turn) {
                notes.add('mark ${turn.across} ${turn.keys.control}');
                return turn.keys.control;
              },
            ),
          ],
        ),
      ),
    );
    addTearDown(page.dispose);
    page.byId('mark')
      ..wheel(across: 5)
      ..wheel(down: -10, keys: const HeldKeys(control: true));
    expect(notes, ['mark 5.0 false', 'map 0.0', 'mark 0.0 true']);
  });
}
