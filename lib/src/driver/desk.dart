import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';

/// The computer of the reader, as far as the services of a platform reach it.
final class PageDesk {
  /// What the reader picks in the next windows for files, one list for each
  /// window. Without one the reader picks nothing.
  final List<List<PageFile>> picks = [];

  /// The files that the page has given to the reader.
  final List<SharedFile> saved = [];

  /// What the page has kept, by its key.
  final Map<String, String> store = {};

  Result<List<PageFile>> _pick() => picks.isEmpty
      ? const Result<List<PageFile>>.problem(ServiceStatus.cancelled)
      : Result<List<PageFile>>.success(picks.removeAt(0));

  Result<void> _save(SharedFile file) {
    saved.add(file);
    return const Result<void>.success(null);
  }

  /// The services of the test, with one in memory for each that is missing.
  PlatformServices serve(PlatformServices? own, PageHost Function() host) {
    final PlatformServices services = own?.scoped() ?? PlatformServices();
    void add<I, O>(Operation<I, O> operation, Result<O> Function(I) answer) {
      if (!services.supports(operation)) services.register(operation, answer);
    }

    add(Operation.read, (key) => Result.success(store[key]));
    add(Operation.write, (entry) {
      store[entry.key] = entry.value;
      return const Result<void>.success(null);
    });
    add(Operation.copy, (text) {
      if (!host().window.copies) {
        return const Result<void>.problem(ServiceStatus.permissionDenied);
      }
      host().window.clipboard = text;
      return const Result<void>.success(null);
    });
    add(
      Operation.paste,
      (_) => switch (host().window.clipboard) {
        final String text => Result.success(text),
        null => const Result<String>.problem(ServiceStatus.unavailable),
      },
    );
    add(Operation.open, (address) {
      host().window.opened.add('$address');
      return const Result<void>.success(null);
    });
    add(Operation.save, _save);
    add(Files.saving, _save);
    add(Files.choosing, (_) => _pick());
    add(Files.choosingFolder, (_) => _pick());
    add(
      Operation.pick,
      (_) => switch (_pick()) {
        Result<List<PageFile>>(value: [final PageFile file, ...]) =>
          Result<SharedFile>.success(file),
        _ => const Result<SharedFile>.problem(ServiceStatus.cancelled),
      },
    );
    return services;
  }
}
