import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/domain/event_series.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/notifications/domain/reminder_plan.dart';
import 'package:planner/features/notifications/domain/reminder_planner.dart';
import 'package:planner/features/todos/todo_entry.dart';
import 'package:planner/features/recurrence/domain/recurrence_expansion.dart';
import 'package:planner/features/recurrence/domain/recurrence_rule.dart';
import 'package:planner/features/todos/todo_recurrence.dart';
import 'package:planner/features/settings/app_settings_controller.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/ui/mobile/item_detail_row.dart';
import 'package:planner/ui/mobile/item_detail_sheet.dart';
import 'package:planner/ui/mobile/item_form.dart';

import '../../support/theme_providers.dart';

/// Il tocco apre la **scheda**, non il form: modificare è una scelta esplicita.
void main() {
  late DatabaseService db;
  late EventProvider eventi;
  late TodoProvider todos;

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
    eventi = EventProvider(db);
    todos = TodoProvider(db);
  });

  tearDown(() => db.close());

  Future<void> apri(
      WidgetTester tester, Future<void> Function(BuildContext) onTap) {
    return tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<DatabaseService>.value(value: db),
          ChangeNotifierProvider<EventProvider>.value(value: eventi),
          ChangeNotifierProvider<TodoProvider>.value(value: todos),
          ...themeProviders(db),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  onTap(context);
                },
                child: const Text('apri'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('il todo apre la scheda con Modifica esplicito', (tester) async {
    await todos.addTodo(title: 'Comprare latte', priority: 2);
    final todo = todos.todos.single;
    await apri(
      tester,
      (context) => showItemDetail(context, todo: todo),
    );

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();

    expect(find.text('Comprare latte'), findsOneWidget);
    expect(find.text('To do'), findsOneWidget);
    expect(find.textContaining('Priorità: Alta'), findsOneWidget);
    expect(find.byKey(const ValueKey('dettaglio-modifica')), findsOneWidget);
    expect(find.byType(ItemForm), findsNothing);

    await tester.tap(find.byKey(const ValueKey('dettaglio-modifica')));
    await tester.pumpAndSettle();
    expect(find.byType(ItemForm), findsOneWidget);
  });

  testWidgets('l\'evento apre la scheda con orario e Modifica', (tester) async {
    final settings = AppSettingsController(db.settings);
    addTearDown(settings.dispose);
    settings.setTimeFormat(TimeFormatPreference.ore24);
    await eventi.addEvent(
      title: 'Dentista',
      start: DateTime(2026, 10, 23, 9),
      end: DateTime(2026, 10, 23, 10),
      location: 'Via Roma 1',
    );
    final evento = eventi.events.single;
    await apri(
      tester,
      (context) => showItemDetail(context, event: evento),
    );

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();

    expect(find.text('Dentista'), findsOneWidget);
    expect(find.text('Evento'), findsOneWidget);
    final righe = tester.widgetList<ItemDetailRow>(find.byType(ItemDetailRow));
    expect(righe.first.testo, contains('09:00'));
    expect(find.textContaining('Via Roma 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('dettaglio-elimina')), findsOneWidget);
  });

  testWidgets('dalla scheda si spunta un todo', (tester) async {
    await todos.addTodo(title: 'Pane');
    final todo = todos.todos.single;
    await apri(
      tester,
      (context) => showItemDetail(context, todo: todo),
    );

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dettaglio-spunta')));
    await tester.pumpAndSettle();

    expect(todos.todos.single.completed, isTrue);
  });

  for (final isEvent in [true, false]) {
    final kind = isEvent ? 'evento' : 'To do';
    testWidgets('$kind ricorrente: annulla, elimina una data e ripristina',
        (tester) async {
      final anchor = DateTime(2026, 12, 14, 9);
      final first = DateTime(2026, 12, 15);
      final selected = DateTime(2026, 12, 16);
      final last = DateTime(2026, 12, 17);
      final rule = const RecurrenceRule(
        frequency: RecurrenceFrequency.daily,
        count: 3,
        offsetDays: 1,
      ).toRuleString();
      if (isEvent) {
        await eventi.addEvent(
          title: 'Turno',
          start: anchor,
          end: DateTime(2026, 12, 15, 10),
          recurrenceRule: rule,
        );
      } else {
        await todos.addTodo(
            title: 'Turno', dueDate: anchor, recurrenceRule: rule);
        await todos.completeOccurrence(todos.todos.single.id, selected);
      }

      List<DateTime> dates() => expandOccurrences(
            RecurrenceRule.tryParse(isEvent
                ? eventi.events.single.recurrenceRule
                : todos.todos.single.recurrenceRule)!,
            start: anchor,
            rangeStart: first,
            rangeEnd: DateTime(2026, 12, 18),
          );

      List<DateTime> reminderDays() => [
            for (final reminder in planReminders(ReminderInputs(
              now: first,
              occurrences: isEvent
                  ? occurrencesOfEvent(eventi.events.single,
                      from: first, to: DateTime(2026, 12, 19))
                  : const [],
              todos: isEvent ? const [] : todos.todos,
              doneOccurrences: const {},
              eventLead: 0,
              todoLead: 0,
              todoMinuteOfDay: 540,
              allDayMinuteOfDay: 540,
              soundDefault: true,
            )))
              DateUtils.dateOnly(reminder.when),
          ];

      await apri(
          tester,
          (context) => showItemDetail(
                context,
                event: isEvent ? eventi.events.single : null,
                todo: isEvent ? null : todos.todos.single,
                day: selected,
              ));
      await tester.tap(find.text('apri'));
      await tester.pumpAndSettle();
      final delete = find.byKey(const ValueKey('dettaglio-elimina'));
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();
      expect(dates(), [first, selected, last]);

      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Solo questa occorrenza'));
      await tester.pumpAndSettle();
      expect(dates(), [first, last]);
      expect(reminderDays(), [first, last]);
      eventi.reload();
      todos.reload();
      expect(dates(), [first, last]);
      expect(db.outbox.pending().last['operation'], 'upsert');
      if (!isEvent) {
        expect(todos.isOccurrenceDone(todos.todos.single.id, selected), isTrue);
      }

      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();
      expect(dates(), [first, selected, last]);
      expect(reminderDays(), [first, selected, last]);
    });

    testWidgets('$kind ricorrente: elimina tutta la serie e ripristina',
        (tester) async {
      final day = DateTime(2026, 12, 16, 9);
      const rule = 'FREQ=DAILY;COUNT=3';
      if (isEvent) {
        await eventi.addEvent(
          title: 'Visita',
          start: day,
          end: day.add(const Duration(hours: 1)),
          recurrenceRule: rule,
        );
      } else {
        await todos.addTodo(
            title: 'Visita', dueDate: day, recurrenceRule: rule);
      }
      await apri(
          tester,
          (context) => showItemDetail(
                context,
                event: isEvent ? eventi.events.single : null,
                todo: isEvent ? null : todos.todos.single,
                day: day,
              ));
      await tester.tap(find.text('apri'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dettaglio-elimina')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tutta la serie'));
      await tester.pumpAndSettle();
      expect(isEvent ? eventi.events.length : todos.todos.length, 0);
      expect(db.outbox.pending().last['operation'], 'delete');
      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();
      expect(
          isEvent
              ? eventi.events.single.recurrenceRule
              : todos.todos.single.recurrenceRule,
          rule);
    });
  }

  testWidgets('il To do con l’ultima data eliminata non ricompare in elenco',
      (tester) async {
    final day = DateUtils.dateOnly(DateTime.now());
    await todos.addTodo(
      title: 'Ultima data',
      dueDate: day,
      recurrenceRule: 'FREQ=DAILY;COUNT=1',
    );
    await apri(
        tester,
        (context) => showItemDetail(
              context,
              todo: todos.todos.single,
              day: day,
            ));
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dettaglio-elimina')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solo questa occorrenza'));
    await tester.pumpAndSettle();
    expect(TodoEntry.of(todos.todos.single, todos).pastSegment, isTrue);
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();
    expect(TodoEntry.of(todos.todos.single, todos).next, day);
  });
}
