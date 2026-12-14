import 'package:flutter/material.dart';
import '../../features/notes/item_note_draft.dart';
import '../../features/notes/note_provider.dart';
import '../../theme/design_tokens.dart';
import 'note_editor_navigation.dart';

class ItemNoteLinks extends StatelessWidget {
  const ItemNoteLinks({
    super.key,
    required this.draft,
    required this.provider,
    required this.recurring,
  });

  final ItemNoteDraft draft;
  final NoteProvider provider;
  final bool recurring;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: draft,
        builder: (context, _) {
          final count = draft.linked.length;
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.sticky_note_2_outlined),
            title:
                Text(count == 0 ? 'Note collegate' : 'Note collegate ($count)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => _LinkedNotesPage(
                  draft: draft,
                  provider: provider,
                  recurring: recurring,
                ),
              ));
            },
          );
        },
      );
}

class _LinkedNotesPage extends StatelessWidget {
  const _LinkedNotesPage({
    required this.draft,
    required this.provider,
    required this.recurring,
  });

  final ItemNoteDraft draft;
  final NoteProvider provider;
  final bool recurring;

  Future<void> _pick(BuildContext context) async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
          builder: (_) => _NotePicker(provider: provider, draft: draft)),
    );
    if (context.mounted && id != null) draft.link(id);
  }

  Future<void> _create(BuildContext context) async {
    final note =
        await createNoteInEditor(context, provider, discardUntouched: true);
    if (context.mounted && note != null) draft.link(note.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Note collegate')),
        body: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([draft, provider]),
            builder: (context, _) {
              final linked = draft.linked.toList();
              final added = draft.added;
              final actions = [
                ListTile(
                  leading: const Icon(Icons.link),
                  title: const Text('Collega una nota'),
                  onTap: () => _pick(context),
                ),
                ListTile(
                  leading: const Icon(Icons.note_add_outlined),
                  title: const Text('Crea una nota'),
                  onTap: () => _create(context),
                ),
                if (recurring)
                  const ListTile(
                      title: Text('Le note sono collegate a tutta la serie.')),
              ];
              return ListView.builder(
                itemCount: actions.length + linked.length,
                itemBuilder: (context, index) {
                  if (index < actions.length) return actions[index];
                  final id = linked[index - actions.length];
                  final note = provider.byId(id);
                  return _row(
                    title: note == null
                        ? 'Nota non disponibile'
                        : _title(note.title),
                    subtitle:
                        added.contains(id) ? 'Collegamento da salvare' : null,
                    remove: () => draft.unlink(id),
                    open: note == null
                        ? null
                        : () => openNoteEditor(context, provider, note),
                  );
                },
              );
            },
          ),
        ),
      );

  Widget _row({
    required String title,
    required VoidCallback remove,
    String? subtitle,
    VoidCallback? open,
  }) =>
      ListTile(
        leading: const Icon(Icons.sticky_note_2_outlined),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        onTap: open,
        trailing: IconButton(
          tooltip: 'Rimuovi collegamento',
          onPressed: remove,
          icon: const Icon(Icons.link_off),
        ),
      );
}

String _title(String title) => title.trim().isEmpty ? 'Senza titolo' : title;

class _NotePicker extends StatefulWidget {
  const _NotePicker({required this.provider, required this.draft});

  final NoteProvider provider;
  final ItemNoteDraft draft;

  @override
  State<_NotePicker> createState() => _NotePickerState();
}

class _NotePickerState extends State<_NotePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Collega una nota')),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.page),
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Cerca nelle note',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: widget.provider,
                  builder: (context, _) {
                    final linked = widget.draft.linked.toSet();
                    final notes = widget.provider
                        .search(_query)
                        .where((note) => !linked.contains(note.id))
                        .toList();
                    if (notes.isEmpty) {
                      return Center(
                          child: Text(_query.trim().isEmpty
                              ? 'Nessuna altra nota da collegare'
                              : 'Nessuna nota trovata'));
                    }
                    return ListView.builder(
                      itemCount: notes.length,
                      itemBuilder: (context, index) {
                        final note = notes[index];
                        return ListTile(
                          title: Text(_title(note.title)),
                          leading: const Icon(Icons.sticky_note_2_outlined),
                          onTap: () => Navigator.pop(context, note.id),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
}
