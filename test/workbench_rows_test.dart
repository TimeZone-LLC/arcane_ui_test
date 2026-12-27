import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

final ArcaneTheme _theme = workbenchTheme(
  'Fruits',
  WorkAccent.sky,
).preferences(dark: true);

/// A row with a state of its own, which the list does not hear of.
class _Lonely extends StatefulWidget {
  final String name;
  const _Lonely(this.name);
  @override
  State<_Lonely> createState() => _LonelyState();
}

class _LonelyState extends State<_Lonely> {
  bool _active = false;

  @override
  Widget build(BuildContext context) => WorkRow(
    id: widget.name,
    name: widget.name,
    active: _active,
    onTap: () => setState(() => _active = true),
    tools: [
      Button(
        label: 'Open ${widget.name}',
        onPressed: () => setState(() => _active = true),
      ),
    ],
  );
}

void main() {
  late PageDriver page;
  (int, int)? moved;
  void open(Widget child, {bool hovers = true}) {
    page = PageDriver(
      WorkPage(theme: _theme, child: child),
      hovers: hovers,
    );
    addTearDown(page.dispose);
  }

  WorkList rows({WorkListWords words = const WorkListWords()}) => WorkList(
    label: 'Fruits',
    words: words,
    onMove: (from, to) => moved = (from, to),
    children: const [
      WorkRow(id: 'a', name: 'Apple'),
      WorkRow(id: 'b', name: 'Banana'),
    ],
  );

  test('should call the moves by the words of now', () {
    open(rows());
    page.show(
      WorkPage(
        theme: _theme,
        child: rows(
          words: const WorkListWords(moveUp: 'Hinauf', moveDown: 'Hinab'),
        ),
      ),
    );
    page.role('group', 'Apple').secondaryTap();
    page.menuItem('Hinab').mustExist();
    page.menuItem('Move down').mustBeGone();
  });

  test('should put the name of a row where the language wants it', () {
    open(
      WorkList(
        label: 'Obst',
        selected: const {'b'},
        onSelected: (_) {},
        checks: true,
        words: WorkListWords(
          select: (name) => '$name auswählen',
          selected: (name) => 'Ausgewählt: $name',
        ),
        children: [
          WorkRow(
            id: 'a',
            name: 'Apfel',
            expanded: true,
            onTap: () {},
            onExpand: (_) {},
            foldLabel: (name) => 'Inhalt von $name',
            menuLabel: (name) => 'Mehr zu $name',
            menu: [MenuItemAction(label: 'Essen', onSelect: () {})],
            keepsTools: true,
          ),
          const WorkRow(id: 'b', name: 'Birne', href: '/birne'),
        ],
      ),
    );
    for (final String name in [
      'Apfel auswählen',
      'Inhalt von Apfel',
      'Mehr zu Apfel',
    ]) {
      page.button(name).mustExist();
    }
    page.role('link', 'Ausgewählt: Birne').mustExist();
  });

  test('should open the moves at the grip of a row without a menu', () {
    open(rows());
    page.byId('a-row').hover();
    page
        .found(
          'grip of Apple',
          () => [page.byId('a').host.look.byId('a-row')!.children.first],
        )
        .secondaryTap();
    page.menuItem('Move down').tap();
    expect(moved, (0, 1));
  });

  group('a row that nothing happens on', () {
    test('should be no button and keep the keys of its list', () {
      open(rows());
      page.button('Apple').mustBeGone();
      page.press('Tab');
      expect(page.focused.id, 'a');
      page.press('ArrowDown');
      expect(page.focused.id, 'b');
      page.press('Alt+ArrowUp');
      expect(moved, (1, 0));
    });

    test('should be plain words outside of a list', () {
      open(
        const Column(
          children: [
            WorkRow(id: 'a', name: 'Apple'),
            WorkRow(
              id: 'b',
              name: 'Banana',
              menu: [MenuItemAction(label: 'Peel')],
            ),
          ],
        ),
      );
      page.role('group', 'Apple').mustBeGone();
      page.text('Apple').mustExist();
      page.press('Tab');
      expect(page.focused.id, 'b');
    });
  });

  test('should tell the arrow of a row from the row', () {
    bool? turned;
    open(
      WorkRow(
        name: 'Fruits',
        expanded: false,
        onTap: () {},
        onExpand: (open) => turned = open,
      ),
    );
    page.button('Fruits').mustExist();
    page.button('Contents, Fruits').tap();
    expect(turned, isTrue);
  });

  test('should leave the keys out of a menu where there are none', () {
    for (final bool hovers in [true, false]) {
      open(rows(), hovers: hovers);
      final PageFind apple = page.role('group', 'Apple');
      hovers ? apple.secondaryTap() : apple.longPress();
      expect(
        page.menuItem('Move down').words,
        hovers ? contains('Alt') : isNot(contains('Alt')),
      );
    }
  });

  test('should open a menu of entries that all rest, and say why', () {
    for (final bool hovers in [true, false]) {
      open(
        WorkList(
          label: 'Fruits',
          children: [
            WorkRow(
              id: 'apple',
              name: 'Apple',
              onTap: () {},
              menu: const [
                MenuItemAction(
                  label: 'Delete',
                  description: 'It is in use',
                  disabled: true,
                ),
                MenuItemAction(
                  label: 'Copy',
                  description: 'Needs a connection',
                  disabled: true,
                ),
              ],
            ),
          ],
        ),
        hovers: hovers,
      );
      final PageFind apple = page.button('Apple');
      hovers ? apple.secondaryTap() : apple.longPress();
      expect(page.focused.name, 'Delete');
      expect(page.focused.description, 'It is in use');
      page.press('ArrowDown');
      expect(page.focused.name, 'Copy');
      expect(page.focused.description, 'Needs a connection');
      expect(page.menuItem('Copy').isDisabled, isTrue);
      page.press('Escape');
      expect(page.menuItem().exists, isFalse);
      if (!hovers) continue;
      apple.hover();
      page.button(RegExp('More')).tap();
      page.menuItem('Delete').mustExist();
    }
  });

  group('the page', () {
    late List<String> heard;
    setUp(() => heard = []);
    WorkList fruits() => WorkList(
      label: 'Fruits',
      onFocused: (id) => heard.add(id ?? '-'),
      onKey: (press, id) {
        if (press.character != 'c') return false;
        heard.add('c on $id');
        return true;
      },
      children: [
        for (final String name in ['Apple', 'Avocado', 'Cherry', 'Date'])
          WorkRow(id: name, name: name, onTap: () {}),
      ],
    );

    test('should have a letter before the search for a name', () {
      open(fruits());
      page.button('Apple').focus();
      page.press('d');
      expect(page.focused.name, 'Date');
      page.pump(const Duration(seconds: 1));
      page.press('c');
      expect(page.focused.name, 'Date');
      expect(heard, contains('c on Date'));
    });

    test('should not have the letters of a name that is being typed', () {
      open(
        WorkList(
          label: 'Fruits',
          onKey: (press, id) {
            heard.add('${press.character}');
            return press.character == 'v';
          },
          children: [
            for (final String name in ['Apple', 'Avocado'])
              WorkRow(id: name, name: name, onTap: () {}),
          ],
        ),
      );
      page.button('Avocado').focus();
      page.press('a');
      page.press('v');
      expect(page.focused.name, 'Avocado');
      expect(heard, ['a']);
    });

    test('should hear which row has the focus', () {
      open(
        Column(
          children: [
            fruits(),
            Button(label: 'Beside', onPressed: () {}),
          ],
        ),
      );
      page.button('Apple').focus();
      page.pump(const Duration(milliseconds: 1));
      page.press('ArrowDown');
      page.pump(const Duration(milliseconds: 1));
      expect(heard, ['Apple', 'Avocado']);
      page.button('Beside').focus();
      page.pump(const Duration(milliseconds: 1));
      expect(heard, ['Apple', 'Avocado', '-']);
    });
  });

  group('a field in a row', () {
    String text = '';
    Widget lines() => WorkList(
      label: 'Lines',
      onMove: (from, to) => moved = (from, to),
      children: [
        for (final String id in ['a', 'b'])
          WorkRow(
            id: id,
            name: 'Line $id',
            field: StyledField(
              semantics: BoxSemantics(label: 'Text $id'),
              onChanged: (value) => text = value,
            ),
          ),
      ],
    );

    test('should have its own keys', () {
      open(lines());
      page.press('Tab');
      expect(page.focused.name, 'Text a');
      page.type('b x');
      expect(text, 'b x');
      moved = null;
      page.press('Alt+ArrowDown');
      page.press('ArrowDown');
      expect(page.focused.name, 'Text a');
      expect(moved, isNull);
    });

    test('should be reached from its row with Enter', () {
      open(lines());
      page.byId('a').focus();
      page.press('Alt+ArrowDown');
      expect(moved, (0, 1));
      page.press('ArrowDown');
      expect(page.focused.id, 'b');
      page.press('Enter');
      expect(page.focused.name, 'Text b');
    });
  });

  group('with several active rows', () {
    WorkList fruits(Set<String> active) => WorkList(
      label: 'Fruits',
      children: [
        for (final String name in ['Apple', 'Banana', 'Cherry'])
          WorkRow(
            id: name,
            name: name,
            active: active.contains(name),
            onTap: () {},
          ),
      ],
    );
    void show(Set<String> active) =>
        page.show(WorkPage(theme: _theme, child: fruits(active)));

    test('should come to rest and lead the Tab key to the first', () {
      open(fruits({'Banana', 'Cherry'}));
      page.press('Tab');
      expect(page.focused.name, 'Banana');
    });

    test('should follow the active row until the reader was in the list', () {
      open(fruits({'Cherry'}));
      show({'Apple'});
      show({'Banana'});
      page.press('Tab');
      expect(page.focused.name, 'Banana');
      show({'Apple'});
      page.press('ArrowDown');
      expect(page.focused.name, 'Cherry');
      show({'Banana'});
      page.press('Tab');
      page.press('Tab');
      expect(page.focused.name, 'Cherry');
    });
  });

  group('steps with tools that stay', () {
    late Set<String>? selected;
    late List<String> heard;
    void steps() {
      page.show(
        WorkPage(
          theme: _theme,
          child: Column(
            children: [
              WorkOrder(
                label: 'Steps',
                selected: selected,
                onSelected: (ids) {
                  selected = ids;
                  steps();
                },
                onFocused: (id) => heard.add(id ?? '-'),
                items: [
                  for (final String name in ['Wash', 'Peel', 'Cut'])
                    WorkOrderItem(
                      WorkRow(
                        id: name,
                        name: name,
                        onTap: () => heard.add('open $name'),
                        keepsTools: true,
                        tools: [Button(label: 'Drop $name', onPressed: () {})],
                      ),
                    ),
                ],
                add: Button(label: 'Add', onPressed: () {}),
              ),
              Button(label: 'Beside', onPressed: () {}),
            ],
          ),
        ),
      );
    }

    void start({Set<String>? marked}) {
      selected = marked;
      heard = [];
      open(const StyledBox());
      steps();
    }

    String next([String key = 'Tab']) {
      page.press(key);
      return page.focused.name;
    }

    test('should have the Tab key stop at those of one row', () {
      start();
      expect(
        [next(), next(), next(), next()],
        ['Wash', 'Drop Wash', 'Add', 'Beside'],
      );
      expect(
        [next('Shift+Tab'), next('Shift+Tab'), next('Shift+Tab')],
        ['Add', 'Drop Wash', 'Wash'],
      );
      expect(
        [next('ArrowDown'), next(), next(), next('Shift+Tab')],
        ['Peel', 'Drop Peel', 'Add', 'Drop Peel'],
      );
      page.button('Drop Cut').tap();
      expect(page.focused.name, 'Drop Cut');
      expect(next(), 'Add');
    });

    test('should be selected as the rows of a list are', () {
      start(marked: {});
      page.button('Wash').tap(control: true);
      page.button('Cut').tap(control: true);
      expect(selected, {'Wash', 'Cut'});
      page.button('Peel').tap();
      expect(selected, isEmpty);
      page.pump(const Duration(milliseconds: 1));
      expect(heard, containsAll(['Wash', 'Cut', 'Peel', 'open Peel']));
      expect(heard, isNot(contains('open Cut')));
    });
  });

  test('should lead the Tab key to a row that makes itself the active one', () {
    open(
      const WorkList(
        label: 'Fruits',
        children: [_Lonely('Apple'), _Lonely('Banana')],
      ),
    );
    page.button('Banana').hover();
    page.button('Open Banana').tap();
    page.press('Shift+Tab');
    expect(page.focused.name, 'Banana');
  });
}
