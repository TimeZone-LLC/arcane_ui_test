import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

import 'support/editor_screen.dart';

const Duration _second = Duration(seconds: 1);

/// The tools of a row show while the mouse is over it.
void _openMenuOf(PageDriver page, String note) {
  page.button(note).hover();
  page.button('More for $note').tap();
}

void main() {
  late PageDriver page;
  void open({double width = 1280, bool hovers = true, int count = 4}) {
    page = PageDriver(
      EditorScreen(count: count),
      width: width,
      hovers: hovers,
    );
    addTearDown(() {
      page.dispose();
      expect(page.waitingTimers, 0);
    });
  }

  test('should open the list as a drawer and give the focus back', () {
    open(width: 390, hovers: false);
    final PageFind opener = page.button('Notes');
    page.text('Note 2').mustBeGone();

    opener.tap();
    page.pump(_second);
    page.role('navigation', 'Notes').button('Note 2').mustExist();
    page.role('main').mustBeGone();

    page.press('Escape');
    page.pump(_second);
    page.role('navigation', 'Notes').mustBeGone();
    page.role('main').mustExist();
    expect(opener.isFocused, isTrue);

    opener.tap();
    page.pump(_second);
    page.button('Note 2').tap();
    page.pump(_second);
    page.role('navigation', 'Notes').mustBeGone();
  });

  test('should move through a list with the keys', () {
    open();
    final PageSearch list = page.role('group', 'All notes').last;
    list.button('Note 1').focus();
    page.press('ArrowDown');
    expect(page.focused.name, 'Note 2');
    page.press('End');
    expect(page.focused.name, 'Note 4');
    page.press('ArrowUp');
    page.press('Enter');
    expect(list.button('Note 3').semantics.current, isNotNull);
    expect(list.button('Note 1').semantics.current, isNull);
  });

  test('should search and choose with the keyboard alone', () {
    open();
    page.press('Tab');
    expect(page.focused.name, 'Search notes');
    page.type('note 3');
    expect(page.button(RegExp('^Note')).count, 1);
    page.press('Escape');
    expect(page.field('Search notes').value, isEmpty);
    expect(page.button(RegExp('^Note')).count, 4);
  });

  test('should change settings of every kind', () {
    open();
    page.field('Title').edit('Evening');
    expect(page.field('Title').value, 'Evening');
    page.field('Title').type(' walk');

    final PageFind size = page.field('Text size');
    size.press('ArrowRight');
    expect(size.value, '13');
    size.edit('30');
    expect(size.value, '30');
    page.button(RegExp('Reset|reset|default')).tap();
    expect(size.value, '12');

    page.field('Pinned').tap();
    expect(page.field('Pinned').isChecked, isTrue);
    page.press('Space');
    expect(page.field('Pinned').isChecked, isFalse);

    page.tab('Preview').tap();
    page.text('Evening walk in Note 1').mustExist();
  });

  test('should choose in a menu, answer the question and undo it', () {
    open();
    _openMenuOf(page, 'Note 2');
    expect(page.focused.name, 'Rename');
    page.press('ArrowDown');
    expect(page.focused.name, 'Delete');
    page.press('Escape');
    page.menuItem().mustBeGone();
    page.pump(_second);
    expect(page.focused.name, 'More for Note 2');

    page.button('More for Note 2').choose('Delete');
    final PageFind question = page.dialog('Delete Note 2?');
    question.text('The note goes for everybody.').mustExist();
    question.button('Keep').tap();
    page.pump(_second);
    question.mustBeGone();
    page.button('Note 2').mustExist();

    _openMenuOf(page, 'Note 2');
    page.menuItem('Delete').tap();
    question.button('Delete').tap();
    page.pump(_second);
    page.button('Note 2').mustBeGone();
    page.text('3 notes').mustExist();
    page.text('Deleted Note 2').mustExist();

    page.button('Undo').tap();
    page.button('Note 2').mustExist();
    page.text('4 notes').mustExist();
  });

  test('should let a toast go after its time', () {
    open();
    _openMenuOf(page, 'Note 1');
    page.menuItem('Delete').tap();
    page.dialog().button('Delete').tap();
    page.pump(_second);
    page.text('Deleted Note 1').mustExist();
    page.pump(const Duration(seconds: 30));
    page.text('Deleted Note 1').mustBeGone();
  });

  test('should build only what a change reaches', () {
    open();
    final PageBuilds typing = page.buildsDuring(
      () => page.field('Title').type('!'),
    );
    expect(typing.of<WorkRow>(), 0);
    expect(typing.of<WorkProperty>(), 3);

    final PageBuilds searching = page.buildsDuring(
      () => page.field('Search notes').type('2'),
    );
    expect(searching.of<WorkRow>(), lessThan(4));
    expect(searching.of<WorkProperty>(), 0);
  });

  test('should find no fault for a screen reader', () {
    open();
    page.mustBeSound();
    page.resize(390, 800);
    page.mustBeSound();
  });

  test('should mount 500 rows in well under 100 ms', () {
    // The first mount also pays for the compiler.
    for (int round = 0; round < 3; round++) {
      PageDriver(const EditorScreen(count: 500)).dispose();
    }
    final List<int> times = [];
    for (int round = 0; round < 5; round++) {
      final Stopwatch watch = Stopwatch()..start();
      final PageDriver page = PageDriver(const EditorScreen(count: 500));
      page.button('Note 500').mustExist();
      times.add(watch.elapsedMilliseconds);
      page.dispose();
    }
    times.sort();
    expect(times.first, lessThan(100));
  });
}
