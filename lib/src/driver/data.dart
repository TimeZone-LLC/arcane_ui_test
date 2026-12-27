import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui_test/src/driver/host.dart';
import 'package:arcane_ui_test/src/driver/parts.dart';
import 'package:arcane_ui_test/src/driver/tag.dart';

Widget drawTabs(ArcaneTabBar w, PageHost host) => WithId(host, (context, id) {
  if (w.tabs.isEmpty) return const PageTag('div');
  final PageRef row = PageRef();
  final int active = w.active;
  final Widget? panel = active < 0 ? null : w.panel;
  return boxOf([
    PageTag(
      'div',
      ref: row,
      role: 'tablist',
      semantics: BoxSemantics(label: w.label),
      children: [
        for (final (int index, ArcaneTabBarItem item) in w.tabs.indexed)
          PageTag(
            'button',
            mark: index,
            id: '$id-tab-$index',
            role: 'tab',
            tabIndex: index == w.tabStop ? 0 : -1,
            disabled: item.disabled,
            semantics: BoxSemantics(
              selected: index == active,
              controls: index == active && w.panel != null ? '$id-panel' : null,
            ),
            onTap: (_) => w.select(index),
            onKey: (key, _) {
              final int? next = key.plain
                  ? w.destination(index, key.name)
                  : null;
              if (next == null) return false;
              host.focus.give(row.node?.marked(next));
              w.select(next);
              return true;
            },
            children: [?item.icon, PageTag.text(item.caption)],
          ),
      ],
    ),
    if (panel != null)
      PageTag(
        'div',
        key: ValueKey<int>(active),
        id: '$id-panel',
        role: 'tabpanel',
        tabIndex: 0,
        semantics: BoxSemantics(labelledBy: '$id-tab-$active'),
        children: [panel],
      ),
  ]);
});

Widget drawTrail(BreadcrumbTrail w) {
  Widget step(int index, BreadcrumbItem item) {
    final (
      :bool current,
      :ArcaneGlyph? icon,
      :Uri? destination,
      :VoidCallback? activate,
    ) = w.entry(
      index,
    );
    return PageTag(
      destination != null
          ? 'a'
          : activate != null
          ? 'button'
          : 'span',
      href: destination?.toString(),
      leads: activate == null,
      semantics: BoxSemantics(current: current ? BoxCurrent.page : null),
      onTap: activate == null ? null : (_) => activate(),
      children: [?icon, PageTag.text(item.label)],
    );
  }

  return PageTag(
    'nav',
    semantics: BoxSemantics(label: w.source.label),
    children: [
      PageTag(
        'ol',
        children: [
          for (final (int index, BreadcrumbItem item) in w.source.items.indexed)
            PageTag('li', children: [step(index, item)]),
        ],
      ),
    ],
  );
}

/// Has only the rows in sight on the page, as the hosts do.
class ListPart extends StatefulWidget with DriverPart {
  final ListView list;
  const ListPart(this.list);
  @override
  State<ListPart> createState() => _ListPartState();
}

class _ListPartState extends State<ListPart> {
  late double _top = widget.list.scrollTop;

  @override
  Widget build(BuildContext context) {
    final ListView list = widget.list;
    final (int first, int last) = list.visibleRange(_top);
    return PageTag(
      'div',
      role: 'list',
      tabIndex: 0,
      extent: (height: list.height, content: list.itemExtent * list.itemCount),
      onScroll: (offset) {
        setState(() => _top = offset);
        list.onScroll?.call(offset);
      },
      children: [
        for (int index = first; index < last; index++)
          PageTag(
            'div',
            key: ValueKey<int>(index),
            role: 'listitem',
            children: [list.itemBuilder(context, index)],
          ),
      ],
    );
  }
}

Widget drawDataTable(DataTableView w, ArcaneTheme theme) {
  Widget check(String label, bool? value, VoidCallback? toggle) => PageTag(
    'input',
    type: 'checkbox',
    disabled: toggle == null,
    semantics: BoxSemantics(label: label, checked: value ?? false),
    onTap: toggle == null ? null : (_) => toggle(),
  );

  Widget row(TableRecord record) => PageTag(
    'tr',
    key: ValueKey<Object>(record.key),
    onTap: record.open == null ? null : (_) => record.open!(),
    children: [
      if (w.selectable)
        PageTag(
          'td',
          // Beside the mark a tap does not open the row.
          onTap: (_) {},
          children: [
            check('Select ${record.label}', record.selected, record.toggle),
          ],
        ),
      for (final Widget cell in record.cells) PageTag('td', children: [cell]),
      if (w.hasAction) PageTag('td', children: [w.openButton(record, theme)]),
    ],
  );

  return PageTag(
    'div',
    role: 'region',
    tabIndex: w.canStack && w.headings.length <= 3 ? null : 0,
    semantics: BoxSemantics(label: '${w.label} scroll area'),
    children: [
      PageTag(
        'table',
        semantics: BoxSemantics(label: w.label),
        children: [
          if (w.showHeader)
            PageTag(
              'thead',
              children: [
                PageTag(
                  'tr',
                  children: [
                    if (w.selectable)
                      PageTag(
                        'th',
                        children: [
                          check('Select all', w.allSelected, w.toggleAll),
                        ],
                      ),
                    for (int index = 0; index < w.headings.length; index++)
                      PageTag('th', children: [w.heading(index, theme)]),
                    if (w.hasAction) wordsOf('Action', tag: 'th'),
                  ],
                ),
              ],
            ),
          PageTag(
            'tbody',
            children: [
              if (w.rows.isEmpty)
                PageTag('tr', children: [wordsOf(w.emptyMessage, tag: 'td')]),
              for (final TableRecord record in w.rows) row(record),
            ],
          ),
        ],
      ),
    ],
  );
}

Widget drawTable(StaticTable w) => PageTag(
  'div',
  role: 'region',
  tabIndex: 0,
  semantics: BoxSemantics(label: '${w.label} scroll area'),
  children: [
    PageTag(
      'table',
      semantics: BoxSemantics(label: w.label),
      children: [
        if (w.showHeader)
          PageTag(
            'tr',
            children: [
              for (int column = 0; column < w.columnCount; column++)
                wordsOf(w.header(column), tag: 'th'),
            ],
          ),
        for (int row = 0; row < w.rows.length; row++)
          PageTag(
            'tr',
            children: [
              for (int column = 0; column < w.columnCount; column++)
                PageTag('td', children: [w.cell(row, column)]),
            ],
          ),
      ],
    ),
  ],
);

Widget drawProseTable(ProseTable w) => PageTag(
  'table',
  children: [
    for (final (int index, List<Widget> row) in w.rows.indexed)
      PageTag(
        'tr',
        children: [
          for (final Widget cell in row)
            PageTag(index == 0 ? 'th' : 'td', children: [cell]),
        ],
      ),
  ],
);

Widget drawFacts(KeyValueTable w) => PageTag(
  'dl',
  children: [
    for (final KeyValueRow row in w.rows)
      boxOf([
        wordsOf(row.key, tag: 'dt'),
        PageTag('dd', children: [row.value]),
      ]),
  ],
);

Widget drawResizable(ResizableLayout w) => PageTag(
  'div',
  children: [
    for (int index = 0; index < w.sizes.length; index++) ...[
      PageTag(
        'div',
        key: ValueKey<(String, int)>(('panel', index)),
        role: 'region',
        tabIndex: 0,
        inert: w.sizes[index] == 0,
        semantics: BoxSemantics(label: w.label(index)),
        children: [w.config.panels[index].child],
      ),
      if (index + 1 < w.sizes.length)
        PageTag(
          'div',
          key: ValueKey<(String, int)>(('handle', index)),
          role: 'separator',
          tabIndex: 0,
          semantics: BoxSemantics(
            label: 'Resize ${w.label(index)}',
            axis: w.horizontal ? Axis.vertical : Axis.horizontal,
            range: BoxRange(
              w.sizes[index],
              min: w.limits(index).$1,
              max: w.limits(index).$2,
              text: '${w.sizes[index].round()}%',
            ),
          ),
          onKey: (key, _) => key.plain && w.keyPress(index, key.name),
          onDoubleTap: w.collapsible(index) ? () => w.toggle(index) : null,
        ),
    ],
  ],
);
