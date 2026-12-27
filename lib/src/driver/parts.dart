import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// Gives its child an id that stays, for elements that point at each other.
class WithId extends StatefulWidget with DriverPart {
  final PageHost host;
  final Widget Function(BuildContext context, String id) builder;
  const WithId(this.host, this.builder);
  @override
  State<WithId> createState() => _WithIdState();
}

class _WithIdState extends State<WithId> {
  late final String _id = widget.host.newId;
  @override
  Widget build(BuildContext context) => widget.builder(context, _id);
}

/// A box that only holds others.
PageTag boxOf(List<Widget> children, {Key? key}) =>
    PageTag('div', key: key, children: children);

/// Words with a tag of their own.
PageTag wordsOf(String text, {String tag = 'span', String? id, Key? key}) =>
    PageTag(tag, id: id, key: key, children: [PageTag.text(text)]);

/// The ids in one text, as the attributes for them have it, or null.
String? idsOf(Iterable<String?> ids) {
  final String joined = ids.nonNulls
      .expand((ids) => ids.split(RegExp(r'\s+')))
      .where((id) => id.isNotEmpty)
      .join(' ');
  return joined.isEmpty ? null : joined;
}
