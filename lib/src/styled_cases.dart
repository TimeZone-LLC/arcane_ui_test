import 'package:arcane_ui/arcane_ui.dart';

/// One layout rule as a tree of boxes. Both renderers build it and compare the
/// places of its boxes with `styledMeasures`.
class StyledCase {
  final String name;

  /// The widths of the window that the layout is measured in.
  final List<int> widths;
  final Widget scene;
  const StyledCase(this.name, this.scene, {this.widths = const [1024]});

  /// The whole page of the case, in a window that is [styledCaseHeight] high.
  Widget get page => StyledPage(style: styledCasePage, child: scene);
}

const double styledCaseHeight = 900;

/// The page around every case. Both renderers bundle Inter and Hack.
const BoxStyle styledCasePage = BoxStyle(
  fonts: ['Inter'],
  fontSize: .px(16),
  leading: 1.5,
  color: Color(0xff101418),
  background: Color(0xffffffff),
);

const List<int> _screens = [390, 1024, 1440];
const Color _line = Color(0xff607080);
const String _words =
    'Each plan runs on its own machine, so a busy neighbor never slows '
    'your server down.';

/// Four by three pixels, all of one color.
const String _photo =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAADCAIAAAA7ljmRAAAAEE'
    'lEQVR42mNIKGiAIwacHAAx1g/Bj08FAwAAAABJRU5ErkJggg==';

Widget _box(
  String? id,
  BoxStyle style, [
  List<Widget> children = const [],
  BoxTag tag = BoxTag.div,
]) => StyledBox(tag: tag, id: id, styles: [style], children: children);

Widget _sized(
  String id,
  double width,
  double height, [
  BoxStyle style = const BoxStyle(),
]) => StyledBox(
  id: id,
  styles: [
    BoxStyle(width: .px(width), height: .px(height)),
    style,
  ],
);

Widget _text(
  String? id,
  String text, [
  BoxStyle style = const BoxStyle(),
  BoxTag tag = BoxTag.div,
]) => _box(id, style, [TextRun(text)], tag);

/// The outermost box, [width] pixels wide.
Widget _scene(double width, BoxStyle style, List<Widget> children) => StyledBox(
  id: 'scene',
  styles: [
    BoxStyle(width: .px(width)),
    style,
  ],
  children: children,
);

const BoxStyle _row = BoxStyle(display: .flex);
const BoxStyle _column = BoxStyle(display: .flex, direction: .column);
const BoxStyle _grid = BoxStyle(display: .grid);
const BoxStyle _gap = BoxStyle(rowGap: .px(12), columnGap: .px(12));
const BoxStyle _smallAbove = BoxStyle(fontSize: .em(.7), lineSeat: .raised);

final List<StyledCase> styledCases = [
  StyledCase(
    'block flow',
    _scene(600, const BoxStyle(), [
      _sized('first', 200, 40),
      _text('words', _words),
      _box('empty', const BoxStyle()),
      _box('wide', const BoxStyle(height: .px(30))),
    ]),
  ),
  StyledCase(
    'margins between blocks join',
    _scene(600, const BoxStyle(padding: .all(.px(10))), [
      _box(
        'first',
        const BoxStyle(
          height: .px(20),
          margin: .only(bottom: .px(24)),
        ),
      ),
      _box(
        'second',
        const BoxStyle(
          height: .px(20),
          margin: .symmetric(vertical: .px(16), horizontal: .px(30)),
        ),
      ),
      _box(
        'third',
        const BoxStyle(
          height: .px(20),
          margin: .only(top: .px(-8)),
        ),
      ),
      _box(
        'center',
        const BoxStyle(
          width: .px(100),
          height: .px(20),
          margin: .symmetric(horizontal: .auto),
        ),
      ),
    ]),
  ),
  StyledCase(
    'margins leave a parent without an edge',
    _scene(600, const BoxStyle(display: .flex, direction: .column), [
      _box('outer', const BoxStyle(), [
        _box('open', const BoxStyle(), [
          _box(
            'inner',
            const BoxStyle(
              height: .px(20),
              margin: .symmetric(vertical: .px(18)),
            ),
          ),
        ]),
        _box('closed', const BoxStyle(padding: .all(.px(1))), [
          _box(
            'held',
            const BoxStyle(
              height: .px(20),
              margin: .symmetric(vertical: .px(18)),
            ),
          ),
        ]),
      ]),
    ]),
  ),
  StyledCase(
    'padding and border lie inside the width',
    _scene(600, const BoxStyle(), [
      _box(
        'card',
        const BoxStyle(
          width: .px(300),
          padding: .only(
            top: .px(10),
            right: .px(20),
            bottom: .px(30),
            left: .px(40),
          ),
          border: .all(BoxLine(2, _line)),
        ),
        [_text('inside', 'Uptime')],
      ),
      _box(
        'low',
        const BoxStyle(
          width: .px(20),
          height: .px(10),
          padding: .all(.px(16)),
          border: .only(left: BoxLine(3, _line)),
        ),
      ),
    ]),
  ),
  StyledCase(
    'percentages',
    _scene(600, const BoxStyle(height: .px(300)), [
      _box(
        'half',
        const BoxStyle(
          width: .percent(50),
          height: .percent(20),
          padding: .all(.percent(5)),
          margin: .only(top: .percent(2), left: .percent(10)),
        ),
        [
          _box('third', const BoxStyle(width: .percent(33), height: .px(10))),
          // The height of the parent is definite, less its padding.
          _box('full', const BoxStyle(height: .percent(100))),
        ],
      ),
      _box('loose', const BoxStyle(), [
        _box('unknown', const BoxStyle(height: .percent(50)), [
          _text(null, 'A share of an open height is ignored.'),
        ]),
      ]),
    ]),
  ),
  StyledCase(
    'lengths of the window',
    _box(
      'scene',
      const BoxStyle(
        padding: .symmetric(
          vertical: .px(8),
          horizontal: .clamp(.px(16), .vw(5), .px(48)),
        ),
      ),
      [
        _text(
          'title',
          'Game servers',
          const BoxStyle(
            fontSize: .clamp(.rem(1.5), .vw(5), .rem(3.5)),
            leading: 1.1,
          ),
        ),
        _box(
          'measure',
          const BoxStyle(width: .min([.full, .ch(40)]), height: .px(10)),
        ),
        _box(
          'rest',
          const BoxStyle(
            width: .sum([.full, .px(-120)]),
            height: .times(.vh(10), .5),
          ),
        ),
        _box(
          'most',
          const BoxStyle(width: .max([.vw(40), .px(300)]), height: .em(2)),
        ),
      ],
    ),
    widths: _screens,
  ),
  StyledCase(
    'row that grows and shrinks',
    _scene(600, const BoxStyle(), [
      _box(
        'loose',
        const BoxStyle(display: .flex, columnGap: .px(12), height: .px(40)),
        [
          _box('one', const BoxStyle(grow: 1, basis: .px(0))),
          _box('two', const BoxStyle(grow: 2, basis: .px(0))),
          _box('fixed', const BoxStyle(width: .px(90))),
          _box('auto', const BoxStyle(grow: 1, width: .px(60))),
        ],
      ),
      _box('tight', const BoxStyle(display: .flex, height: .px(40)), [
        _box('wide', const BoxStyle(width: .px(400))),
        _box('narrow', const BoxStyle(width: .px(300), shrink: 2)),
        _box('stiff', const BoxStyle(width: .px(100), shrink: 0)),
      ]),
      _box('limits', const BoxStyle(display: .flex, height: .px(40)), [
        _box('most', const BoxStyle(grow: 1, maxWidth: .px(100))),
        _box('least', const BoxStyle(grow: 1, minWidth: .px(320))),
        _box('remains', const BoxStyle(grow: 1)),
      ]),
    ]),
  ),
  StyledCase(
    'words keep a row from shrinking',
    _scene(300, const BoxStyle(), [
      _box('row', _row, [
        _text('label', 'Extraordinarily'),
        _text('words', 'Nightly backups of every world'),
        _sized('mark', 40, 40),
      ]),
      _box('cut', _row, [
        _text(
          'long',
          'A name that is longer than the room beside its status',
          const BoxStyle(
            minWidth: .zero,
            whiteSpace: .nowrap,
            overflowX: .hidden,
            overflowY: .hidden,
            ellipsis: true,
          ),
        ),
        _text('status', 'Online', const BoxStyle(shrink: 0)),
      ]),
    ]),
  ),
  StyledCase(
    'column of boxes',
    _scene(600, const BoxStyle(), [
      StyledBox(
        id: 'stretched',
        styles: const [
          _column,
          _gap,
          BoxStyle(width: .px(200)),
        ],
        children: [
          _text('first', 'Location'),
          _sized('second', 80, 24),
          _box('third', const BoxStyle(height: .px(10))),
        ],
      ),
      StyledBox(
        id: 'tall',
        styles: const [
          _column,
          BoxStyle(height: .px(200)),
        ],
        children: [
          _box('head', const BoxStyle(height: .px(30))),
          _box('body', const BoxStyle(grow: 1), [
            _box('fill', const BoxStyle(height: .percent(50))),
          ]),
          _box(
            'foot',
            const BoxStyle(
              height: .px(20),
              margin: .only(top: .px(10)),
            ),
          ),
        ],
      ),
      StyledBox(
        id: 'centered',
        styles: const [
          _column,
          BoxStyle(align: .center),
        ],
        children: [_text('middle', 'As wide as its words')],
      ),
    ]),
  ),
  StyledCase(
    'wrapped row',
    _scene(300, const BoxStyle(), [
      _box(
        'wrap',
        const BoxStyle(
          display: .flex,
          wrap: true,
          rowGap: .px(6),
          columnGap: .px(14),
        ),
        [
          _sized('a', 120, 20),
          _sized('b', 90, 40),
          _sized('c', 100, 30),
          _box('d', const BoxStyle(grow: 1, height: .px(20))),
          _sized('e', 280, 10),
        ],
      ),
      _box(
        'spread',
        const BoxStyle(
          display: .flex,
          wrap: true,
          height: .px(160),
          alignContent: .spaceBetween,
          justify: .center,
        ),
        [_sized('f', 200, 20), _sized('g', 200, 20), _sized('h', 60, 20)],
      ),
      _box(
        'halves',
        const BoxStyle(display: .flex, wrap: true, columnGap: .px(10)),
        [
          _text('i', 'Paris', const BoxStyle(grow: 1, basis: .px(140))),
          _text('j', 'Dallas', const BoxStyle(grow: 1, basis: .px(140))),
          _text('k', 'Tokyo', const BoxStyle(grow: 1, basis: .px(140))),
        ],
      ),
    ]),
  ),
  StyledCase(
    'align values',
    _scene(600, const BoxStyle(), [
      for (final BoxAlign align in const [
        BoxAlign.start,
        BoxAlign.end,
        BoxAlign.center,
        BoxAlign.stretch,
      ])
        _box(
          align.name,
          BoxStyle(
            display: .flex,
            align: align,
            columnGap: const .px(10),
            height: const .px(80),
          ),
          [
            _sized('${align.name}-fixed', 40, 20),
            _box('${align.name}-open', const BoxStyle(width: .px(40))),
            _text('${align.name}-words', 'Memory'),
            _box(
              '${align.name}-self',
              const BoxStyle(width: .px(40), height: .px(16), alignSelf: .end),
            ),
          ],
        ),
    ]),
  ),
  StyledCase(
    'justify values',
    _scene(600, const BoxStyle(), [
      for (final BoxAlign justify in const [
        BoxAlign.start,
        BoxAlign.end,
        BoxAlign.center,
        BoxAlign.spaceBetween,
        BoxAlign.spaceAround,
        BoxAlign.spaceEvenly,
      ])
        _box(justify.name, BoxStyle(display: .flex, justify: justify), [
          for (final String part in ['a', 'b', 'c'])
            _sized('${justify.name}-$part', 80, 20),
        ]),
    ]),
  ),
  StyledCase(
    'baselines of a row',
    _scene(600, const BoxStyle(display: .flex, align: .baseline), [
      _text('price', '12', const BoxStyle(fontSize: .px(48), leading: 1)),
      _text('unit', 'per month'),
      _text('note', 'Two\nlines', const BoxStyle(whiteSpace: .pre)),
      _text(
        'framed',
        'Billed yearly',
        const BoxStyle(
          fontSize: .px(12),
          padding: .symmetric(vertical: .px(6), horizontal: .px(10)),
          border: .all(BoxLine(1, _line)),
        ),
      ),
      _sized('empty', 20, 20),
    ]),
  ),
  StyledCase(
    'auto margins take the free space',
    _scene(600, const BoxStyle(), [
      _box('bar', _row, [
        _sized('logo', 100, 30),
        _box(
          'actions',
          const BoxStyle(
            width: .px(80),
            height: .px(30),
            margin: .only(left: .auto),
          ),
        ),
      ]),
      _box('stage', const BoxStyle(display: .flex, height: .px(100)), [
        _box(
          'center',
          const BoxStyle(width: .px(80), height: .px(20), margin: .all(.auto)),
        ),
      ]),
    ]),
  ),
  StyledCase(
    'order and direction',
    _scene(600, const BoxStyle(), [
      _box('ordered', _row, [
        _box('last', const BoxStyle(width: .px(50), order: 2)),
        _sized('middle', 60, 20),
        _box('first', const BoxStyle(width: .px(70), order: -1)),
      ]),
      _box('back', const BoxStyle(display: .flex, direction: .rowReverse), [
        _sized('one', 50, 20),
        _sized('two', 60, 20),
      ]),
      _box('up', const BoxStyle(display: .flex, direction: .columnReverse), [
        _sized('below', 50, 20),
        _sized('above', 60, 20),
      ]),
    ]),
  ),
  StyledCase(
    'grid of shares',
    _scene(600, const BoxStyle(), [
      StyledBox(
        id: 'three',
        styles: const [
          _grid,
          _gap,
          BoxStyle(columns: Track.three),
        ],
        children: [
          for (final String part in ['a', 'b', 'c', 'd'])
            _text(part, part == 'b' ? _words : 'Backups'),
        ],
      ),
      StyledBox(
        id: 'uneven',
        styles: const [
          _grid,
          BoxStyle(columns: [.share(1.1), .share(.9)]),
        ],
        children: [
          _box('left', const BoxStyle(height: .px(20))),
          _box('right', const BoxStyle(height: .px(30))),
        ],
      ),
    ]),
  ),
  StyledCase(
    'grid of mixed tracks',
    _scene(600, const BoxStyle(), [
      StyledBox(
        id: 'mixed',
        styles: const [
          _grid,
          _gap,
          BoxStyle(
            columns: [
              .between(.zero, .px(160)),
              .share(1),
              Track.auto,
              .sized(.percent(10)),
            ],
          ),
        ],
        children: [
          _box('name', const BoxStyle(height: .px(20))),
          _box('chart', const BoxStyle(height: .px(20))),
          _text('state', 'Operational'),
          _box('more', const BoxStyle(height: .px(20))),
        ],
      ),
      StyledBox(
        id: 'content',
        styles: const [
          _grid,
          BoxStyle(columns: [Track.auto, Track.auto, .sized(.maxContent)]),
        ],
        children: [
          _text('short', 'CPU'),
          _text('long', 'Dedicated memory'),
          _text('kept', 'per core'),
        ],
      ),
      StyledBox(
        id: 'floor',
        styles: const [
          _grid,
          BoxStyle(
            width: .px(200),
            columns: [
              .share(1, min: .auto),
              .share(1, min: .auto),
            ],
          ),
        ],
        children: [_text('stubborn', 'Uninterruptible'), _text('soft', 'to')],
      ),
    ]),
  ),
  StyledCase(
    'as many columns as fit',
    _box('scene', const BoxStyle(padding: .all(.px(16))), [
      StyledBox(
        id: 'cards',
        styles: const [
          _grid,
          _gap,
          BoxStyle(
            columns: [
              .fitting(.min([.full, .px(280)])),
            ],
          ),
        ],
        children: [
          for (final String part in ['a', 'b', 'c'])
            _box(part, const BoxStyle(height: .px(40))),
        ],
      ),
    ]),
    widths: _screens,
  ),
  StyledCase(
    'spans and lines of a grid',
    _scene(600, const BoxStyle(), [
      StyledBox(
        id: 'grid',
        styles: const [
          _grid,
          _gap,
          BoxStyle(columns: Track.four, autoRows: .sized(.px(20))),
        ],
        children: [
          _box('two', const BoxStyle(column: GridSpan(2))),
          _box('third', const BoxStyle(column: .at(3))),
          _box('tall', const BoxStyle(column: .at(4), row: .at(1, 2))),
          _box('next', const BoxStyle()),
          _box('full', const BoxStyle(column: .full)),
          _box('middle', const BoxStyle(column: .lines(2, 4))),
          _box('skipped', const BoxStyle(column: GridSpan(3))),
        ],
      ),
    ]),
  ),
  StyledCase(
    'named cells of a grid',
    _box('scene', const BoxStyle(), [
      StyledBox(
        id: 'grid',
        styles: const [
          _grid,
          BoxStyle(
            rowGap: .px(8),
            columnGap: .px(16),
            areas: ['name name', 'history history', 'state uptime'],
            columns: Track.two,
            on: [
              BoxOn(
                BoxWhen.atLeast(1024),
                BoxStyle(
                  areas: ['name history state uptime'],
                  columns: [
                    .between(.zero, .px(256)),
                    .share(1),
                    .sized(.px(120)),
                    Track.auto,
                  ],
                ),
              ),
            ],
          ),
        ],
        children: [
          _text('uptime', '99.98%', const BoxStyle(area: 'uptime')),
          _text('state', 'Operational', const BoxStyle(area: 'state')),
          _box('history', const BoxStyle(area: 'history', height: .px(30))),
          _text('name', 'Paris', const BoxStyle(area: 'name')),
        ],
      ),
    ]),
    widths: _screens,
  ),
  StyledCase(
    'grid filled by column',
    _scene(600, const BoxStyle(), [
      StyledBox(
        id: 'columns',
        styles: const [
          _grid,
          _gap,
          BoxStyle(fillByColumn: true, autoColumns: .share(1)),
        ],
        children: [
          for (final String part in ['a', 'b', 'c'])
            _box(part, const BoxStyle(height: .px(20))),
        ],
      ),
      StyledBox(
        id: 'rows',
        styles: const [
          _grid,
          BoxStyle(
            fillByColumn: true,
            rows: [.sized(.px(20)), .sized(.px(30))],
            autoColumns: .sized(.px(70)),
          ),
        ],
        children: [
          for (final String part in ['d', 'e', 'f'])
            _box(part, const BoxStyle()),
        ],
      ),
    ]),
  ),
  StyledCase(
    'places in the cells of a grid',
    _scene(600, const BoxStyle(), [
      StyledBox(
        id: 'cells',
        styles: const [
          _grid,
          BoxStyle(
            columns: Track.three,
            rows: [.sized(.px(60)), .sized(.px(60))],
            align: .center,
            justifyItems: .center,
          ),
        ],
        children: [
          _sized('center', 40, 20),
          _sized(
            'end',
            40,
            20,
            const BoxStyle(justifySelf: .end, alignSelf: .end),
          ),
          _box(
            'stretch',
            const BoxStyle(justifySelf: .stretch, alignSelf: .stretch),
          ),
          _text('words', 'Dallas'),
          _sized(
            'start',
            40,
            20,
            const BoxStyle(justifySelf: .start, alignSelf: .start),
          ),
        ],
      ),
      StyledBox(
        id: 'tracks',
        styles: const [
          _grid,
          BoxStyle(
            columns: [.sized(.px(100)), .sized(.px(100))],
            height: .px(100),
            justify: .spaceBetween,
            alignContent: .center,
          ),
        ],
        children: [_sized('a', 100, 20), _sized('b', 100, 20)],
      ),
    ]),
  ),
  StyledCase(
    'rows of a grid',
    _scene(600, const BoxStyle(), [
      StyledBox(
        id: 'grid',
        styles: const [
          _grid,
          BoxStyle(
            height: .px(200),
            columns: [.sized(.px(100)), .share(1)],
            rows: [Track.auto, .share(1), .sized(.px(24))],
          ),
        ],
        children: [
          _text('a', 'Region'),
          _box('b', const BoxStyle(height: .px(50))),
          _box('c', const BoxStyle()),
          _box('d', const BoxStyle()),
          _box('e', const BoxStyle(column: .full)),
        ],
      ),
      StyledBox(
        id: 'open',
        styles: const [
          _grid,
          BoxStyle(height: .px(100), columns: [.sized(.px(100))]),
        ],
        children: [_box('f', const BoxStyle()), _box('g', const BoxStyle())],
      ),
    ]),
  ),
  StyledCase(
    'absolute boxes',
    _scene(600, const BoxStyle(), [
      _box(
        'frame',
        const BoxStyle(
          position: .relative,
          width: .px(400),
          height: .px(200),
          padding: .all(.px(20)),
          border: .all(BoxLine(5, _line)),
        ),
        [
          _box(
            'all',
            const BoxStyle(
              position: .absolute,
              top: .zero,
              right: .zero,
              bottom: .zero,
              left: .zero,
            ),
          ),
          _box(
            'percent',
            const BoxStyle(
              position: .absolute,
              top: .percent(25),
              left: .percent(10),
              width: .percent(50),
              height: .percent(50),
            ),
          ),
          _box(
            'corner',
            const BoxStyle(
              position: .absolute,
              right: .px(-9),
              bottom: .px(8),
              width: .px(30),
              height: .px(20),
            ),
          ),
          _text(
            'words',
            'As wide as its words',
            const BoxStyle(position: .absolute, top: .px(4), right: .px(4)),
          ),
          _text(
            'pinned',
            'Centered',
            const BoxStyle(
              position: .absolute,
              top: .percent(50),
              left: .percent(50),
              shift: Shift(x: .percent(-50), y: .percent(-50)),
            ),
          ),
          _sized('flow', 40, 20),
          // Without an inset it stays where it would have been in the flow.
          _box(
            'unset',
            const BoxStyle(
              position: .absolute,
              width: .px(30),
              height: .px(30),
            ),
          ),
          _sized('after', 40, 20),
          _box(
            'middle',
            const BoxStyle(
              position: .absolute,
              left: .zero,
              right: .zero,
              bottom: .zero,
              width: .px(100),
              height: .px(10),
              margin: .symmetric(horizontal: .auto),
            ),
          ),
        ],
      ),
    ]),
  ),
  StyledCase(
    'boxes that stay with the window',
    _scene(600, const BoxStyle(), [
      _box(
        'moved',
        const BoxStyle(
          position: .relative,
          top: .px(5),
          left: .px(10),
          height: .px(30),
        ),
      ),
      _box(
        'bar',
        const BoxStyle(position: .sticky, top: .zero, height: .px(40)),
      ),
      _box(
        'floating',
        const BoxStyle(
          position: .fixed,
          right: .px(24),
          bottom: .px(16),
          width: .px(50),
          height: .px(50),
        ),
      ),
      _box(
        'cover',
        const BoxStyle(
          position: .fixed,
          top: .px(64),
          right: .zero,
          bottom: .zero,
          left: .zero,
        ),
      ),
      _box('after', const BoxStyle(height: .px(20))),
    ]),
  ),
  StyledCase(
    'proportions',
    _scene(600, const BoxStyle(display: .flex, align: .start), [
      _box('wide', const BoxStyle(width: .px(320), aspectRatio: 16 / 9)),
      _box('tall', const BoxStyle(height: .px(90), aspectRatio: .5)),
      _box(
        'limited',
        const BoxStyle(width: .px(200), aspectRatio: 2, maxHeight: .px(60)),
      ),
      _box('column', const BoxStyle(width: .px(30)), [
        _box('filled', const BoxStyle(aspectRatio: 1)),
      ]),
    ]),
  ),
  StyledCase(
    'least and most',
    _scene(600, const BoxStyle(), [
      _box('most', const BoxStyle(maxWidth: .px(200), height: .px(10))),
      _box(
        'least',
        const BoxStyle(width: .px(100), minWidth: .px(150), height: .px(10)),
      ),
      _box(
        'both',
        const BoxStyle(
          width: .px(500),
          maxWidth: .px(100),
          minWidth: .px(120),
          minHeight: .px(30),
        ),
      ),
      _box(
        'lifted',
        const BoxStyle(
          maxWidth: .px(100),
          height: .px(10),
          on: [BoxOn(BoxWhen.atLeast(500), BoxStyle(maxWidth: .none))],
        ),
      ),
      _box('low', const BoxStyle(maxHeight: .px(20)), [_sized('over', 40, 50)]),
      _box('share', const BoxStyle(maxWidth: .percent(40), height: .px(10))),
    ]),
  ),
  StyledCase(
    'widths by content',
    _scene(300, const BoxStyle(), [
      _text('least', 'Set up in minutes', const BoxStyle(width: .minContent)),
      _text('most', 'Set up in minutes', const BoxStyle(width: .maxContent)),
      _text('fit', 'Set up in minutes', const BoxStyle(width: .fitContent)),
      _text('filled', _words, const BoxStyle(width: .fitContent)),
      _text('inline', 'Ready', const BoxStyle(display: .inlineBlock)),
    ]),
  ),
  StyledCase(
    'table with fixed columns',
    _scene(600, const BoxStyle(), [
      StyledBox(
        tag: BoxTag.table,
        id: 'table',
        styles: const [
          BoxStyle(width: .full, fixedColumns: true, tableLines: .collapse),
        ],
        children: [
          _box(null, const BoxStyle(), [
            _box('head', const BoxStyle(), [
              _text(
                'plan',
                'Plan',
                const BoxStyle(width: .percent(40), padding: .all(.px(8))),
                BoxTag.th,
              ),
              _text('memory', 'Memory', const BoxStyle(), BoxTag.th),
              _text('price', 'Price', const BoxStyle(), BoxTag.th),
            ], BoxTag.tr),
          ], BoxTag.thead),
          _box(null, const BoxStyle(), [
            _box('row', const BoxStyle(), [
              _text(
                'starter',
                'Starter',
                const BoxStyle(
                  padding: .all(.px(8)),
                  border: .only(bottom: BoxLine(2, _line)),
                ),
                BoxTag.td,
              ),
              const StyledBox(
                tag: BoxTag.td,
                id: 'joined',
                columnSpan: 2,
                styles: [BoxStyle(lineSeat: .middle)],
                children: [TextRun('Ask us')],
              ),
            ], BoxTag.tr),
            _box('second', const BoxStyle(), [
              const StyledBox(
                tag: BoxTag.td,
                id: 'tall',
                rowSpan: 2,
                children: [TextRun('Both')],
              ),
              _text(
                'words',
                _words,
                const BoxStyle(fontSize: .px(12)),
                BoxTag.td,
              ),
              _text('top', '16', const BoxStyle(lineSeat: .top), BoxTag.td),
            ], BoxTag.tr),
            _box('last', const BoxStyle(), [
              _text('cell', '24', const BoxStyle(), BoxTag.td),
              _text('bare', '32', const BoxStyle(), BoxTag.td),
            ], BoxTag.tr),
          ], BoxTag.tbody),
        ],
      ),
    ]),
  ),
  StyledCase(
    'table by content',
    _scene(600, const BoxStyle(), [
      _box('table', const BoxStyle(), [
        _box(null, const BoxStyle(), [
          for (final (String row, String name, String value) in const [
            ('cpu', 'Processor', '8'),
            ('disk', 'Disk', '320 GB'),
          ])
            _box(row, const BoxStyle(), [
              _text(
                '$row-name',
                name,
                const BoxStyle(
                  padding: .symmetric(vertical: .px(4), horizontal: .px(12)),
                ),
                BoxTag.th,
              ),
              _text('$row-value', value, const BoxStyle(), BoxTag.td),
            ], BoxTag.tr),
        ], BoxTag.tbody),
      ], BoxTag.table),
      _box('full', const BoxStyle(width: .full), [
        _box(null, const BoxStyle(), [
          _box(null, const BoxStyle(), [
            _text('left', 'Region', const BoxStyle(), BoxTag.td),
            _text('right', 'Frankfurt am Main', const BoxStyle(), BoxTag.td),
          ], BoxTag.tr),
        ], BoxTag.tbody),
      ], BoxTag.table),
    ]),
  ),
  StyledCase(
    'newspaper columns',
    _scene(600, const BoxStyle(newspaperColumns: 3, columnGap: .px(24)), [
      for (final (String id, double height) in const [
        ('a', 60),
        ('b', 40),
        ('c', 80),
        ('d', 30),
        ('e', 50),
      ])
        _box(
          id,
          BoxStyle(
            height: .px(height),
            keepWhole: true,
            margin: const .only(bottom: .px(10)),
          ),
        ),
    ]),
  ),
  StyledCase(
    'marks inside a paragraph',
    _scene(320, const BoxStyle(), [
      _box('words', const BoxStyle(), [
        const TextRun('Open the '),
        _text('strong', 'console', const BoxStyle(weight: 700), BoxTag.strong),
        const TextRun(' and run '),
        _text(
          'code',
          'help',
          const BoxStyle(
            fonts: ['Hack'],
            fontSize: .em(.875),
            padding: .symmetric(vertical: .px(2), horizontal: .px(5)),
          ),
          BoxTag.code,
        ),
        const TextRun(' to see every command, or read '),
        _box('link', const BoxStyle(decoration: .underline), [
          const TextRun('the '),
          _text('em', 'whole', const BoxStyle(weight: 600), BoxTag.em),
          const TextRun(' guide'),
        ], BoxTag.span),
        const TextRun('.'),
      ], BoxTag.p),
      _box('after', const BoxStyle(height: .px(10))),
    ]),
  ),
  StyledCase(
    'boxes in a line of text',
    _scene(360, const BoxStyle(), [
      _box('line', const BoxStyle(), [
        const TextRun('Status '),
        _text(
          'badge',
          'Online',
          const BoxStyle(
            display: .inlineBlock,
            fontSize: .px(12),
            padding: .symmetric(vertical: .px(4), horizontal: .px(8)),
            border: .all(BoxLine(1, _line)),
          ),
          BoxTag.span,
        ),
        const TextRun(' in '),
        StyledBox(
          tag: BoxTag.span,
          id: 'chip',
          styles: const [
            BoxStyle(
              display: .inlineFlex,
              align: .center,
              columnGap: .px(6),
              height: .px(30),
            ),
          ],
          children: [
            _sized('dot', 8, 8),
            _text('city', 'Paris', const BoxStyle(), BoxTag.span),
          ],
        ),
        const TextRun(' since Monday, with no gap in the record so far.'),
      ]),
      _box('after', const BoxStyle(height: .px(10))),
    ]),
  ),
  StyledCase(
    'seats in a line',
    _scene(400, const BoxStyle(), [
      for (final LineSeat seat in LineSeat.values)
        _box(seat.name, const BoxStyle(), [
          const TextRun('Load '),
          _box(
            '${seat.name}-mark',
            BoxStyle(
              display: .inlineBlock,
              width: const .px(20),
              height: const .px(40),
              lineSeat: seat,
            ),
          ),
          const TextRun(' now'),
        ]),
    ]),
  ),
  StyledCase(
    'raised and lowered words',
    _scene(400, const BoxStyle(), [
      _box('words', const BoxStyle(fontSize: .px(18)), [
        const TextRun('Room for 40 m'),
        _text('square', '2', _smallAbove, BoxTag.sup),
        const TextRun(' of H'),
        _text(
          'two',
          '2',
          const BoxStyle(fontSize: .em(.7), lineSeat: .lowered),
          BoxTag.sub,
        ),
        const TextRun('O and 10'),
        _box('power', _smallAbove, [
          const TextRun('n'),
          _text('higher', 'k', _smallAbove, BoxTag.sup),
        ], BoxTag.sup),
        const TextRun(' of it, all of them on more than one line.'),
      ]),
      _box('table', const BoxStyle(), [
        _box(null, const BoxStyle(), [
          _box('large', const BoxStyle(fontSize: .px(32)), const [
            TextRun('Load'),
          ], BoxTag.td),
          _box('above', const BoxStyle(lineSeat: .raised), const [
            TextRun('now'),
          ], BoxTag.td),
          _box('below', const BoxStyle(lineSeat: .lowered), const [
            TextRun('then'),
          ], BoxTag.td),
        ], BoxTag.tr),
      ], BoxTag.table),
    ]),
  ),
  StyledCase(
    'text alignment',
    _scene(400, const BoxStyle(), [
      for (final TextAlign align in const [
        TextAlign.left,
        TextAlign.center,
        TextAlign.right,
        TextAlign.start,
        TextAlign.end,
      ])
        _box(align.name, BoxStyle(textAlign: align), [
          _text(
            '${align.name}-words',
            'Changelog',
            const BoxStyle(display: .inlineBlock),
          ),
          _box('${align.name}-block', const BoxStyle(width: .px(50)), [
            _text(null, 'Bot'),
          ]),
        ]),
    ]),
  ),
  StyledCase(
    'line height and tracking',
    _scene(300, const BoxStyle(), [
      _text('loose', _words, const BoxStyle(leading: 2)),
      _text('dense', _words, const BoxStyle(leading: 1, fontSize: .px(20))),
      _text(
        'spaced',
        'ON OFF',
        const BoxStyle(width: .maxContent, tracking: .em(.1)),
      ),
      _text(
        'capitals',
        'uptime',
        const BoxStyle(width: .maxContent, textTransform: .uppercase),
      ),
      _text(
        'code',
        'systemctl status',
        const BoxStyle(width: .maxContent, fonts: ['Hack'], fontSize: .px(14)),
      ),
      _box('outer', const BoxStyle(fontSize: .px(20)), [
        _box('inner', const BoxStyle(fontSize: .em(.8)), [
          _text('nested', 'Two steps', const BoxStyle(fontSize: .em(.5))),
        ]),
      ]),
    ]),
  ),
  StyledCase(
    'text that is cut',
    _scene(240, const BoxStyle(), [
      _text(
        'dots',
        _words,
        const BoxStyle(
          whiteSpace: .nowrap,
          overflowX: .hidden,
          overflowY: .hidden,
          ellipsis: true,
        ),
      ),
      _text('two', _words, const BoxStyle(maxLines: 2)),
      _text('room', 'One line', const BoxStyle(maxLines: 2)),
      _text(
        'address',
        'play.qualitynode.example.with-a-very-long-name.net',
        const BoxStyle(wordBreaking: .anywhere),
      ),
      _text('spill', 'play.qualitynode.example.with-a-very-long-name.net'),
    ]),
  ),
  StyledCase(
    'line filling',
    _scene(420, const BoxStyle(), [
      for (final LineFilling filling in LineFilling.values)
        _box(filling.name, BoxStyle(lineFilling: filling, fontSize: .px(22)), [
          const TextRun('A home for your community that is up when '),
          _text('${filling.name}-end', 'you are', const BoxStyle(), .span),
        ]),
    ]),
  ),
  StyledCase(
    'kept white space',
    _scene(220, const BoxStyle(fonts: ['Hack'], fontSize: .px(13)), [
      _text(
        'pre',
        'start:\n  memory: 8 GB of the best kind\n\nend\n',
        const BoxStyle(whiteSpace: .pre),
        BoxTag.pre,
      ),
      _text(
        'wrapped',
        'start:\n  memory: 8 GB of the best kind',
        const BoxStyle(whiteSpace: .preWrap),
        BoxTag.pre,
      ),
      _text('joined', 'start:\n  memory:   8 GB'),
    ]),
  ),
  StyledCase(
    'content larger than its box',
    _scene(400, const BoxStyle(), [
      _box(
        'cut',
        const BoxStyle(
          width: .px(200),
          height: .px(50),
          overflowX: .hidden,
          overflowY: .hidden,
        ),
        [_sized('hidden', 300, 80)],
      ),
      _box(
        'scroll',
        const BoxStyle(
          height: .px(60),
          overflowY: .auto,
          scrollbars: false,
          padding: .all(.px(10)),
        ),
        [_box('long', const BoxStyle(height: .px(200)))],
      ),
      _box('strip', const BoxStyle(overflowX: .auto, scrollbars: false), [
        _box('wide', const BoxStyle(width: .px(700), height: .px(20))),
      ]),
      _box('spill', const BoxStyle(width: .px(50), height: .px(20)), [
        _sized('over', 90, 40),
      ]),
      _box('after', const BoxStyle(height: .px(10))),
    ]),
  ),
  StyledCase(
    'transforms leave the layout alone',
    _scene(400, const BoxStyle(), [
      _sized('zoomed', 100, 20, const BoxStyle(transform: [Zoom(2)])),
      _sized(
        'moved',
        100,
        20,
        const BoxStyle(
          transform: [Shift(x: .px(30), y: .percent(-50))],
        ),
      ),
      _sized('turned', 100, 20, const BoxStyle(transform: [Turn(90)])),
      _sized(
        'corner',
        100,
        20,
        const BoxStyle(transform: [Zoom.axes(.5, 1)], pivot: .bottomLeft),
      ),
      _sized(
        'both',
        100,
        20,
        const BoxStyle(
          shift: Shift(x: .px(10)),
          transform: [
            Shift(x: .px(5)),
            Zoom(2),
          ],
        ),
      ),
      _sized('after', 100, 20),
    ]),
  ),
  StyledCase(
    'widths of the window',
    _box(
      'scene',
      const BoxStyle(
        padding: .all(.px(16)),
        on: [
          BoxOn(BoxWhen.atLeast(768), BoxStyle(padding: .all(.px(32)))),
          BoxOn(
            BoxWhen.all([BoxWhen.atLeast(1200), BoxWhen.atMost(1500)]),
            BoxStyle(padding: .only(left: .px(64))),
          ),
        ],
      ),
      [
        StyledBox(
          id: 'cards',
          styles: const [
            _grid,
            _gap,
            BoxStyle(
              columns: Track.one,
              on: [
                BoxOn(BoxWhen.atLeast(640), BoxStyle(columns: Track.two)),
                BoxOn(BoxWhen.atLeast(1100), BoxStyle(columns: Track.three)),
              ],
            ),
          ],
          children: [
            for (final String part in ['a', 'b', 'c'])
              _box(part, const BoxStyle(height: .px(30))),
          ],
        ),
        _box(
          'phone',
          const BoxStyle(
            height: .px(20),
            on: [
              BoxOn(BoxWhen.not(BoxWhen.atMost(767)), BoxStyle(display: .none)),
            ],
          ),
        ),
        _box(
          'edges',
          const BoxStyle(
            height: .px(10),
            on: [
              BoxOn(
                BoxWhen.any([BoxWhen.atMost(500), BoxWhen.atLeast(1400)]),
                BoxStyle(height: .px(40)),
              ),
            ],
          ),
        ),
      ],
    ),
    widths: _screens,
  ),
  StyledCase(
    'widths of a container',
    _box('scene', const BoxStyle(padding: .symmetric(horizontal: .px(20))), [
      _box('named', const BoxStyle(container: 'bar'), [
        _box('inner', const BoxStyle(width: .percent(50), container: ''), [
          StyledBox(
            id: 'row',
            styles: const [
              _row,
              BoxStyle(
                direction: .column,
                on: [
                  BoxOn(
                    BoxWhen.boxAtLeast(.px(480)),
                    BoxStyle(direction: .row),
                  ),
                  BoxOn(
                    BoxWhen.boxAtMost(.rem(24), container: 'bar'),
                    BoxStyle(rowGap: .px(7)),
                  ),
                ],
              ),
            ],
            children: [_sized('a', 60, 20), _sized('b', 60, 20)],
          ),
        ]),
      ]),
    ]),
    widths: _screens,
  ),
  StyledCase(
    'bare button',
    _scene(400, const BoxStyle(), [
      _text('plain', 'Order now', const BoxStyle(), BoxTag.button),
      _text(
        'tall',
        'Order now',
        const BoxStyle(
          height: .px(60),
          padding: .symmetric(horizontal: .px(20)),
          border: .all(BoxLine(1, _line)),
        ),
        BoxTag.button,
      ),
      _box('high', const BoxStyle(height: .px(60), width: .px(200)), [
        _text('centered', 'Order now', const BoxStyle(), BoxTag.span),
      ], BoxTag.button),
      _box(
        'flex',
        const BoxStyle(display: .flex, columnGap: .px(8), height: .px(44)),
        [
          _box('icon', const BoxStyle(width: .px(16))),
          _text('label', 'Order now', const BoxStyle(), BoxTag.span),
        ],
        BoxTag.button,
      ),
      _box('row', const BoxStyle(display: .flex, height: .px(50)), [
        _text('stretched', 'Order', const BoxStyle(grow: 1), BoxTag.button),
        _text('beside', 'Ask', const BoxStyle(), BoxTag.button),
      ]),
    ]),
  ),
  StyledCase(
    'bare tags',
    _scene(400, const BoxStyle(), [
      _text('h1', 'Plans', const BoxStyle(), BoxTag.h1),
      _box('ul', const BoxStyle(), [
        _text('li', 'Backups', const BoxStyle(), BoxTag.li),
      ], BoxTag.ul),
      _box('hr', const BoxStyle(), const [], BoxTag.hr),
      _box('figure', const BoxStyle(), [
        _text('caption', 'Load', const BoxStyle(), BoxTag.figcaption),
      ], BoxTag.figure),
      _box('dl', const BoxStyle(), [
        _text('dt', 'Region', const BoxStyle(), BoxTag.dt),
        _text('dd', 'Paris', const BoxStyle(), BoxTag.dd),
      ], BoxTag.dl),
      _box('details', const BoxStyle(), [
        _text('summary', 'More', const BoxStyle(), BoxTag.summary),
        _text('folded', 'Hidden words'),
      ], BoxTag.details),
      const StyledBox(
        tag: BoxTag.details,
        id: 'unfolded',
        open: true,
        children: [
          StyledBox(tag: BoxTag.summary, children: [TextRun('Less')]),
          StyledBox(id: 'shown', children: [TextRun('Shown words')]),
        ],
      ),
      _box('powers', const BoxStyle(), [
        const TextRun('m'),
        _text('sup', '2', const BoxStyle(), BoxTag.sup),
        _text('sub', '1', const BoxStyle(), BoxTag.sub),
      ]),
    ]),
  ),
  StyledCase(
    'pictures',
    _scene(400, const BoxStyle(), [
      _box('bare', const BoxStyle(), const [
        StyledImage(_photo, alt: '', width: 80, height: 60),
      ]),
      _box('block', const BoxStyle(width: .px(200)), const [
        StyledImage(
          _photo,
          alt: '',
          width: 800,
          height: 600,
          styles: [BoxStyle(display: .block, width: .full)],
        ),
      ]),
      _box('cover', const BoxStyle(width: .px(100)), const [
        StyledImage(
          _photo,
          alt: '',
          width: 800,
          height: 600,
          styles: [
            BoxStyle(
              display: .block,
              width: .full,
              height: .px(40),
              fit: .cover,
            ),
          ],
        ),
      ]),
      _box('drawing', const BoxStyle(width: .fitContent), const [
        StyledDrawing(['M4 12h16'], size: 20),
        TextRun(' Next'),
      ]),
      _box('icon', const BoxStyle(display: .flex, align: .center), [
        _box('glyph', const BoxStyle(), const [
          StyledDrawing(['M4 12h16'], styles: [BoxStyle(display: .block)]),
        ]),
        _text('beside', 'Next'),
      ]),
    ]),
  ),
  StyledCase(
    'boxes out of sight',
    _scene(400, const BoxStyle(display: .flex, columnGap: .px(10)), [
      _sized('gone', 50, 20, const BoxStyle(display: .none)),
      _sized('unseen', 50, 20, const BoxStyle(visible: false)),
      const StyledBox(
        id: 'spoken',
        styles: [BoxStyle.spokenOnly],
        children: [TextRun('Opens in a new tab')],
      ),
      _sized('after', 50, 20),
    ]),
  ),
  StyledCase(
    'negative margins',
    _scene(400, const BoxStyle(padding: .all(.px(20))), [
      _box(
        'bleed',
        const BoxStyle(
          height: .px(20),
          margin: .symmetric(horizontal: .px(-20)),
        ),
      ),
      _box('row', const BoxStyle(display: .flex), [
        _sized('a', 60, 20),
        _sized('b', 60, 20, const BoxStyle(margin: .only(left: .px(-10)))),
        _sized('c', 60, 20, const BoxStyle(margin: .only(top: .px(-5)))),
      ]),
    ]),
  ),
  StyledCase(
    'shares of a container',
    _box('scene', const BoxStyle(width: .percent(50)), [
      _box(
        'panel',
        const BoxStyle(
          container: 'panel',
          padding: .symmetric(horizontal: .px(20)),
        ),
        [
          _box('half', const BoxStyle(width: .cqw(50), height: .cqw(10)), [
            _text('letters', 'Nine', const BoxStyle(fontSize: .cqw(8))),
          ]),
          _box(
            'inner',
            const BoxStyle(
              container: 'inner',
              containsHeight: true,
              width: .px(200),
              height: .px(80),
              border: .all(BoxLine(5, _line)),
            ),
            [_box('low', const BoxStyle(width: .cqw(100), height: .cqh(50)))],
          ),
          _box(
            'grown',
            const BoxStyle(
              width: .sum([.cqw(100), .px(-30)]),
              minHeight: .cqw(5),
            ),
          ),
        ],
      ),
      _box('outside', const BoxStyle(width: .cqw(25), height: .cqh(10))),
    ]),
    widths: _screens,
  ),
  StyledCase(
    'height of a container without a height',
    _scene(400, const BoxStyle(), [
      _box('empty', const BoxStyle(container: '', containsHeight: true), [
        _sized('over', 60, 30),
      ]),
      _sized('after', 50, 20),
    ]),
  ),
  StyledCase(
    'boxes that hand on their children',
    _scene(400, const BoxStyle(), [
      _box('row', _row.under(_gap), [
        _sized('a', 60, 20),
        _box(
          null,
          const BoxStyle(
            display: .contents,
            padding: .all(.px(30)),
            fontSize: .px(24),
          ),
          [
            _sized('b', 60, 40),
            _box(null, const BoxStyle(display: .contents), [
              _text('c', 'Two', const BoxStyle(grow: 1)),
            ]),
          ],
        ),
        _sized('d', 60, 20),
      ]),
      _box(
        'grid',
        _grid.under(const BoxStyle(columns: [.share(1), .share(2)])),
        [
          _box(null, const BoxStyle(display: .contents), [
            _sized('one', 20, 10),
            _sized('two', 20, 10),
          ]),
          _sized('three', 20, 10),
        ],
      ),
      _box('words', const BoxStyle(), [
        const TextRun('Before '),
        _box(null, const BoxStyle(display: .contents, color: _line), [
          _text('mark', 'inside', const BoxStyle(), BoxTag.span),
          const TextRun(' between'),
        ], BoxTag.span),
        const TextRun(' after'),
      ]),
    ]),
  ),
  StyledCase(
    'line heights in pixels',
    _scene(300, const BoxStyle(lineHeight: .px(20)), [
      _text('text', 'One line'),
      _text('large', 'One line', const BoxStyle(fontSize: .px(30))),
      _text('factor', 'One line', const BoxStyle(leading: 2)),
      _box('nested', const BoxStyle(leading: 2), [
        _text('back', 'One line', const BoxStyle(lineHeight: .px(18))),
      ]),
    ]),
  ),
  StyledCase(
    'columns that stay empty',
    _box('scene', const BoxStyle(), [
      _box(
        'kept',
        _grid
            .under(_gap)
            .under(
              const BoxStyle(columns: [.fitting(.px(150), keepsEmpty: true)]),
            ),
        [_text('a', 'One'), _text('b', 'Two')],
      ),
      _box(
        'joined',
        _grid.under(_gap).under(const BoxStyle(columns: [.fitting(.px(150))])),
        [_text('c', 'One'), _text('d', 'Two')],
      ),
    ]),
    widths: _screens,
  ),
  StyledCase(
    'pieces before and after',
    _scene(400, const BoxStyle(), [
      _text(
        'line',
        'Words',
        const BoxStyle(
          display: .inlineBlock,
          before: BoxPiece(BoxStyle(), text: '> '),
          after: BoxPiece(
            BoxStyle(margin: .only(left: .px(10))),
            text: '!',
          ),
        ),
      ),
      _box(
        'row',
        const BoxStyle(
          display: .flex,
          before: BoxPiece(BoxStyle(width: .px(30), height: .px(30))),
          after: BoxPiece(BoxStyle(grow: 1)),
        ),
        [_sized('a', 50, 20)],
      ),
      _box(
        'block',
        const BoxStyle(
          before: BoxPiece(BoxStyle(display: .block, height: .px(12))),
          after: BoxPiece(
            BoxStyle(position: .absolute, width: .px(500), height: .px(500)),
          ),
        ),
        [_sized('b', 50, 20)],
      ),
    ]),
  ),
  StyledCase(
    'fields with several lines',
    _scene(500, const BoxStyle(), const [
      StyledField(
        id: 'three',
        lines: 3,
        styles: [BoxStyle(width: .full)],
      ),
      // Without a width a browser takes the one of 20 letters, which each
      // system rounds in its own way.
      StyledField(
        id: 'bare',
        lines: 2,
        styles: [BoxStyle(width: .px(180), scrollbars: false)],
      ),
      StyledField(
        id: 'framed',
        lines: 4,
        styles: [
          BoxStyle(
            width: .px(200),
            padding: .symmetric(vertical: .px(9), horizontal: .px(12)),
            border: .all(BoxLine(1, _line)),
            fontSize: .px(14),
            leading: 1.6,
          ),
        ],
      ),
      StyledField(
        id: 'tall',
        lines: 2,
        styles: [BoxStyle(height: .px(100), width: .px(120))],
      ),
      StyledBox(
        id: 'after',
        styles: [BoxStyle(height: .px(10))],
      ),
    ]),
  ),
  StyledCase(
    'choices',
    _scene(420, const BoxStyle(), [
      _choice('chosen', 'a'),
      _choice('open', null),
      _choice('block', 'a', const BoxStyle(display: .block)),
      _choice('wide', 'b', const BoxStyle(width: .px(300), height: .px(40))),
      _choice('padded', 'a', const BoxStyle(padding: .all(.px(10)))),
      _choice('narrow', 'b', const BoxStyle(width: .px(60))),
      _box('column', _column, [_choice('stretched', 'a')]),
      _box(
        'cover',
        const BoxStyle(position: .relative, width: .px(200), height: .px(30)),
        [
          _choice(
            'over',
            'a',
            const BoxStyle(
              position: .absolute,
              top: .zero,
              right: .zero,
              bottom: .zero,
              left: .zero,
            ),
          ),
        ],
      ),
    ]),
  ),
  StyledCase(
    'drawings with sides of their own',
    _scene(400, const BoxStyle(), [
      _box('wide', const BoxStyle(width: .fitContent), const [
        StyledDrawing(
          ['M0 0h40v10z'],
          grid: 40,
          gridHeight: 10,
          width: 120,
          height: 30,
          styles: [BoxStyle(display: .block)],
        ),
      ]),
      _box('scaled', const BoxStyle(width: .px(90)), const [
        StyledDrawing(
          ['M0 0h40v10z'],
          grid: 40,
          gridHeight: 10,
          width: 120,
          height: 30,
          styles: [BoxStyle(display: .block, width: .full, height: .auto)],
        ),
      ]),
    ]),
  ),
  StyledCase(
    'dialog over the page',
    _scene(300, const BoxStyle(), [
      _box(
        null,
        const BoxStyle(
          shift: Shift(x: .px(20)),
          width: .px(200),
        ),
        [
          StyledBox(
            tag: BoxTag.dialog,
            id: 'over',
            styles: const [BoxStyle(display: .grid, justifyItems: .center)],
            children: [
              _box(
                'panel',
                const BoxStyle(width: .px(240), padding: .all(.px(16))),
                const [TextRun('Sure?')],
              ),
            ],
          ),
          _sized('beside', 40, 20),
        ],
      ),
    ]),
    widths: _screens,
  ),
];

StyledSelect _choice(
  String id,
  String? value, [
  BoxStyle style = const BoxStyle(),
]) => StyledSelect(
  id: id,
  items: const [
    SelectItem('a', text: 'One'),
    SelectItem('b', text: 'A much longer choice'),
    SelectItem('Third'),
  ],
  value: value,
  placeholder: 'Pick',
  styles: [style],
);
