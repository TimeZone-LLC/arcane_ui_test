import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/node.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

/// What is wrong with the page for a person who cannot see it, one line for
/// each fault.
List<String> findFaults(PageHost host) {
  host.look.refresh();
  final List<String> faults = [];
  for (final MapEntry<String, List<PageNode>> entry in host.look.ids.entries) {
    if (entry.value.length > 1) {
      final String who = entry.value.map(host.names.describe).join(', ');
      faults.add('The id "${entry.key}" is on several elements: $who');
    }
  }
  for (final PageNode node in host.look.nodes) {
    if (!node.shows || node.isText) continue;
    final PageTag tag = node.tag;
    if (!node.hushed && _needsName(host, node)) {
      if (host.names.nameOf(node).isEmpty) {
        final String id = tag.id == null ? '' : ' with the id "${tag.id}"';
        faults.add('${_place(host, node)} has no name$id');
      }
    }
    final BoxSemantics s = tag.semantics;
    final Map<String, String?> links = {
      'labelledBy': s.labelledBy,
      'describedBy': s.describedBy,
      'controls': s.controls,
      'activeChild': s.activeChild,
      'labelFor': tag.labelFor,
    };
    for (final MapEntry<String, String?> link in links.entries) {
      // What a closed control opens may be missing until then.
      if (link.key == 'controls' && s.expanded != true) continue;
      for (final String id in (link.value ?? '').split(RegExp(r'\s+'))) {
        if (id.isNotEmpty && host.look.byId(id) == null) {
          faults.add(
            '${_place(host, node)} points at the id "$id" with ${link.key}, '
            'and there is none',
          );
        }
      }
    }
  }
  return faults;
}

const Set<String> _named = {
  'button',
  'link',
  'textbox',
  'searchbox',
  'spinbutton',
  'combobox',
  'checkbox',
  'radio',
  'switch',
  'slider',
  'tab',
  'menuitem',
  'menuitemcheckbox',
  'menuitemradio',
  'option',
  'treeitem',
  'dialog',
  'alertdialog',
  'img',
  'progressbar',
};

bool _needsName(PageHost host, PageNode node) =>
    _named.contains(host.names.roleOf(node));

/// An element with the nearest named one around it, so that it can be found.
String _place(PageHost host, PageNode node) {
  final String self = host.names.describe(node);
  for (final PageNode box in node.ancestors) {
    if (host.names.roleOf(box) == null) continue;
    final String name = host.names.nameOf(box);
    if (name.isNotEmpty) return '$self in ${host.names.roleOf(box)} "$name"';
  }
  return self;
}
