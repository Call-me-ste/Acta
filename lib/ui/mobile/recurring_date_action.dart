import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/database/database_service.dart';
import '../../features/events/event_provider.dart';
import '../../features/notes/note_provider.dart';
import '../../features/recurrence/domain/recurrence_move.dart';
import '../../features/recurrence/move_recurring_item.dart';
import '../../features/todos/todo_provider.dart';

Future<RecurrenceMoveScope?> askRecurrenceMoveScope(BuildContext context) =>
    showDialog<RecurrenceMoveScope>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Quali date vuoi spostare?'),
        children: [
          for (final (scope, label) in const [
            (RecurrenceMoveScope.occurrence, 'Solo questa data'),
            (RecurrenceMoveScope.following, 'Questa e le successive'),
            (RecurrenceMoveScope.series, 'Tutta la serie'),
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, scope),
              child: Text(label),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annulla'),
          ),
        ],
      ),
    );

void saveRecurringDate(
  BuildContext context, {
  required bool event,
  required String id,
  required int version,
  required DateTime origin,
  required DateTime target,
  required RecurrenceMoveScope scope,
  Map<String, Object?>? edited,
  void Function(String)? writeNoteLinks,
}) {
  moveRecurringItem(
    context.read<DatabaseService>(),
    event: event,
    id: id,
    version: version,
    origin: origin,
    target: target,
    scope: scope,
    edited: edited,
    writeNoteLinks: writeNoteLinks,
  );
  if (event) {
    context.read<EventProvider>().reload();
  } else {
    context.read<TodoProvider>().reload();
  }
  context.read<NoteProvider?>()?.refreshItemLinks();
}
