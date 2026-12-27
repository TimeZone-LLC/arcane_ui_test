## Getting started

A user changes the order of two records. Does the selected record keep its state, or does the selection stay in the same position? Arcane UI Test provides small screens called probes that expose behavior like this through visible labels and event logs. You can mount the same probe in Flutter and Jaspr, then use the test runner for each host.

Start with a plain Dart test for service behavior. Add these entries to the package that owns your tests. If you generated a project with the Arcane CLI, check the existing `dev_dependencies` in each host before adding packages.

```yaml
dev_dependencies:
  arcane_ui_test: 0.6.1
  test: ^1.29.0
```

Run `dart pub get` and save the next example as `test/preferences_test.dart`. The test library re-exports the core UI types, including `Operation` and `ServiceStatus`.

```dart
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:test/test.dart';

void main() {
  test('a reader keeps its chapter until the session ends', () async {
    final services = memoryServices();
    final write = await services.call(
      Operation.write,
      (key: 'chapter', value: 'Maps'),
    );
    expect(write.ok, isTrue);

    final saved = await services.call(Operation.read, 'chapter');
    expect(saved.value, 'Maps');

    final fresh = await memoryServices().call(Operation.read, 'chapter');
    expect(fresh.ok, isTrue);
    expect(fresh.value, isNull);
  });
}
```

Run `dart test test/preferences_test.dart`. If this passes, you have checked a pair of service operations without starting a browser or emulator.

## Simulate unavailable services

Each call to `memoryServices()` creates an empty preference map and registers only `Operation.read` and `Operation.write`. Reuse the same instance across rebuilds within one test. Create a new one for the next test so test order cannot change the answer.

Add this case inside the previous `main()` to separate a missing picker from a user closing an available picker.

```dart
test('missing and cancelled pickers have different outcomes', () async {
  final services = memoryServices();
  final missing = await services.call(Operation.photo, null);
  expect(missing.status, ServiceStatus.unavailable);

  services.register(
    Operation.photo,
    (_) => const Result<SharedFile>.problem(ServiceStatus.cancelled),
  );
  final dismissed = await services.call(Operation.photo, null);
  expect(dismissed.status, ServiceStatus.cancelled);
});
```

In a view test, mount the editor with an existing cover. Trigger the picker with the cancellation handler in place. Assert that the original cover is still visible and that no save action fired. Use another handler to exercise permission denial and check the explanation shown to the user.

## Use a screen without a host

`PageDriver` mounts a widget tree in memory and works with it like a person: it taps, types, drags and presses keys. The test runs with plain `dart test`. This one deletes a book in the editor from the [main guide](../arcane_ui/#build-an-editor-or-a-console) and takes it back.

```dart
test('should bring a deleted book back', () async {
  final PageDriver page = PageDriver(const ShelfEditor());
  addTearDown(page.dispose);
  page.button('Atlas').secondaryTap();
  page.menuItem('Delete').tap();
  page.dialog('Delete Atlas?').button('Delete').tap();
  await page.until(() => !page.button('Atlas').exists);
  page.button('Undo').tap();
  page.button('Atlas').mustExist();
  page.mustBeSound();
});
```

Find controls by role and name with `button`, `link`, `heading`, `field`, `tab`, `menuItem`, `dialog` or `role`. A string is the whole name and a `RegExp` any part of it. A control behind an open dialog is not found, the same as for a reader. `mustBeSound()` fails when a control has no name or an `id` stands on the page twice.

`PageDriver(child, width: 390, hovers: false)` gives the page the width of a phone and a finger. Time stands still until you call `pump`, so a dialog on its way out is there until then.

The driver has no layout. It does not know colors, wrapping or what covers what, so keep browser tests for those.

## Track state through a reorder

In a Flutter host, add `arcane_ui_test` alongside `flutter_test` under development dependencies. The host also needs `arcane_ui_flutter` as a regular dependency. Save this example as `test/reorder_test.dart` and run `flutter test test/reorder_test.dart`.

```dart
import 'package:arcane_ui_flutter/arcane_ui_flutter.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the counter follows A when rows move', (tester) async {
    final log = <String>[];
    final services = memoryServices();

    Future<void> show(List<String> ids, ArcaneTheme theme) async {
      await tester.pumpWidget(ArcaneApp(
        services: services,
        child: probeTree(ids, log, theme),
      ));
      await tester.pumpAndSettle();
    }

    await show(['A', 'B'], ArcaneTheme.shadcn);
    await tester.tap(find.text('A 0 ShadCN'));
    await tester.pump();

    await show(['B', 'A'], ArcaneTheme.ascii);
    expect(find.text('A 1 Ascii'), findsOneWidget);
    expect(log.where((event) => event == 'init A'), hasLength(1));

    await show(['B'], ArcaneTheme.ascii);
    expect(log.where((event) => event == 'dispose A'), hasLength(1));
  });
}
```

`probeTree` gives each row a `ValueKey` based on its ID. The label combines the ID, local counter and theme name. Seeing `A 1 Ascii` after the reorder checks two things at once. The counter survived the move, and the row picked up the new theme. The final assertion verifies cleanup after removal.

If the counter resets, inspect the log for a second `init A`. If the count survives but the theme stays stale, inspect `dependencies A`. Prefer assertions about the event you care about over comparing the entire log, since hosts may rebuild at different times.

## Share a scenario across hosts

A `Driver` translates three user actions into host-specific test calls. Keep the sequence of actions in a shared function, then implement the driver once per host.

```dart
import 'package:arcane_ui_test/arcane_ui_test.dart';

Future<void> saveProject(Driver driver) async {
  await driver.press('Save project');
  await driver.expectText('Enter a project name');
  await driver.edit('Project name', 'Atlas');
  await driver.press('Save project');
  await driver.expectText('Project saved');
}
```

| Driver method | Flutter implementation | Browser implementation |
| --- | --- | --- |
| `press(label)` | Find the visible control, scroll it into view, tap and pump | Locate the button by accessible name or text, click and wait for the update |
| `edit(label, value)` | Locate the labeled editor and call `enterText` | Set the field value and dispatch an input event |
| `expectText(value)` | Assert with a finder and matcher | Check the rendered content inside the active view |

The generated project includes `FlutterDriver` in `native/test/showcase_test.dart` and `BrowserDriver` in `web/test/dashboard_browser_test.dart`. These are app-specific examples. Update their field locators when you change the application.

Run `dashboardScenario(driver)` against a fresh starter dashboard to check project validation, navigation, reviewer choices and scheduling. This scenario expects the starter's labels and initial data. For an existing application, write a shorter scenario around your own workflow.

## Choose a focused probe

Use one probe to reproduce a failure before adding it to a longer scenario. Pass a mutable list to collect events wherever the probe accepts one.

| Probe | Exercise | What to inspect |
| --- | --- | --- |
| `WrapProbe(log)` | Press Next layout through eight combinations | Keyed items should retain state when direction changes |
| `GuideProbe(changes)` | Run `exerciseGuide(driver)` on the mounted guide | Open answers and disclosure content survive edition changes |
| `MissingRecordProbe(events)` | Press Show saved after the failed lookup | The saved records appear and the callback receives `#/saved` |
| `menuTriggerProbe(events)` | Open a menu around a destructive child | Opening the menu must leave the child action untouched |
| `MotionProbe(samples, controller)` | Toggle effects, then change intensity | Inspect signal samples and the field controller as the subtree pauses |

For an ongoing animation, advance a specific amount of test time and inspect the next frame. Waiting for every animation to settle can time out when an effect repeats.

## Measure frame timing

Host engines can deliver frames in batches, including reports from earlier actions. Record the last frame number before the action, then record the final number and elapsed time. Collect any delayed reports before calculating statistics.

```dart
import 'package:arcane_ui_test/arcane_ui_test.dart';

void main() {
  final reports = <FrameSample>[
    for (var n = 10; n <= 30; n++)
      (
        number: n,
        vsyncUs: n * 16000,
        buildUs: 4000,
        rasterUs: 5000,
        totalUs: n == 25 ? 21000 : 10000,
      ),
  ];
  final stats = frameStatistics(
    reports,
    afterFrame: 10,
    throughFrame: 30,
    elapsedUs: 320000,
  );
  print([stats['frames'], stats['p95Us'], stats['overBudget']]);
}
```

This prints `[20, 10000, 1]`. The window excludes frame 10 and includes frame 30. With 20 samples, the nearest-rank 95th percentile is the nineteenth sorted duration. One slow frame can escape the percentile, so track `overBudget` too.

All timing values use microseconds. The built-in counters use a fixed threshold strictly above 16,667 microseconds. For a 120 Hz display, also compare the raw samples with the shorter refresh interval. Use `intervalP95Us` for gaps between frame starts and `buildP95Us` and `rasterP95Us` to investigate where time went.

## Diagnose missing frame data

The measurement needs a nonnegative starting frame, a later ending frame, a positive elapsed time and at least two reports in the window. Check these inputs first if you see a `StateError`. Out-of-order deliveries are sorted by frame number. Gaps in frame numbers are allowed, but duplicate numbers and decreasing vsync timestamps invalidate the sample.

Use synthetic samples to test the calculation. For performance decisions, repeat the same gesture in profile mode on the device you intend to support.
