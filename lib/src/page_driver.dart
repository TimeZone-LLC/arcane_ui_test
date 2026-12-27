import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/checks.dart';
import 'package:arcane_ui_test/src/driver/desk.dart';
import 'package:arcane_ui_test/src/driver/find.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/keys.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/window.dart';

export 'package:arcane_ui_test/src/driver/desk.dart' show PageDesk;
export 'package:arcane_ui_test/src/driver/find.dart'
    show PageFailure, PageFind, PageGrip, PageSearch;
export 'package:arcane_ui_test/src/driver/window.dart' show MemoryWindow;

/// A page in memory that a test uses as a person does.
///
/// It builds widgets in the order of the hosts and draws every control with
/// the roles, names, keys and focus that the web host gives it. There is no
/// layout: see [place] for what asks where a box is.
///
/// Time stands still until [pump] moves it, and only what runs through the
/// driver follows it. Code of the test that starts timers or changes the state
/// of a widget from outside belongs into [run].
final class PageDriver extends PageSearch {
  final PageDesk desk = PageDesk();
  late final PageHost _host;

  /// Mounts [child] in a window of [width] by [height]. With [hovers] it has a
  /// mouse and else a finger.
  ///
  /// The [services] of the test come before those in memory, see [desk].
  /// Without [slots] each [PlatformSlot] shows its fallback. The [confirm]
  /// answers the questions of the platform, all with yes if it is missing.
  ///
  /// The [history] is the one that the app itself uses, such as that of a host
  /// in memory. A link to `#/shop` then opens `/shop` in it, [back] goes back
  /// in it, and the address of the [window] keeps up, as in a browser.
  PageDriver(
    Widget child, {
    double width = 1280,
    double height = 800,
    bool hovers = true,
    bool isApple = false,
    SystemAppearance appearance = defaultAppearance,
    Uri? address,
    MemoryHistory? history,
    Map<String, String>? remembered,
    PlatformServices? services,
    SlotRegistry<Widget>? slots,
    bool Function(String title, String message)? confirm,
  }) {
    final Uri at = address ?? Uri.parse('https://page.test/');
    _host = PageHost(
      services: desk.serve(services, () => _host),
      slots: slots,
      answer: confirm ?? (_, _) => true,
      history:
          history ??
          MemoryHistory(
            Uri(
              path: at.path.isEmpty ? '/' : at.path,
              query: at.hasQuery ? at.query : null,
              fragment: at.hasFragment ? at.fragment : null,
            ),
          ),
      appearance: appearance,
    );
    _host.window = MemoryWindow(
      _host,
      width: width,
      height: height,
      hovers: hovers,
      isApple: isApple,
      remembered: remembered ?? {},
      address: at,
    );
    if (history != null) window.joinHistory();
    _host.show(child);
  }

  @override
  PageHost get host => _host;

  @override
  Iterable<PageNode> get searched {
    _host.look.refresh();
    return _host.look.nodes;
  }

  @override
  String get scopeName => '';

  /// The window that the widgets see, with its clipboard, its addresses and
  /// the places of the boxes.
  MemoryWindow get window => _host.window;

  /// The notes and questions that the page has given to the platform.
  List<String> get messages => _host.messages;

  // Building

  /// Puts another widget at the root. One of the same type and key updates
  /// what is there.
  void show(Widget child) => _host.show(child);

  /// Builds what has changed and, with a [step], lets that much time pass:
  /// timers ring in their order, and frames follow at 60 in a second.
  void pump([Duration step = Duration.zero]) => _host.elapse(step);

  /// Runs code of the test as if it were part of the page, and builds what it
  /// has changed.
  T run<T>(T Function() body) => _host.act(body);

  /// Lets real work go on, such as reading a file, until [holds] is true.
  Future<void> until(
    bool Function() holds, {
    Duration within = const Duration(seconds: 5),
  }) async {
    final Stopwatch watch = Stopwatch()..start();
    pump();
    while (!holds()) {
      if (watch.elapsed > within) {
        throw PageFailure.on(
          _host,
          'It has not come true within ${within.inMilliseconds} ms.',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 1));
      pump();
    }
  }

  void resize(double width, double height) =>
      _host.act(() => window.resize(width, height));

  /// Changes what the reader has set for the whole computer.
  void appear(SystemAppearance appearance) => _host.appear(appearance);

  /// How many timers wait. After [dispose] it should be none.
  int get waitingTimers => _host.time.waiting;

  void dispose() => _host.close();

  // Counting

  /// The builds since the page is there.
  PageBuilds get builds => PageBuilds._(Map.of(_host.tree.builds));

  /// The builds that [action] causes.
  PageBuilds buildsDuring(void Function() action) {
    final PageBuilds before = builds;
    action();
    return builds._since(before);
  }

  // Acting

  /// Presses keys at whatever has the focus, such as `Enter`, `a`,
  /// `Shift+Tab` or `Mod+z`. `Mod` is Cmd on an Apple computer and Ctrl
  /// elsewhere. An unknown name is an error.
  void press(String keys) => PageKeys.press(_host, keys);

  /// Types into whatever has the focus.
  void type(String words) => PageKeys.type(_host, words);

  /// The element with the focus.
  PageFind get focused =>
      found('element with the focus', () => [?_host.focus.node]);

  /// Taps beside everything, which closes menus and dialogs that allow it.
  void tapBeside() => _host.pointer.tapBeside();

  /// Takes the mouse away from the page.
  void leave() => _host.act(() => _host.pointer.rest(null));

  /// Goes back one step in the history, or returns false at the first one.
  bool back() => _host.act(window.back);

  /// Drags files from the computer over the page, or away again.
  void hoverFiles(bool over) {
    _wantsFiles();
    _host.act(() => window.hoverFiles(over));
  }

  void dropFiles(List<PageFile> files) {
    _wantsFiles();
    _host.act(() => window.dropFiles(files));
  }

  void _wantsFiles() {
    if (window.awaitsFiles) return;
    throw PageFailure.on(_host, 'Nothing on the page takes files.');
  }

  /// Says where the box with an [id] is, and how much there is in it to
  /// scroll. Whatever follows its size or place hears of it.
  void place(
    String id,
    BoxArea area, {
    double? contentWidth,
    double? contentHeight,
  }) => _host.act(
    () => window.place(
      id,
      area,
      contentWidth: contentWidth,
      contentHeight: contentHeight,
    ),
  );

  // Looking

  /// The page as a tree of roles, names and states.
  String get outline => _host.names.outline().join('\n');

  /// Everything to read on the page, one line for each block.
  String get screen => _host.names.lines().join('\n');

  /// What a person with a screen reader would stumble over: controls without a
  /// name, ids that are there twice, and references to an id that is not.
  List<String> get faults => findFaults(_host);

  /// Fails if there are any [faults].
  void mustBeSound() {
    final List<String> found = faults;
    if (found.isEmpty) return;
    throw PageFailure.on(_host, found.join('\n'));
  }
}

/// How often widgets have been built, by their type.
final class PageBuilds {
  final Map<Type, int> counts;
  const PageBuilds._(this.counts);

  int of<T extends Widget>() => counts[T] ?? 0;
  int get total => counts.values.fold(0, (sum, count) => sum + count);

  PageBuilds _since(PageBuilds before) => PageBuilds._({
    for (final MapEntry<Type, int> entry in counts.entries)
      if (entry.value - (before.counts[entry.key] ?? 0) case final int count
          when count > 0)
        entry.key: count,
  });

  /// The types with the most builds first.
  @override
  String toString() {
    final List<MapEntry<Type, int>> sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.map((entry) => '${entry.value} ${entry.key}').join(', ');
  }
}
