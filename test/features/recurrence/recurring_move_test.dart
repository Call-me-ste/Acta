import 'package:flutter_test/flutter_test.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/core/database/occurrence_commands.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/recurrence/domain/recurrence_move.dart';
import 'package:planner/features/recurrence/move_recurring_item.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/features/todos/todo_recurrence.dart';
import 'package:planner/features/todos/todo_windows.dart';

void main() {
  late DatabaseService db;
  final first = DateTime(2026, 12, 14);
  DateTime day(int number) => DateTime(2026, 12, number);

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
  });
  tearDown(() => db.close());

  test('sposta una sola To do con la spunta, anche su una data già occupata',
      () async {
    final provider = TodoProvider(db);
    addTearDown(provider.dispose);
    await provider.addTodo(
      title: 'Spesa',
      dueDate: first,
      recurrenceRule: 'FREQ=DAILY;COUNT=4',
      location: 'Mercato',
      startMinutes: 480,
    );
    final original = provider.todos.single;
    await provider.completeOccurrence(original.id, day(15));
    moveRecurringItem(db,
        event: false,
        id: original.id,
        version: original.version,
        origin: day(15),
        target: day(16),
        scope: RecurrenceMoveScope.occurrence);
    provider.reload();

    final window = provider.todosByDay(first, day(19));
    expect(window.keys.toSet(), {first, day(16), day(17)});
    expect(window[day(16)], hasLength(2));
    final moved =
        window[day(16)]!.singleWhere((todo) => todo.id != original.id);
    expect(moved.completed, isTrue);
    expect(moved.location, 'Mercato');
    expect(moved.startMinutes, 480);
    expect(moved.recurrenceRule, isEmpty);
    expect(provider.isOccurrenceDone(original.id, day(16)), isFalse);
    expect(provider.isOccurrenceDone(original.id, day(15)), isFalse);
  });

  test('divide un evento quindicinale con COUNT senza cambiare la cadenza',
      () async {
    final provider = EventProvider(db);
    addTearDown(provider.dispose);
    final original = await provider.addEvent(
        title: 'Corso',
        start: DateTime(2026, 12, 14, 21),
        end: DateTime(2026, 12, 15, 1),
        recurrenceRule: 'FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,FR;COUNT=5');
    const noteId = 'appunti';
    db.notes.insert({'id': noteId, 'title': 'Appunti'});
    db.notes.insertLink({
      'id': 'link',
      'note_id': noteId,
      'entity_type': 'event',
      'entity_id': original.id,
    });
    final oldDay = day(18);
    db.markOccurrenceDone(
        itemId: original.id, day: oldDay, operationId: 'done');
    moveRecurringItem(db,
        event: true,
        id: original.id,
        version: original.version,
        origin: oldDay,
        target: day(20),
        scope: RecurrenceMoveScope.following);
    provider.reload();
    final occurrences =
        provider.occurrencesBetween(first, DateTime(2027, 1, 21));

    expect(occurrences.map((entry) => entry.date), [
      first,
      day(20),
      day(30),
      DateTime(2027, 1, 3),
      DateTime(2027, 1, 13),
    ]);
    expect(occurrences.first.event.id, original.id);
    final moved = occurrences[1];
    expect(moved.event.id, isNot(original.id));
    expect(moved.start, DateTime(2026, 12, 20, 21));
    expect(moved.end, DateTime(2026, 12, 21, 1));
    expect(provider.isOccurrenceDone(moved.event.id, day(20)), isTrue);
    expect(db.notes.linksOfEntity('event', moved.event.id).single['note_id'],
        noteId);
  });

  test('trasla l’intera serie con le conferme e rifiuta una versione superata',
      () async {
    final provider = EventProvider(db);
    addTearDown(provider.dispose);
    final event = await provider.addEvent(
        title: 'Fine mese',
        start: day(31),
        end: DateTime(2026, 12, 31, 1),
        recurrenceRule: 'FREQ=MONTHLY;UNTIL=2027-03-31');
    db.markOccurrenceDone(itemId: event.id, day: day(31), operationId: 'done');
    void move() => moveRecurringItem(db,
        event: true,
        id: event.id,
        version: event.version,
        origin: DateTime(2027, 1, 31),
        target: DateTime(2027, 2, 1),
        scope: RecurrenceMoveScope.series);
    move();
    expect(move, throwsA(isA<RecurringItemChanged>()));
    provider.reload();

    final occurrences =
        provider.occurrencesBetween(first, DateTime(2027, 4, 3));
    expect(occurrences.map((entry) => entry.date), [
      DateTime(2027, 1, 1),
      DateTime(2027, 2, 1),
      DateTime(2027, 4, 1),
    ]);
    expect(provider.events.single.id, event.id);
    expect(provider.isOccurrenceDone(event.id, day(31)), isFalse);
    expect(provider.isOccurrenceDone(event.id, DateTime(2027, 1, 1)), isTrue);
  });
}
