import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/storage_failure.dart';
import '../../features/events/domain/event.dart';
import '../../features/events/event_provider.dart';
import '../../features/recurrence/domain/recurrence_expansion.dart';
import '../../features/recurrence/domain/recurrence_move.dart';
import '../../features/recurrence/domain/recurrence_rule.dart';
import '../../features/todos/domain/todo.dart';
import '../../features/todos/todo_provider.dart';
import '../shared/confirm_delete.dart';
import '../shared/motion.dart';
import '../shared/undo.dart';

enum _DeleteScope { occurrence, series }

Future<bool> deleteFromForm(
  BuildContext context, {
  required String title,
  required bool isEvent,
  Event? event,
  Todo? todo,
  DateTime? day,
}) =>
    deleteItem(
      context,
      what:
          title.trim().isEmpty ? (isEvent ? 'evento' : 'To do') : title.trim(),
      event: event,
      todo: todo,
      day: day,
    );

Future<bool> deleteItem(
  BuildContext context, {
  required String what,
  Event? event,
  Todo? todo,
  DateTime? day,
}) async {
  final id = event?.id ?? todo?.id;
  if (id == null) return false;

  final events = event == null ? null : context.read<EventProvider>();
  final todos = todo == null ? null : context.read<TodoProvider>();
  Event? currentEvent() =>
      events?.events.where((item) => item.id == id).firstOrNull;
  Todo? currentTodo() =>
      todos?.todos.where((item) => item.id == id).firstOrNull;

  final initialEvent = currentEvent();
  final initialTodo = currentTodo();
  final version = initialEvent?.version ?? initialTodo?.version;
  if (version == null) return false;

  final start = initialEvent?.start ?? initialTodo?.dueDate;
  final rule = RecurrenceRule.tryParse(
      initialEvent?.recurrenceRule ?? initialTodo?.recurrenceRule);
  final occurrence = rule != null && start != null
      ? day == null
          ? recurrenceDay(rule, start, start)
          : expandOccurrences(rule,
                  start: start, rangeStart: day, rangeEnd: day)
              .firstOrNull
      : null;

  final scope = rule == null
      ? (await confirmDelete(context, what) ? _DeleteScope.series : null)
      : await _askScope(context, what, occurrence);
  if (scope == null || !context.mounted) return false;

  final messenger = ScaffoldMessenger.of(context);
  void showFailure(String message) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  if ((currentEvent()?.version ?? currentTodo()?.version) != version) {
    showFailure('La voce è cambiata. Riaprila e riprova.');
    return false;
  }

  Future<void> updateRule(RecurrenceRule changed) async {
    if (currentEvent() case final Event latest) {
      await events!.updateEvent(latest.copyWith(
        recurrenceRule: changed.toRuleString(),
      ));
    } else if (currentTodo() case final Todo latest) {
      await todos!.updateTodo(latest.copyWith(
        recurrenceRule: changed.toRuleString(),
      ));
    }
  }

  Future<void> undoSafely(Future<void> Function() undo) async {
    try {
      await undo();
    } catch (error) {
      showFailure(isDeviceStorageFull(error)
          ? deviceStorageFullMessage
          : 'Impossibile annullare la cancellazione.');
    }
  }

  try {
    if (scope == _DeleteScope.occurrence) {
      final original = rule!;
      final excluded = recurrenceExclusionDay(original, occurrence!);
      await updateRule(original.withCalendar(
        excluded: {...original.excluded, excluded},
      ));
      if (messenger.mounted) {
        showUndoSnackBarOn(messenger,
            message: 'Occorrenza eliminata',
            onUndo: () => undoSafely(() async {
                  final latestEvent = currentEvent();
                  final latestTodo = currentTodo();
                  final latestStart = latestEvent?.start ?? latestTodo?.dueDate;
                  final latest = RecurrenceRule.tryParse(
                      latestEvent?.recurrenceRule ??
                          latestTodo?.recurrenceRule);
                  if (latest == null ||
                      latestStart != start ||
                      latest.withCalendar(excluded: const {}).toRuleString() !=
                          original.withCalendar(
                              excluded: const {}).toRuleString()) {
                    showFailure(
                        'La serie è cambiata. Impossibile ripristinare la data.');
                    return;
                  }
                  if (latest.excluded.contains(excluded)) {
                    await updateRule(latest.withCalendar(
                      excluded: {...latest.excluded}..remove(excluded),
                    ));
                  }
                }));
      }
      return true;
    }

    final Future<void> Function() restore;
    if (initialEvent != null) {
      await events!.deleteEvent(id);
      restore = () => events.restoreEvent(initialEvent);
    } else {
      await todos!.deleteTodo(id);
      restore = () => todos.restoreTodo(initialTodo!);
    }
    if (messenger.mounted) {
      showUndoSnackBarOn(
        messenger,
        message: rule != null
            ? 'Serie eliminata'
            : initialEvent != null
                ? 'Evento eliminato'
                : 'To do eliminato',
        onUndo: () => undoSafely(restore),
      );
    }
    return true;
  } catch (error) {
    showFailure(isDeviceStorageFull(error)
        ? deviceStorageFullMessage
        : 'Impossibile eliminare la voce. Riprova.');
    return false;
  }
}

Future<_DeleteScope?> _askScope(
  BuildContext context,
  String what,
  DateTime? occurrence,
) {
  final date = occurrence == null
      ? null
      : MaterialLocalizations.of(context).formatFullDate(occurrence);
  return showActaDialog<_DeleteScope>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Eliminare $what?'),
      content: Text(date == null
          ? 'Apri una data della serie dal calendario per eliminarla singolarmente.'
          : 'Ripetizione del $date'),
      actionsOverflowAlignment: OverflowBarAlignment.end,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Annulla'),
        ),
        if (date != null)
          TextButton(
            onPressed: () => Navigator.pop(ctx, _DeleteScope.occurrence),
            child: const Text('Solo questa occorrenza'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, _DeleteScope.series),
          child: const Text('Tutta la serie'),
        ),
      ],
    ),
  );
}
