import 'dart:typed_data';

import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

final ArcaneTheme _theme = workbenchTheme(
  'Notes',
  WorkAccent.sky,
).preferences(dark: true);

/// The further parts of the workbench, each as the only one on its page.
void main() {
  PageDriver open(Widget Function(void Function(VoidCallback) set) builder) {
    final PageDriver page = PageDriver(
      _Live((set) => WorkPage(theme: _theme, child: builder(set))),
    );
    addTearDown(() {
      page.dispose();
      expect(page.waitingTimers, 0);
    });
    return page;
  }

  test('should type a number and step it', () {
    double? size = 4;
    final PageDriver page = open(
      (set) => WorkNumber(
        label: 'Height',
        value: size,
        min: 0,
        max: 10,
        onChanged: (double? next) => set(() => size = next),
      ),
    );
    final PageFind field = page.field('Height');

    field.edit('6');
    expect(size, 6);
    field.press('ArrowUp');
    expect(size, 7);
    field.press('ArrowDown');
    expect((size, field.value), (6, '6'));
  });

  test('should choose with the arrows of a radio group', () {
    String? kind = 'hill';
    final PageDriver page = open(
      (set) => WorkChoice<String>(
        label: 'Kind',
        options: const [
          WorkOption<String>('hill', 'Hill'),
          WorkOption<String>('lake', 'Lake'),
        ],
        value: kind,
        onChanged: (String? next) => set(() => kind = next),
      ),
    );

    page.role('radio', 'Lake').tap();
    expect(page.role('radio', 'Lake').isChecked, isTrue);
    page.press('ArrowLeft');
    expect((kind, page.focused.name), ('hill', 'Hill'));
  });

  test('should change a color in its own dialog', () {
    Color? tint = const Color(0xffff0000);
    final PageDriver page = open(
      (set) => WorkColor(
        label: 'Tint',
        value: tint,
        onChanged: (Color? next) => set(() => tint = next),
      ),
    );

    page.field('Tint').edit('#00ff00');
    expect(tint, const Color(0xff00ff00));
    page.button(RegExp('^Tint')).tap();
    final PageFind hue = page.dialog().role('slider', RegExp('Hue'));
    hue
      ..focus()
      ..press('ArrowRight');
    expect(tint, isNot(const Color(0xff00ff00)));
    page.press('Escape');
    page.dialog().mustBeGone();
  });

  for (final (String? shown, String first, int next) in [
    ('#336699', 'Saturation 67%, brightness 60%', 0xff316599),
    ('As the server says', 'Saturation 0%, brightness 100%', 0xfffffcfc),
    (null, 'Saturation 0%, brightness 100%', 0xfffffcfc),
  ]) {
    test('should start an empty color at its default: $shown', () {
      Color? tint;
      final PageDriver page = open(
        (set) => WorkColor(
          label: 'Tint',
          value: tint,
          placeholder: shown,
          onChanged: (Color? next) => set(() => tint = next),
        ),
      );

      page.button(RegExp('^Tint')).tap();
      final PageFind area = page.dialog().role('slider', RegExp('Saturation'));
      expect(area.value, first);
      expect(tint, isNull);
      area
        ..focus()
        ..press('ArrowRight');
      expect(tint, Color(next));
    });
  }

  test('should open a popover and give the focus back', () {
    final PageDriver page = open(
      (_) => WorkPopover(
        label: 'Filter notes',
        trigger: const Button.ghost(label: 'Filter'),
        builder: (VoidCallback close) =>
            Button(label: 'Clear', onPressed: close),
      ),
    );

    page.button('Filter').tap();
    page.dialog('Filter').button('Clear').tap();
    page.dialog().mustBeGone();
    page.button('Filter').tap();
    page.press('Escape');
    page.dialog().mustBeGone();
    expect(page.focused.name, 'Filter');
  });

  for (final double width in [390, 1000]) {
    test('should tell at $width that the popover of a button is open', () {
      final PageDriver page = open(
        (_) => WorkPopover(
          label: 'Filter notes',
          trigger: const Button.ghost(id: 'filter', label: 'Filter'),
          builder: (close) => Button(label: 'Clear', onPressed: close),
        ),
      )..resize(width, 800);
      final PageFind button = page.byId('filter');
      expect(button.isExpanded, isFalse);
      button.tap();
      expect(button.isExpanded, isTrue);
      page.press('Escape');
      page.dialog().mustBeGone();
      expect(button.isExpanded, isFalse);
    });
  }

  test('should ask before a key deletes, and list the keys', () {
    final List<WorkAnswer> answers = [];
    final WorkQuestions questions = WorkQuestions();
    final WorkShortcuts shortcuts = WorkShortcuts([
      WorkShortcut(
        'Mod+K',
        'Delete the note',
        action: () async => answers.add(
          await questions.ask(
            const WorkQuestion(
              'Delete Morning?',
              main: 'Delete',
              destructive: true,
            ),
          ),
        ),
      ),
    ]);
    bool lists = false;
    final PageDriver page = PageDriver(
      _Live(
        (set) => WorkPage(
          theme: _theme,
          onKey: shortcuts.handle,
          overlays: [
            WorkShortcutsDialog(
              shortcuts,
              open: lists,
              onClose: () => set(() => lists = false),
            ),
            WorkQuestionDialog(questions),
          ],
          child: Button(
            label: 'Keys',
            onPressed: () => set(() => lists = true),
          ),
        ),
      ),
    );
    addTearDown(page.dispose);

    page.press('Mod+k');
    expect(page.focused.name, 'Cancel');
    page.role('alertdialog', 'Delete Morning?').button('Delete').tap();
    page.role('alertdialog').mustBeGone();
    expect(answers, [WorkAnswer.main]);

    page.button('Keys').tap();
    page.dialog('Shortcuts').text(RegExp('Delete the note')).mustExist();
    page.press('Escape');
    page.dialog().mustBeGone();
    expect(page.focused.name, 'Keys');
  });

  test('should name why a tool is off', () {
    final List<String> log = [];
    final PageDriver page = open(
      (_) => WorkTools([
        WorkTool(
          'Undo',
          icon: ArcaneIcon.undo2,
          onPressed: () => log.add('undo'),
        ),
        const WorkTool(
          'Redo',
          icon: ArcaneIcon.redo2,
          disabledBecause: 'Nothing to redo',
        ),
      ]),
    );

    page.button('Undo').tap();
    page.button('Redo').hover();
    page.pump(const Duration(seconds: 1));
    expect(page.role('tooltip').words, contains('Nothing to redo'));
    expect(log, ['undo']);
  });

  test(
    'should name a tool with its number, and its key where there is one',
    () {
      int problems = 3;
      for (final bool hovers in [true, false]) {
        final PageDriver page = PageDriver(
          _Live(
            (set) => WorkPage(
              theme: _theme,
              child: Column(
                children: [
                  WorkToolButton(
                    WorkTool(
                      'Problems',
                      id: 'problems',
                      icon: ArcaneIcon.triangleAlert,
                      count: problems,
                      onPressed: () => set(() => problems = 0),
                      shortcut: const WorkShortcut('F8', 'Problems'),
                    ),
                  ),
                  WorkToolButton(
                    WorkTool(
                      'Apply',
                      semanticLabel: 'Apply 3 changes',
                      onPressed: () {},
                    ),
                  ),
                  WorkToolButton(
                    WorkTool(
                      'Kinds',
                      icon: ArcaneIcon.funnel,
                      count: 2,
                      menu: [MenuItemAction(label: 'Shop', onSelect: () {})],
                    ),
                  ),
                ],
              ),
            ),
          ),
          hovers: hovers,
        );
        problems = 3;
        page.pump();
        page.button('Apply 3 changes').mustExist();
        page.button('Kinds, 2').tap();
        page.menuItem('Shop').tap();
        final PageFind tool = page.byId('problems');
        if (hovers) {
          expect((tool.name, tool.words), ('Problems, 3', '3'));
          tool.hover();
          page.pump(const Duration(seconds: 1));
          expect(page.role('tooltip').words, 'Problems (F8)');
          tool.tap();
          page.pump();
          expect((tool.name, tool.words), ('Problems', ''));
        } else {
          page.text(RegExp('F8')).mustBeGone();
        }
        page.dispose();
      }
    },
  );

  test('should list a key without an effect as a plain row', () {
    final PageDriver page = open(
      (_) => WorkShortcutsDialog(
        WorkShortcuts([
          const WorkShortcut('Mod+Z', 'Undo'),
          WorkShortcut('F9', 'Run', action: () {}),
        ]),
        open: true,
        onClose: () {},
      ),
    );
    page.button(RegExp('^Run')).mustExist();
    page.button(RegExp('^Undo')).mustBeGone();
    expect(page.role('group', 'Undo').isDisabled, isFalse);
  });

  test('should take files over the whole page', () {
    final List<String> taken = [];
    final PageDriver page = open(
      (_) => WorkDrop(
        label: 'Drop pictures',
        onFiles: (List<PageFile> files) =>
            taken.addAll(files.map((PageFile file) => file.name)),
      ),
    );

    page.hoverFiles(true);
    page.text('Drop pictures').mustExist();
    page.dropFiles([PageFile.memory('hill.png', Uint8List(3))]);
    page.text('Drop pictures').mustBeGone();
    expect(taken, ['hill.png']);
  });

  test('should give files to the view before the page', () {
    final List<String> taken = [];
    WorkDrop drop(String name) => WorkDrop(
      label: name,
      onFiles: (files) => taken.add('$name ${files.length}'),
    );
    late void Function(VoidCallback) change;
    bool imports = true;
    final PageDriver page = PageDriver(
      WorkPage(
        theme: _theme,
        overlays: [drop('Page')],
        child: _Live((set) {
          change = set;
          return StyledBox(children: [if (imports) drop('View')]);
        }),
      ),
    );
    addTearDown(page.dispose);
    final List<PageFile> files = [PageFile.memory('hill.png', Uint8List(3))];
    page.hoverFiles(true);
    page.text('View').mustExist();
    page.text('Page').mustBeGone();
    page.dropFiles(files);
    expect(taken, ['View 1']);
    change(() => imports = false);
    page.pump();
    page.dropFiles(files);
    expect(taken, ['View 1', 'Page 1']);
  });

  test('should write code with the keys of an editor', () {
    String rule = 'one';
    final PageDriver page = open(
      (set) => WorkCode(
        label: 'Rule',
        text: rule,
        onChanged: (String next) => set(() => rule = next),
      ),
    );
    page.field('Rule')
      ..focus()
      ..press('End')
      ..press('Enter')
      ..type('two');
    expect(rule, 'one\ntwo');
    page
      ..press('Mod+z')
      ..press('Mod+z');
    expect(rule, 'one');
    page.press('Mod+Shift+z');
    expect(rule, 'one\n');
  });

  test('should fold the rows of a tree', () {
    bool unfolded = true;
    final PageDriver page = open(
      (set) => WorkList(
        label: 'Files',
        children: [
          WorkRow(
            id: 'src',
            name: 'src',
            expanded: unfolded,
            onTap: () => set(() => unfolded = !unfolded),
          ),
          if (unfolded)
            const WorkRow(id: 'a', name: 'a.txt', note: 'Not saved'),
          const WorkRow(id: 'b', name: 'b.txt', href: '/b'),
        ],
      ),
    );

    page.button('src').tap();
    expect(page.button('src').isExpanded, isFalse);
    expect(page.screen, 'src\nb.txt');
  });

  test('should drag rows, onto a place that the test gives them', () {
    List<String> notes = ['One', 'Two', 'Three', 'Four'];
    final PageDriver page = open(
      (set) => WorkList(
        label: 'Notes',
        onMove: (int from, int to) => set(() {
          final List<String> next = [...notes];
          next.insert(to, next.removeAt(from));
          notes = next;
        }),
        children: [
          for (final String note in notes)
            WorkRow(
              id: note,
              name: note,
              onTap: () {},
              key: ValueKey<String>(note),
            ),
        ],
      ),
    );
    final PageFind list = page.role('group', 'Notes');
    list.place(const BoxArea(0, 40, 240, 400));
    list.button().stack(28);

    page.button('One').dragTo(page.button('Three'));
    expect(notes, ['Two', 'Three', 'One', 'Four']);

    list.button().stack(28);
    final PageGrip grip = page.button('Four').grab()
      ..moveTo(page.button('Two'), part: .1);
    page.press('Escape');
    grip.release();
    expect(notes, ['Two', 'Three', 'One', 'Four']);

    page.button('Four')
      ..focus()
      ..press('Alt+ArrowUp');
    expect(notes, ['Two', 'Three', 'Four', 'One']);
  });

  test('should scroll a long list and move beyond what it draws', () {
    final PageDriver page = open(
      (_) => WorkLongList(
        label: 'Rules',
        ids: [for (int index = 0; index < 5000; index++) 'rule-$index'],
        row: (int index) => WorkRow(name: 'Rule $index', onTap: () {}),
      ),
    );
    final PageFind list = page.role('group', 'Rules');
    page.button('Rule 0')
      ..focus()
      ..press('End');
    expect(page.focused.name, 'Rule 4999');

    list.place(const BoxArea(0, 0, 240, 280), contentHeight: 5000 * 28);
    list.scrollTo(2000 * 28);
    page.button('Rule 2000').mustExist();
    page.button('Rule 100').mustBeGone();
    expect(list.button().count, lessThan(200));
  });

  test('should come to rest after the active row was scrolled away', () {
    final PageDriver page = open(
      (_) => WorkLongList(
        label: 'Rules',
        ids: [for (int index = 0; index < 5000; index++) 'rule-$index'],
        row: (int index) =>
            WorkRow(name: 'Rule $index', active: index == 2, onTap: () {}),
      ),
    );
    final PageFind list = page.role('group', 'Rules');
    list.place(const BoxArea(0, 0, 240, 280), contentHeight: 5000 * 28);
    list.scrollTo(6 * 28);
    page.press('Tab');
    expect(page.focused.name, 'Rule 6');
  });

  test('should lead Tab to the active row of a long list in sight', () {
    final PageDriver page = open(
      (_) => WorkLongList(
        label: 'Rules',
        ids: [for (int index = 0; index < 5000; index++) 'rule-$index'],
        row: (int index) =>
            WorkRow(name: 'Rule $index', active: index == 2, onTap: () {}),
      ),
    );
    page.press('Tab');
    expect(page.focused.name, 'Rule 2');
  });
}

class _Live extends StatefulWidget {
  final Widget Function(void Function(VoidCallback) set) builder;
  const _Live(this.builder);
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  @override
  Widget build(BuildContext context) => widget.builder(setState);
}
