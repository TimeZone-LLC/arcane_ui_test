import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';

final ArcaneTheme _theme = workbenchTheme(
  'Notes',
  WorkAccent.sky,
).preferences(dark: true);

/// A small editor out of the parts of the workbench: a list of notes that can
/// become a drawer, tabs, settings, a menu for each note, a question and a
/// toast that takes a deletion back.
class EditorScreen extends StatefulWidget {
  final int count;
  const EditorScreen({this.count = 4, super.key});
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final ToastManager _toasts = ToastManager();
  late List<String> _notes = [
    for (int index = 1; index <= widget.count; index++) 'Note $index',
  ];
  String _open = 'Note 1', _search = '', _title = 'Morning', _tab = 'Edit';
  bool _drawer = false, _pinned = false;
  double _size = 12;
  String? _asked;

  void _choose(String note) => setState(() {
    _open = note;
    _drawer = false;
  });

  void _delete(String note) {
    final List<String> before = _notes;
    setState(() {
      _asked = null;
      _notes = [..._notes]..remove(note);
    });
    _toasts.success(
      'Deleted $note',
      action: ToastAction(
        label: 'Undo',
        onPressed: () => setState(() => _notes = before),
      ),
    );
  }

  @override
  void dispose() {
    _toasts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WorkPage(
    theme: _theme,
    overlays: [
      ArcaneSonner(manager: _toasts, offset: 38),
      ArcaneDialog(
        title: 'Delete $_asked?',
        isOpen: _asked != null,
        onClose: () => setState(() => _asked = null),
        actions: [
          Button.outline(
            label: 'Keep',
            onPressed: () => setState(() => _asked = null),
          ),
          Button.destructive(
            label: 'Delete',
            onPressed: () => _delete(_asked!),
          ),
        ],
        child: const Text('The note goes for everybody.'),
      ),
    ],
    child: WorkFrame(
      toolbar: _toolbar(),
      side: WorkPane(
        label: 'Notes',
        open: true,
        drawer: _drawer,
        opener: 'open-notes',
        onDrawer: (open) => setState(() => _drawer = open),
        child: WorkMemo(inputs: (_notes, _open, _search), builder: _list),
      ),
      content: WorkMemo(
        inputs: (_open, _tab, _title, _size, _pinned),
        builder: _settings,
      ),
      footer: WorkBar.footer(start: [TextRun('${_notes.length} notes')]),
    ),
  );

  Widget _toolbar() => WorkBar(
    label: 'Editor',
    start: [
      WorkOnly.narrow(
        child: Button.ghost(
          id: 'open-notes',
          label: 'Notes',
          onPressed: () => setState(() => _drawer = !_drawer),
        ),
      ),
      const Text('Notebook', weight: FontWeight.w600),
    ],
  );

  Widget _list() => WorkColumn(
    children: [
      WorkSearch(
        id: 'find',
        label: 'Search notes',
        value: _search,
        onChanged: (words) => setState(() => _search = words),
      ),
      WorkIsland(
        fills: true,
        label: 'All notes',
        children: [
          WorkList(
            label: 'All notes',
            children: [
              for (final String note in _notes)
                if (note.toLowerCase().contains(_search.toLowerCase()))
                  WorkRow(
                    key: ValueKey<String>(note),
                    name: note,
                    active: note == _open,
                    tools: [
                      IconButtonMenu(
                        icon: ArcaneIcon.ellipsis,
                        semanticLabel: 'More for $note',
                        items: [
                          MenuItemAction(
                            label: 'Rename',
                            onSelect: () => _choose(note),
                          ),
                          MenuItemAction(
                            label: 'Delete',
                            destructive: true,
                            onSelect: () => setState(() => _asked = note),
                          ),
                        ],
                      ),
                    ],
                    onTap: () => _choose(note),
                  ),
            ],
          ),
        ],
      ),
    ],
  );

  Widget _settings() => Flex(
    direction: Axis.vertical,
    children: [
      WorkTabs<String>(
        id: 'views',
        label: 'Views',
        selected: _tab,
        onSelected: (tab) => setState(() => _tab = tab),
        tabs: const [WorkTab('Edit', 'Edit'), WorkTab('Preview', 'Preview')],
      ),
      WorkTabPanel(
        tabs: 'views',
        label: _tab,
        child: _tab == 'Preview'
            ? Text('$_title in $_open')
            : WorkProperties(
                children: [
                  WorkProperty(
                    label: 'Title',
                    controlId: 'title',
                    control: TextInput(
                      id: 'title',
                      value: _title,
                      onChanged: (title) => setState(() => _title = title),
                    ),
                  ),
                  WorkProperty(
                    label: 'Text size',
                    onReset: _size == 12
                        ? null
                        : () => setState(() => _size = 12),
                    control: ArcaneSlider(
                      value: _size,
                      min: 8,
                      max: 64,
                      step: 1,
                      ariaLabel: 'Text size',
                      onChanged: (size) => setState(() => _size = size),
                    ),
                  ),
                  WorkProperty(
                    label: 'Pinned',
                    control: ToggleSwitch(
                      value: _pinned,
                      label: '',
                      ariaLabel: 'Pinned',
                      onChanged: (pinned) => setState(() => _pinned = pinned),
                    ),
                  ),
                ],
              ),
      ),
    ],
  );
}
