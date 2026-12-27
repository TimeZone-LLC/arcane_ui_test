import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/fake_time.dart';
import 'package:arcane_ui_test/src/driver/focus.dart';
import 'package:arcane_ui_test/src/driver/look.dart';
import 'package:arcane_ui_test/src/driver/names.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/pointer.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';
import 'package:arcane_ui_test/src/driver/tree.dart';
import 'package:arcane_ui_test/src/driver/window.dart';

/// A menu, hint or popover over the page that a press beside it may close.
final class PageLayer {
  final PageRef root;

  /// Runs for a press or the focus outside of [root].
  final void Function({required bool byPress}) onOutside;

  /// Runs for Escape, with the focus [within] the root or elsewhere, and
  /// returns whether it took the key.
  final bool Function({required bool within})? onEscape;
  const PageLayer(this.root, {required this.onOutside, this.onEscape});
}

/// Everything around the widgets of one page in memory.
final class PageHost {
  static const int _limit = 1000;

  final FakeTime time = FakeTime();
  final PlatformServices services;
  final SlotRegistry<Widget>? slots;
  final bool Function(String title, String message) answer;
  final MemoryHistory history;
  final List<String> messages = [];
  late final PageTree tree = PageTree(this);
  late final PageLook look = PageLook(this);
  late final PageNames names = PageNames(this);
  late final PageFocus focus = PageFocus(this);
  late final PagePointer pointer = PagePointer(this);
  late final MemoryWindow window;

  SystemAppearance appearance;
  final Set<PageElement> appearanceReaders = {};

  /// The open dialogs that keep the reader from the page, the last one on top.
  final List<PageRef> modals = [];
  final List<PageLayer> layers = [];

  final List<VoidCallback> _after = [];
  int _names = 0;

  PageHost({
    required this.services,
    required this.slots,
    required this.answer,
    required this.history,
    required this.appearance,
  });

  Future<bool> confirm(String title, String message) async {
    messages.add('$title\n$message');
    return answer(title, message);
  }

  /// An id for an element that the app has given none.
  String get newId => 'arcane-${++_names}';

  void show(Widget child) =>
      act(() => tree.show(_Page(this, Routes(history: history, child: child))));

  void afterBuild(VoidCallback callback) => _after.add(callback);

  void appear(SystemAppearance next) => act(() {
    appearance = next;
    look.stale = true;
    for (final PageElement element in appearanceReaders.toList()) {
      element.changedAround = true;
      tree.ask(element);
    }
  });

  /// Runs what a reader does and everything that follows from it at once.
  T act<T>(T Function() body) {
    final T result = time.zone.run(body);
    time.elapse(Duration.zero, settle);
    return result;
  }

  void elapse(Duration step) => time.elapse(step, settle);

  /// Builds until nothing waits any more but timers.
  void settle() {
    int rounds = 0;
    while (true) {
      if (++rounds > _limit) {
        throw StateError('The page never comes to rest');
      }
      time.runTasks();
      if (tree.isDirty) {
        time.zone.run(() {
          tree.flush();
          focus.repair();
        });
        continue;
      }
      if (_after.isEmpty) break;
      final List<VoidCallback> due = _after.toList();
      _after.clear();
      time.zone.run(() {
        for (final VoidCallback callback in due) {
          callback();
        }
      });
    }
    time.zone.run(window.lookAround);
    time.runTasks();
    if (tree.isDirty || _after.isNotEmpty) settle();
  }

  /// A press at [node], or beside everything if it is null.
  void pressOutside(PageNode? node, {required bool byPress}) {
    for (final PageLayer layer in layers.toList()) {
      if (layers.contains(layer) && layer.root.node?.contains(node) != true) {
        layer.onOutside(byPress: byPress);
      }
    }
  }

  void close() {
    time.zone.run(tree.close);
    settle();
  }

  static PageHost of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Page>()!.host;
}

class _Page extends InheritedWidget with DriverPart {
  final PageHost host;
  const _Page(this.host, Widget child) : super(child: child);
  @override
  bool updateShouldNotify(_Page oldWidget) => host != oldWidget.host;
}
