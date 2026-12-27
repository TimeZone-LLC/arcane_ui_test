import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

final ArcaneTheme _theme = workbenchTheme(
  'Files',
  WorkAccent.sky,
).preferences(dark: true);

class _Files extends StatefulWidget {
  final bool drawer, open;
  const _Files({this.drawer = false, this.open = true});
  @override
  State<_Files> createState() => _FilesState();
}

class _FilesState extends State<_Files> {
  late bool _drawer = widget.drawer;
  String _file = 'one.txt';

  @override
  Widget build(BuildContext context) => WorkPage(
    theme: _theme,
    child: WorkFrame(
      toolbar: StyledBox(
        id: 'files',
        tag: BoxTag.button,
        onTap: () => setState(() => _drawer = !_drawer),
        children: const [TextRun('Files')],
      ),
      side: WorkPane(
        label: 'Files',
        drawer: _drawer,
        open: widget.open,
        opener: 'files',
        onDrawer: (open) => setState(() => _drawer = open),
        child: WorkList(
          label: 'Files',
          children: [
            for (final String file in ['one.txt', 'two.txt'])
              WorkRow(
                id: file,
                name: file,
                active: file == _file,
                tools: [Button(label: 'Copy $file', onPressed: () {})],
                onTap: () => setState(() {
                  _file = file;
                  _drawer = false;
                }),
              ),
          ],
        ),
      ),
      content: StyledBox.text('Content of $_file'),
    ),
  );
}

/// A page with notices that their buttons take away.
class _Notices extends StatefulWidget {
  const _Notices();
  @override
  State<_Notices> createState() => _NoticesState();
}

class _NoticesState extends State<_Notices> {
  final List<String> _left = ['Lost', 'Old'];
  bool _asks = false;

  @override
  Widget build(BuildContext context) => WorkPage(
    theme: _theme,
    child: WorkFrame(
      toolbar: const WorkBar(),
      notice: WorkNotices([
        for (final String id in _left)
          WorkNotice(
            id: id,
            tone: WorkTone.warning,
            text: id,
            actions: [
              WorkAction('Fix $id', () => setState(() => _left.remove(id))),
              if (id == 'Lost')
                WorkAction('Name it', () {
                  setState(() {
                    _left.remove(id);
                    _asks = true;
                  });
                }),
            ],
          ),
      ]),
      content: _asks
          ? const StyledField(
              autofocus: true,
              semantics: BoxSemantics(label: 'Name'),
            )
          : const TextRun('Work'),
    ),
  );
}

void main() {
  late PageDriver page;
  void open({double width = 390, bool hovers = false, bool drawer = false}) {
    page = PageDriver(
      _Files(drawer: drawer),
      width: width,
      hovers: hovers,
    );
    addTearDown(page.dispose);
  }

  test('should keep the tools of a closed drawer out of reach', () {
    open();
    page.button('Copy one.txt').mustBeGone();
    page.button('Files').tap();
    page.pump(const Duration(seconds: 1));
    page.button('Copy one.txt').mustExist();
    page.resize(1280, 800);
    page.button('Copy one.txt').mustExist();
    page.resize(390, 800);
    page.button('Copy one.txt').mustBeGone();
  });

  test('should give the focus to the opener after a choice in the drawer', () {
    open(hovers: true);
    page.button('Files').focus();
    page.press('Enter');
    page.pump(const Duration(seconds: 1));
    expect(page.focused.name, 'one.txt');
    page.press('ArrowDown');
    page.press('Enter');
    page.pump(const Duration(seconds: 1));
    page.text('Content of two.txt').mustExist();
    expect(page.focused.name, 'Files');
  });

  test('should give the focus to the work when a shortcut hides a column', () {
    open(width: 1280, hovers: true);
    page.button('two.txt').focus();
    page.show(const _Files(open: false));
    page.pump(const Duration(seconds: 1));
    expect(page.focused.id, WorkFrame.workId);
  });

  test('should follow a box before it is on the page', () {
    PageWindow? window;
    Widget at(List<Widget> children) => WorkPage(
      theme: _theme,
      child: StyledBox(
        children: [
          Builder(
            builder: (context) {
              window = PageWindow.of(context);
              return const StyledBox();
            },
          ),
          ...children,
        ],
      ),
    );
    page = PageDriver(at(const []));
    addTearDown(page.dispose);
    final List<bool> sights = [];
    int sizes = 0;
    window!
      ..watch('box', sights.add)
      ..onSize('box', () => sizes++);
    page.pump(const Duration(seconds: 1));
    expect(sights, isEmpty);
    page.show(at(const [StyledBox(id: 'box')]));
    page.byId('box').place(const BoxArea(0, 0, 100, 20));
    page.pump(const Duration(seconds: 1));
    expect(sights, [true]);
    expect(sizes, greaterThan(0));
    expect(window!.holdsFocus('box'), isFalse);
    page.byId('box').focus();
    expect(window!.holdsFocus('box'), isTrue);
  });

  test('should leave the work alone where the column stands beside it', () {
    open(width: 1280, hovers: true, drawer: true);
    page.text('Content of one.txt').mustExist();
    page.button('two.txt').tap();
    page.text('Content of two.txt').mustExist();
    expect(page.focused.name, 'two.txt');
  });

  test('a dialog should start at the chosen one of its tabs', () {
    page = PageDriver(
      WorkPage(
        theme: _theme,
        child: ArcaneDialog(
          title: 'Settings',
          isOpen: true,
          showCloseButton: false,
          onClose: () {},
          child: WorkTabs<int>(
            id: 'part',
            label: 'Part',
            tabs: const [WorkTab(0, 'Files'), WorkTab(1, 'Look')],
            selected: 1,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    addTearDown(page.dispose);
    expect(page.role('tab', 'Look').isFocused, isTrue);
  });

  group('Escape over a drawer', () {
    final Map<String, Widget> popups = {
      'popover': WorkPopover(
        trigger: const Button(label: 'Open'),
        label: 'Grid',
        builder: (close) => Button(label: 'Inside', onPressed: close),
      ),
      'menu': ArcaneDropdownMenu(
        trigger: const Button(label: 'Open'),
        items: [MenuItemAction(label: 'Copy', onSelect: () {})],
      ),
    };
    void openOver(String popup, {VoidCallback? onClosed}) {
      page = PageDriver(
        WorkPage(
          theme: _theme,
          child: WorkFrame(
            toolbar: const WorkBar(),
            side: WorkPane(
              label: 'Files',
              drawer: true,
              coversBelow: 1200,
              onDrawer: (_) => onClosed?.call(),
              child: StyledBox(
                children: [
                  popups[popup]!,
                  const Button(id: 'rest', label: 'Rest'),
                ],
              ),
            ),
            content: const TextRun('Work'),
          ),
        ),
        width: 1000,
      );
      addTearDown(page.dispose);
      page.button('Open').tap();
    }

    for (final String popup in popups.keys) {
      for (final bool stays in [true, false]) {
        test('should close the $popup first, focus on its button: $stays', () {
          int closed = 0;
          openOver(popup, onClosed: () => closed++);
          final PageFind inside = popup == 'menu'
              ? page.menuItem('Copy')
              : page.button('Inside');
          inside.mustExist();
          stays ? page.button('Open').focus() : page.host.focus.give(null);
          page.press('Escape');
          inside.mustBeGone();
          expect(closed, 0);
          page.press('Escape');
          expect(closed, 1);
        });
      }
    }

    test('should leave a drawer alone under a dialog', () {
      int closed = 0;
      page = PageDriver(
        WorkPage(
          theme: _theme,
          overlays: const [
            ArcaneDialog(isOpen: true, title: 'Wait', escapeCloses: false),
          ],
          child: WorkFrame(
            toolbar: const WorkBar(),
            side: WorkPane(
              label: 'Files',
              drawer: true,
              onDrawer: (_) => closed++,
              child: const TextRun('one.txt'),
            ),
            content: const TextRun('Work'),
          ),
        ),
        width: 390,
      );
      addTearDown(page.dispose);
      page.host.focus.give(null);
      page.press('Escape');
      expect(closed, 0);
    });
  });

  group('a notice that goes away', () {
    setUp(() {
      page = PageDriver(const _Notices());
      addTearDown(page.dispose);
    });

    test('should leave the focus with the work', () {
      page.button('Fix Lost').focus();
      page.press('Enter');
      page.pump(const Duration(seconds: 1));
      expect(page.focused.id, WorkFrame.workId);
      page.button('Fix Old').focus();
      page.press('Enter');
      expect(page.focused.id, WorkFrame.workId);
      page.pump(const Duration(seconds: 1));
      expect(page.focused.id, WorkFrame.workId);
    });

    test('should not take the focus from what the app gave it to', () {
      page.button('Name it').focus();
      page.press('Enter');
      page.pump(const Duration(seconds: 1));
      expect(page.focused.name, 'Name');
    });
  });
}
