# arcane_ui_test

Shared behavior scenarios, lifecycle probes and in-memory platform services for Arcane UI adapter tests.

[Guide](https://timezone-llc.github.io/arcane_ui_test/) · [API reference](https://pub.dev/documentation/arcane_ui_test/latest/) · [pub.dev](https://pub.dev/packages/arcane_ui_test)

Implement `Driver` with your host test library. Pass it to `dashboardScenario` to exercise the starter project. Use `memoryServices()` for isolated preferences and `probeTree` to verify state identity during reordering.

Use `PageDriver` to test a screen on the Dart VM the way a person uses it. It finds controls by role and name, taps, types, presses keys and drags, and `pump` moves its timers. There is no layout, so `place` tells it where a box is when a part of the page asks.

Use `frameStatistics` to summarize batched host timings between two frame numbers. Pass the frame number observed immediately before the exercise as `afterFrame` and the last observed one as `throughFrame`. Durations and timestamps use microseconds.

Version 0.6.1 targets Dart 3.13. Use the same version of every Arcane UI package across the shared app and hosts. The 0.1.0 preview ran under Wine as a cross-compiled Windows x64 build. Version 0.6.1 has not been tested on Windows or on a physical phone.

## Development

Run the package checks from this directory.

```sh
dart pub get
dart analyze
dart test
```

[Arcane UI repositories](https://github.com/TimeZone-LLC/arcane_ui#development)
