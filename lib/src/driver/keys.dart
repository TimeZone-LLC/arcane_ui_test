import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// The keys that a test can press: single characters, and the names that a
/// browser gives to the others. `Shift+`, `Control+`, `Alt+` and `Meta+` hold
/// a key down, and `Mod+` holds the one of the platform for shortcuts, which
/// is Cmd on an Apple computer and Ctrl elsewhere.
abstract final class PageKeys {
  static const Set<String> named = {
    'ArrowUp',
    'ArrowDown',
    'ArrowLeft',
    'ArrowRight',
    'Home',
    'End',
    'PageUp',
    'PageDown',
    'Enter',
    'Space',
    'Escape',
    'Tab',
    'Delete',
    'Backspace',
    'Insert',
    'ContextMenu',
    'Shift',
    'Control',
    'Alt',
    'Meta',
  };

  static final RegExp _function = RegExp(r'^F([1-9]|1[0-9]|2[0-4])$');

  static PageKey parse(String keys, {required bool apple}) {
    // The plus itself is a key as well.
    final bool plus = keys == '+' || keys.endsWith('++');
    final List<String> parts = plus
        ? [...keys.substring(0, keys.length - 1).split('+'), '+']
        : keys.split('+');
    bool shift = false, control = false, alt = false, meta = false;
    for (final String part in parts.take(parts.length - 1)) {
      switch (part) {
        case 'Shift':
          shift = true;
        case 'Control':
          control = true;
        case 'Alt':
          alt = true;
        case 'Meta':
          meta = true;
        case 'Mod' when apple:
          meta = true;
        case 'Mod':
          control = true;
        case '' when plus:
          break;
        default:
          throw ArgumentError.value(keys, 'keys', 'No key to hold is "$part"');
      }
    }
    final String name = parts.last;
    if (name.runes.length != 1 &&
        !named.contains(name) &&
        !_function.hasMatch(name)) {
      throw ArgumentError.value(
        keys,
        'keys',
        'No key is "$name". There are single characters, F1 to F24 and '
            '${named.join(', ')}',
      );
    }
    return PageKey(
      switch (name) {
        'Space' => ' ',
        // With Shift the keyboard sends the large letter.
        _ when shift && name.length == 1 => name.toUpperCase(),
        _ => name,
      },
      shift: shift,
      control: control,
      alt: alt,
      meta: meta,
    );
  }

  static void press(PageHost host, String keys) {
    final PageKey key = parse(keys, apple: host.window.isApple);
    host.act(() => host.focus.press(key));
  }

  /// Presses one key after the other, also those of large letters.
  static void type(PageHost host, String words) {
    for (final int rune in words.runes) {
      final String letter = String.fromCharCode(rune);
      final PageKey key = PageKey(
        letter == '\n' ? 'Enter' : letter,
        shift: letter != letter.toLowerCase(),
      );
      host.act(() => host.focus.press(key));
    }
  }
}
