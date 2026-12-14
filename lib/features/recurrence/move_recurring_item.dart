import 'package:uuid/uuid.dart';

import '../../core/database/database_service.dart';
import '../../core/database/occurrence_commands.dart';
import '../notes/domain/note_link.dart';
import 'domain/recurrence_expansion.dart';
import 'domain/recurrence_move.dart';
import 'domain/recurrence_rule.dart';

class RecurringItemChanged implements Exception {
  const RecurringItemChanged();
}

/// Le due parti della serie, le conferme e la coda Drive cambiano insieme.
void moveRecurringItem(
  DatabaseService db, {
  required bool event,
  required String id,
  required int version,
  required DateTime origin,
  required DateTime target,
  required RecurrenceMoveScope scope,
  Map<String, Object?>? edited,
  void Function(String)? writeNoteLinks,
}) {
  const uuid = Uuid();
  final from = moveDay(origin, 0);
  final to = moveDay(target, 0);
  if (from == to) return;
  final entity = event ? 'event' : 'todo';
  final startColumn = event ? 'start_time' : 'due_date';

  db.runInTransaction(() {
    final row = db.entities.rowById(entity, id);
    final rawStart = row?[startColumn] as int?;
    final rule = RecurrenceRule.tryParse(row?['recurrence_rule'] as String?);
    if (row == null ||
        row['version'] != version ||
        rawStart == null ||
        rule == null) {
      throw const RecurringItemChanged();
    }
    final start = DateTime.fromMillisecondsSinceEpoch(rawStart);
    if (expandOccurrences(rule, start: start, rangeStart: from, rangeEnd: from)
        .isEmpty) {
      throw const RecurringItemChanged();
    }
    final move = RecurrenceMove(
      rule: rule,
      start: start,
      origin: from,
      target: to,
      scope: scope,
    );
    final now = DateTime.now();
    final remaining = move.remaining;
    final newId = remaining == null ? id : uuid.v4();
    final done = db.occurrences
        .doneDays(id)
        .where((day) =>
            move.includes(day) &&
            expandOccurrences(rule,
                    start: start, rangeStart: day, rangeEnd: day)
                .isNotEmpty)
        .toList();
    final moved = move.moved;

    void upsert(String kind, Map<String, Object?> data) {
      final itemId = data['id'] as String;
      db.entities.replace(kind, itemId, data);
      db.outbox.enqueue(
        operationId: uuid.v4(),
        entity: kind,
        entityId: itemId,
        operation: 'upsert',
        version: data['version'] as int,
        updatedAt: data['updated_at'] as int,
        payload: data,
      );
    }

    if (remaining != null) {
      upsert(entity, {
        ...row,
        'recurrence_rule': remaining.toRuleString(),
        'version': version + 1,
        'updated_at': now.millisecondsSinceEpoch,
      });
    }

    final data = {...row, ...?edited};
    final templateDay =
        DateTime.fromMillisecondsSinceEpoch(data[startColumn] as int);
    final dayOffset = calendarDayDifference(templateDay, move.newStart);
    final newRule =
        edited == null || edited['recurrence_rule'] == rule.toRuleString()
            ? moved?.toRuleString()
            : (scope == RecurrenceMoveScope.occurrence
                ? null
                : edited['recurrence_rule'] as String?);
    upsert(entity, {
      ...data,
      'id': newId,
      startColumn: _moveTime(templateDay, dayOffset).millisecondsSinceEpoch,
      if (event)
        'end_time': _moveTime(
                DateTime.fromMillisecondsSinceEpoch(data['end_time'] as int),
                dayOffset)
            .millisecondsSinceEpoch,
      if (!event && scope == RecurrenceMoveScope.occurrence)
        'completed': done.isNotEmpty ? 1 : 0,
      'recurrence_rule': newRule ?? '',
      'version': newId == id ? version + 1 : 1,
      'updated_at': now.millisecondsSinceEpoch,
    });

    if (newId != id) {
      for (final link in db.notes.linksOfEntity(entity, id)) {
        final noteId = link['note_id'] as String;
        upsert(
            'note_link',
            NoteLink(
              id: NoteLink.idFor(noteId, entity, newId),
              noteId: noteId,
              entityType: entity,
              entityId: newId,
              createdAt: now,
              updatedAt: now,
              version: 1,
            ).toParams());
      }
    }
    writeNoteLinks?.call(newId);

    // Prima azzera le chiavi vecchie: con uno spostamento di un giorno una
    // data di destinazione può coincidere con una delle altre date d'origine.
    for (final day in done) {
      db.reopenOccurrenceInTransaction(
          itemId: id, day: day, operationId: uuid.v4());
    }
    if (event || scope != RecurrenceMoveScope.occurrence) {
      for (final day in done) {
        db.markOccurrenceDoneInTransaction(
          itemId: newId,
          day: moveDay(day, move.displacement),
          operationId: uuid.v4(),
        );
      }
    }
  });
}

DateTime _moveTime(DateTime date, int days) => DateTime(
      date.year,
      date.month,
      date.day + days,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
