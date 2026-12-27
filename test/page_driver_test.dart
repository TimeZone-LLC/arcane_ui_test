import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

/// Runs the scenarios of the hosts on a page in memory.
class _DriverOf implements Driver {
  final PageDriver page;
  const _DriverOf(this.page);

  @override
  Future<void> press(String label) async => page.button(label).first.tap();
  @override
  Future<void> edit(String label, String value) async =>
      page.field(label).edit(value);
  @override
  Future<void> expectText(String value) async =>
      page.text(RegExp(RegExp.escape(value))).mustExist();
}

/// Builds with whatever a test hands over.
class _Live extends StatefulWidget {
  final Widget Function(BuildContext context, void Function(VoidCallback) set)
  builder;
  const _Live(this.builder);
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  @override
  Widget build(BuildContext context) => widget.builder(context, setState);
}

class _Amount extends InheritedWidget {
  final int amount;
  const _Amount(this.amount, {required super.child});
  @override
  bool updateShouldNotify(_Amount oldWidget) => amount != oldWidget.amount;
}

class _AmountText extends StatelessWidget {
  const _AmountText();
  @override
  Widget build(BuildContext context) => TextRun(
    'Amount ${context.dependOnInheritedWidgetOfExactType<_Amount>()!.amount}',
  );
}

StyledPage _page(List<Widget> children, {KeyHandler? onKey}) => StyledPage(
  style: const BoxStyle(),
  onKey: onKey,
  child: StyledBox(children: children),
);

Matcher _failsWith(String words) => throwsA(
  isA<PageFailure>().having(
    (failure) => failure.message,
    'message',
    contains(words),
  ),
);

void _nothing() {}

void main() {
  PageDriver open(
    Widget child, {
    double width = 1280,
    bool hovers = true,
    bool isApple = false,
    PlatformServices? services,
    SlotRegistry<Widget>? slots,
    bool Function(String, String)? confirm,
  }) {
    final PageDriver page = PageDriver(
      child,
      width: width,
      hovers: hovers,
      isApple: isApple,
      services: services,
      slots: slots,
      confirm: confirm,
    );
    addTearDown(page.dispose);
    return page;
  }

  group('The tree', () {
    test('should call a state in the order of the hosts', () {
      final List<String> log = [];
      List<String> taken() {
        final List<String> taken = log.toList();
        log.clear();
        return taken;
      }

      final PageDriver page = PageDriver(
        probeTree(['a', 'b'], log, ArcaneTheme.shadcn),
      );
      expect(taken(), ['init a', 'dependencies a', 'init b', 'dependencies b']);

      page.button(RegExp('^a')).tap();
      page.show(probeTree(['b', 'a'], log, ArcaneTheme.shadcn));
      expect(taken(), ['update b', 'update a']);
      expect(page.button(RegExp('^a')).name, 'a 1 ShadCN');

      page.show(probeTree(['b'], log, ArcaneTheme.studio));
      expect(taken().toSet(), {'update b', 'dependencies b', 'dispose a'});
      page.dispose();
      expect(taken(), ['dispose b']);
    });

    test('should leave a child alone that is the same object', () {
      const Widget still = _AmountText();
      int amount = 1;
      late void Function(VoidCallback) set;
      final PageDriver page = open(
        _Live((context, setState) {
          set = setState;
          return _Amount(amount, child: still);
        }),
      );
      expect(
        page.buildsDuring(() => page.run(() => set(() {}))).of<_AmountText>(),
        0,
      );
      page.run(() => set(() => amount = 2));
      page.text('Amount 2').mustExist();
    });

    test('should refuse a change of what lies outside of a build', () {
      late void Function(VoidCallback) set;
      final PageDriver page = open(const TextRun('Before'));
      expect(
        () => page.show(
          Builder(
            builder: (_) => Column(
              children: [
                const TextRun('zero'),
                _Live((context, setState) {
                  set = setState;
                  return const TextRun('first');
                }),
                _Live((context, _) {
                  set(() {});
                  return const TextRun('second');
                }),
              ],
            ),
          ),
        ),
        throwsStateError,
      );
    });

    test('should tell a layout about the window and about a known box', () {
      final PageDriver page = open(
        _page([
          StyledBox(
            id: 'side',
            children: [
              LayoutBuilder(
                builder: (_, bounds) => TextRun('${bounds.maxWidth.round()}'),
              ),
            ],
          ),
        ]),
      );
      page.text('1280').mustExist();
      page.resize(390, 800);
      page.text('390').mustExist();
      page.place('side', const BoxArea(0, 0, 200, 800));
      page.text('200').mustExist();
    });

    test('should show a slot by its fallback or by a drawing of the test', () {
      const Slot<int> slot = Slot<int>('chart');
      const Widget chart = PlatformSlot<int>(
        slot,
        3,
        fallback: TextRun('No chart'),
      );
      open(chart).text('No chart').mustExist();
      final SlotRegistry<Widget> slots = SlotRegistry<Widget>()
        ..register<int>(slot, (points) => TextRun('$points points'));
      open(chart, slots: slots).text('3 points').mustExist();
    });

    test('should run the scenario of the hosts', () async {
      final List<int> changes = [];
      await exerciseGuide(_DriverOf(open(GuideProbe(changes))));
      expect(changes, [1]);
    });
  });

  group('Time', () {
    test('should stand still until the test moves it', () {
      final List<String> log = [];
      late void Function(VoidCallback) set;
      int count = 0;
      final PageDriver page = open(
        _Live((context, setState) {
          set = setState;
          return TextRun('$count');
        }),
      );
      page.run(() {
        Timer(const Duration(milliseconds: 200), () => log.add('late'));
        Timer(const Duration(milliseconds: 100), () => set(() => count++));
        scheduleMicrotask(() => log.add('task'));
        Timer.run(() => log.add('at once'));
      });
      expect(log, ['task', 'at once']);
      expect(page.waitingTimers, 2);
      page.pump(const Duration(milliseconds: 100));
      page.text('1').mustExist();
      expect(log, ['task', 'at once']);
      page.pump(const Duration(milliseconds: 100));
      expect(log.last, 'late');
    });

    test('should draw 60 frames in a second', () {
      final PageDriver page = open(_page(const []));
      int frames = 0;
      final VoidCallback stop = page.window.everyFrame((_) => frames++);
      page.pump(const Duration(seconds: 1));
      expect(frames, inInclusiveRange(59, 60));
      page.run(stop);
      expect(page.waitingTimers, 0);
    });

    test('should wait for real work', () async {
      String words = 'Reading';
      late void Function(VoidCallback) set;
      final PageDriver page = open(
        _Live((context, setState) {
          set = setState;
          return TextRun(words);
        }),
      );
      page.run(() async {
        final String read = await File('pubspec.yaml').readAsString();
        set(() => words = read.split('\n').first);
      });
      await page.until(() => page.text('name: arcane_ui_test').exists);
      await expectLater(
        page.until(() => false, within: const Duration(milliseconds: 5)),
        _failsWith('within 5 ms'),
      );
    });
  });

  group('Conditions', () {
    test('should follow the window, the pointer and the reader', () {
      final PageDriver page = open(
        _page([
          const StyledBox(
            styles: [
              BoxStyle(
                on: [
                  BoxOn(WindowAtMost(600), BoxStyle(display: BoxDisplay.none)),
                ],
              ),
            ],
            children: [TextRun('Wide')],
          ),
          const StyledBox(
            groups: ['row'],
            children: [
              TextRun('Row'),
              StyledBox(
                styles: [
                  BoxStyle(
                    visible: false,
                    on: [
                      BoxOn(
                        GroupIs('row', BoxState.hovered),
                        BoxStyle(visible: true),
                      ),
                    ],
                  ),
                ],
                children: [TextRun('Tools')],
              ),
            ],
          ),
          const StyledBox(
            styles: [
              BoxStyle(
                display: BoxDisplay.none,
                on: [
                  BoxOn(
                    DeviceIs(BoxDevice.reducedMotion),
                    BoxStyle(display: BoxDisplay.block),
                  ),
                ],
              ),
            ],
            children: [TextRun('Calm')],
          ),
        ]),
      );
      page.text('Wide').mustExist();
      page.resize(500, 800);
      page.text('Wide').mustBeGone();

      page.text('Tools').mustBeGone();
      page.text('Row').hover();
      page.text('Tools').mustExist();
      page.leave();
      page.text('Tools').mustBeGone();

      page.text('Calm').mustBeGone();
      page.appear((
        brightness: Brightness.light,
        highContrast: false,
        reduceMotion: true,
      ));
      page.text('Calm').mustExist();
    });
  });

  group('Names', () {
    test('should come from where a browser takes them', () {
      final PageDriver page = open(
        _page([
          const StyledBox(
            tag: BoxTag.span,
            id: 'given',
            children: [TextRun('Given')],
          ),
          const StyledBox(
            tag: BoxTag.button,
            semantics: BoxSemantics(labelledBy: 'given', label: 'Label'),
            children: [TextRun('Text')],
          ),
          const StyledBox(
            tag: BoxTag.button,
            title: 'Title',
            semantics: BoxSemantics(label: 'Label'),
            children: [TextRun('Text')],
          ),
          const StyledBox(
            tag: BoxTag.button,
            title: 'Title',
            children: [
              TextRun('Two '),
              StyledBox(tag: BoxTag.span, children: [TextRun('words')]),
              StyledBox(
                tag: BoxTag.span,
                semantics: BoxSemantics(hidden: true),
                children: [TextRun('unsaid')],
              ),
            ],
          ),
          const StyledBox(
            tag: BoxTag.button,
            title: 'Title',
            children: [
              StyledDrawing(['M0 0']),
            ],
          ),
          const StyledBox(
            tag: BoxTag.label,
            labelFor: 'mail',
            children: [TextRun('Mail')],
          ),
          const StyledField(id: 'mail', placeholder: 'you@example.com'),
          const StyledField(placeholder: 'Search'),
        ]),
      );
      expect(
        [for (final PageFind button in page.button().all) button.name],
        ['Given', 'Label', 'Two words', 'Title'],
      );
      expect(
        [for (final PageFind field in page.field().all) field.name],
        ['Mail', 'Search'],
      );
    });
  });

  group('Keys', () {
    test('should do what a browser does with them', () {
      final List<String> log = [];
      final PageDriver page = open(
        _page(
          [
            StyledBox(
              tag: BoxTag.button,
              onTap: () => log.add('button'),
              children: const [TextRun('Button')],
            ),
            const StyledBox(
              tag: BoxTag.a,
              href: 'https://example.com/',
              children: [TextRun('Link')],
            ),
            StyledField(
              semantics: const BoxSemantics(label: 'Name'),
              value: 'Ada',
              onChanged: log.add,
              onSubmitted: (name) => log.add('sent $name'),
            ),
          ],
          onKey: (press) {
            if (press.key != BoxKey.other) return false;
            log.add(
              'page ${press.character}${press.control ? ' with Ctrl' : ''}',
            );
            return press.control;
          },
        ),
      );
      page.press('Tab');
      expect(page.focused.name, 'Button');
      page
        ..press('Enter')
        ..press('Space')
        ..press('Tab')
        ..press('Space')
        ..press('Enter');
      expect(log, ['button', 'button']);
      expect(page.window.opened, ['https://example.com/']);
      log.clear();

      // The Tab key selects what a field holds.
      page
        ..press('Tab')
        ..press('b')
        ..press('Backspace')
        ..press('Control+k');
      expect(log, ['page b', 'b', '', 'page k with Ctrl']);
      page.press('Shift+Tab');
      expect(page.focused.name, 'Link');
      expect(() => page.press('Return'), throwsArgumentError);
      expect(() => page.press('Ctrl+a'), throwsArgumentError);
    });

    test('should edit a text like a field does', () {
      String text = 'one two';
      final PageDriver page = open(
        _Live(
          (context, setState) => _page([
            StyledField(
              semantics: const BoxSemantics(label: 'Text'),
              value: text,
              onChanged: (next) => setState(() => text = next),
            ),
          ]),
        ),
        isApple: true,
      );
      final PageFind field = page.field('Text')..tap();
      page
        ..press('Shift+ArrowLeft')
        ..press('Shift+ArrowLeft')
        ..press('Mod+c')
        ..press('Home')
        ..press('Mod+v');
      expect(field.value, 'woone two');
      expect(page.window.clipboard, 'wo');
      field.edit('new');
      expect(text, 'new');
      field.type('er');
      expect(text, 'newer');
      field.clear();
      expect(text, '');
      page.press('Mod+z');
      expect(text, 'newer');
      page.press('Mod+z');
      expect(text, 'new');
      page.press('Shift+Mod+z');
      expect(text, 'newer');
    });

    test('should go through the stops and past what takes no focus', () {
      final PageDriver page = open(
        _page([
          const StyledBox(tag: BoxTag.button, children: [TextRun('First')]),
          const StyledBox(
            tag: BoxTag.button,
            disabled: true,
            children: [TextRun('Off')],
          ),
          const StyledBox(
            tag: BoxTag.button,
            tabIndex: -1,
            children: [TextRun('Passed over')],
          ),
          const StyledBox(
            inert: true,
            children: [
              StyledBox(tag: BoxTag.button, children: [TextRun('Inert')]),
            ],
          ),
          const StyledBox(
            tag: BoxTag.button,
            id: 'last',
            children: [TextRun('Last')],
          ),
        ]),
      );
      page
        ..press('Tab')
        ..press('Tab');
      expect(page.focused.name, 'Last');
      page.press('Tab');
      expect(page.focused.exists, isFalse);
      page.run(() => page.window.focus('last'));
      expect(page.focused.name, 'Last');
    });

    test('should stay in a menu whose trigger only the focus showed', () {
      const BoxStyle shown = BoxStyle(visible: true);
      final PageDriver page = open(
        _page([
          StyledBox(
            groups: const ['row'],
            children: [
              const StyledBox(tag: BoxTag.button, children: [TextRun('Row')]),
              StyledBox(
                styles: const [
                  BoxStyle(
                    visible: false,
                    on: [
                      BoxOn(GroupIs('row', BoxState.focusWithin), shown),
                      BoxOn(GroupIs('row', BoxState.hovered), shown),
                    ],
                  ),
                ],
                children: [
                  IconButtonMenu(
                    icon: ArcaneIcon.ellipsis,
                    semanticLabel: 'More',
                    items: const [
                      MenuItemAction(label: 'Delete', onSelect: _nothing),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ]),
      );
      page.button('Row').focus();
      page.button('More')
        ..focus()
        ..press('Enter');
      expect(page.menuItem('Delete').isFocused, isTrue);
    });
  });

  group('The pointer', () {
    test('should tap, press long and ask for a menu', () {
      final List<String> log = [];
      Widget box() => _page([
        StyledBox(
          onMenu: (_) => log.add('menu'),
          children: [
            StyledBox(
              tag: BoxTag.button,
              onTap: () => log.add('tap'),
              onHeldTap: (held) => log.add(held.shift ? 'shift' : 'other'),
              children: const [TextRun('Row')],
            ),
          ],
        ),
      ]);
      final PageDriver mouse = open(box());
      mouse.button('Row')
        ..tap()
        ..tap(shift: true)
        ..secondaryTap()
        ..press('ContextMenu')
        ..press('Shift+F10');
      expect(log, ['tap', 'shift', 'menu', 'menu', 'menu']);
      log.clear();

      final PageDriver finger = open(box(), hovers: false);
      finger.button('Row')
        ..tap()
        ..longPress();
      expect(log, ['tap', 'menu']);
      expect(finger.button('Row').hover, _failsWith('no mouse'));
    });

    test('should drag a box that taps as well', () {
      final List<String> log = [];
      final PageDriver page = open(
        _page([
          StyledBox(
            tag: BoxTag.button,
            id: 'card',
            onTap: () => log.add('tap'),
            drag: BoxDrag(
              onMove: (spot) {
                if (spot.drags) log.add('${spot.x.round()}');
              },
              onRelease: (spot) => log.add(
                spot == null
                    ? 'lost'
                    : spot.drags
                    ? 'dropped at ${spot.x.round()}'
                    : 'let go',
              ),
            ),
            children: const [TextRun('Card')],
          ),
          const StyledBox(id: 'bin', children: [TextRun('Bin')]),
        ]),
      );
      final PageFind card = page.button('Card');
      card.tap();
      expect(log, ['let go', 'tap']);
      log.clear();

      page
        ..place('card', const BoxArea(0, 0, 100, 40))
        ..place('bin', const BoxArea(200, 0, 100, 40));
      card.dragTo(page.byId('bin'));
      expect(log.last, 'dropped at 250');
      expect(log, isNot(contains('tap')));
      log.clear();

      card.grab()
        ..moveBy(20, 0)
        ..cancel();
      expect(log.last, 'lost');
    });

    test('should leave the page with Tab at both of its ends', () {
      final PageDriver page = PageDriver(
        StyledPage(
          style: const BoxStyle(),
          child: StyledBox(id: 'only', tag: BoxTag.button, onTap: () {}),
        ),
      );
      addTearDown(page.dispose);
      for (final String key in ['Tab', 'Shift+Tab']) {
        page.press(key);
        expect(page.byId('only').isFocused, isTrue);
        page.press(key);
        expect(page.byId('only').isFocused, isFalse);
      }
    });

    test('should drop files where the page takes them', () {
      final List<String> dropped = [];
      final PageDriver page = open(
        _Live((context, setState) {
          return _page([const _FileTaker()]);
        }),
      );
      page.hoverFiles(true);
      page.text('Let go to add').mustExist();
      page.dropFiles([
        PageFile.memory('pack/a.json', Uint8List.fromList([123, 125])),
      ]);
      page.text('pack/a.json').mustExist();
      expect(dropped, isEmpty);
      expect(
        () => open(_page(const [])).dropFiles(const []),
        _failsWith('Nothing on the page takes files'),
      );
    });
  });

  group('The computer', () {
    test('should answer for files, the clipboard and questions', () {
      final List<String> log = [];
      final PageDriver page = open(
        Builder(
          builder: (context) => Column(
            children: [
              Button(
                label: 'Open',
                onPressed: () async {
                  final Result<List<PageFile>> picked = await Files.of(context)
                      .pick();
                  log.add(picked.value?.single.name ?? picked.status.name);
                },
              ),
              Button(
                label: 'Export',
                onPressed: () =>
                    Files.of(context)
                        .save('notes.txt', Uint8List.fromList([65])),
              ),
              Button(
                label: 'Reset',
                onPressed: () async =>
                    log.add('${await context.confirm('Reset?', 'Everything')}'),
              ),
            ],
          ),
        ),
        confirm: (title, message) => false,
      );
      page.button('Open').tap();
      page.desk.picks.add([PageFile.memory('a.txt', Uint8List(0))]);
      page.button('Open').tap();
      page.button('Export').tap();
      page.button('Reset').tap();
      expect(log, ['cancelled', 'a.txt', 'false']);
      expect(page.desk.saved.single.name, 'notes.txt');
      expect(page.messages, ['Reset?\nEverything']);
    });
  });

  group('A failure', () {
    test('should name what was looked for and show the page', () {
      final PageDriver page = open(
        const Column(
          children: [
            Button(label: 'Save', disabled: true),
            Button(label: 'Copy', onPressed: _nothing),
            Button(label: 'Copy', onPressed: _nothing),
          ],
        ),
      );
      expect(page.button('Load').tap, _failsWith('button "Load"'));
      expect(page.button('Load').tap, _failsWith('button "Save" (disabled)'));
      expect(page.button('Save').tap, _failsWith('it is disabled'));
      expect(page.button('Copy').tap, _failsWith('2 elements are'));
      expect(page.button('Copy').mustBeGone, _failsWith('should not be'));
      page.button('Copy').first.tap();
      expect(page.button('Copy').last.isFocused, isFalse);
      expect(
        page.dialog('Ask').button('Copy').tap,
        _failsWith('button "Copy" in dialog "Ask"'),
      );
    });

    test('should list what a screen reader stumbles over', () {
      final PageDriver page = open(
        _page([
          const StyledBox(tag: BoxTag.button, id: 'twin'),
          const StyledBox(
            id: 'twin',
            semantics: BoxSemantics(describedBy: 'nobody'),
          ),
          const StyledField(id: 'mail'),
        ]),
      );
      expect(page.faults, hasLength(4));
      expect(page.mustBeSound, _failsWith('"twin" is on several elements'));
      expect(page.mustBeSound, _failsWith('"nobody" with describedBy'));
      expect(page.mustBeSound, _failsWith('textbox = "" has no name'));
    });
  });
}

/// Shows the files that are over it or were let go on it.
class _FileTaker extends StatefulWidget {
  const _FileTaker();
  @override
  State<_FileTaker> createState() => _FileTakerState();
}

class _FileTakerState extends State<_FileTaker> {
  VoidCallback? _stop;
  String _words = '';

  @override
  void didChangeDependencies() {
    _stop ??= PageWindow.of(context).onFiles(
      onHover: (over) => setState(() => _words = over ? 'Let go to add' : ''),
      onDrop: (files) => setState(() => _words = files.single.path),
    );
  }

  @override
  void dispose() {
    _stop?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextRun(_words);
}
