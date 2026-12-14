import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/storage_failure.dart';
import '../../features/events/event_provider.dart';
import '../../features/notes/domain/note.dart';
import '../../features/notes/note_provider.dart';
import '../../features/todos/todo_provider.dart';
import 'note_editor_page.dart';

Future<void> openNoteEditor(
    BuildContext context, NoteProvider provider, Note note) {
  final eventi = context.read<EventProvider?>();
  final todos = context.read<TodoProvider?>();
  return Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider.value(
      value: provider,
      child: NoteEditorPage(note: note, eventi: eventi, todos: todos),
    ),
  ));
}

Future<Note?> createNoteInEditor(
  BuildContext context,
  NoteProvider provider, {
  String? folderId,
  bool discardUntouched = false,
}) async {
  final Note created;
  try {
    created = await provider.addNote(folderId: folderId);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isDeviceStorageFull(error)
            ? deviceStorageFullMessage
            : 'Impossibile creare la nota. Riprova.'),
      ));
    }
    return null;
  }
  if (!context.mounted) return null;
  await openNoteEditor(context, provider, created);

  final saved = provider.byId(created.id);
  if (saved == null) return null;
  // Keep the normal editor's autosave. Only an untouched empty note opened
  // from a link picker is treated as cancelling note creation.
  if (discardUntouched &&
      saved.version == created.version &&
      saved.title.isEmpty &&
      saved.content.isEmpty &&
      provider.linksOfNote(saved.id).isEmpty &&
      provider.linksOfEntity('note', saved.id).isEmpty) {
    try {
      await provider.deleteNote(saved.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('La nota vuota è rimasta nella scheda Note.'),
        ));
      }
    }
    return null;
  }
  return saved;
}
