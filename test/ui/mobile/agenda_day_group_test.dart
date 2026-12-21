import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/domain/event.dart';
import 'package:planner/features/events/domain/event_occurrence.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/recurrence/domain/recurrence_rule.dart';
import 'package:planner/features/todos/domain/todo.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/theme/color_resolver.dart';
import 'package:planner/ui/mobile/agenda_day_group.dart';
import 'package:planner/ui/mobile/agenda_event_box.dart';

import '../../support/theme_providers.dart';

/// Il gruppo del giorno e il box dell'evento, da soli: il colore del box, dove
/// stanno titolo e orario, e l'ordine dentro il gruppo.
void main() {
  late DatabaseService db;

  final giorno = DateTime(2026, 9, 14, 9);

  EventOccurrence occorrenza({
    required String titolo,
    int ora = 9,
    int colorIndex = 0,
    bool allDay = false,
  }) {
    final start = DateTime(2026, 9, 14, ora);
    final end =
        allDay ? DateTime(2026, 9, 15) : start.add(const Duration(hours: 2));
    return EventOccurrence(
      event: Event(
        id: 'e-$titolo',
        title: titolo,
        start: start,
        end: end,
        allDay: allDay,
        colorIndex: colorIndex,
      ),
      date: DateTime(2026, 9, 14),
      start: start,
      end: end,
    );
  }

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
  });

  tearDown(() => db.close());

  Future<void> apri(
    WidgetTester tester, {
    List<EventOccurrence> allDay = const [],
    List<EventOccurrence> timed = const [],
    List<Todo> todos = const [],
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ...themeProviders(db),
          ChangeNotifierProvider(create: (_) => EventProvider(db)),
          ChangeNotifierProvider(create: (_) => TodoProvider(db)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AgendaDayGroup(
              day: giorno,
              allDay: allDay,
              timed: timed,
              todos: todos,
              oggi: giorno,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lo swipe sul To do ricorrente elimina la data dell’Agenda',
      (tester) async {
    final provider = TodoProvider(db);
    addTearDown(provider.dispose);
    await provider.addTodo(
      title: 'Ritira il pacco',
      dueDate: DateTime(2026, 9, 13),
      recurrenceRule: 'FREQ=DAILY;COUNT=3',
    );
    final todo = provider.todos.single;
    await apri(tester, todos: [todo]);
    await tester.drag(find.byType(Dismissible), const Offset(-550, 0));
    await tester.pumpAndSettle();
    expect(find.text('Tutta la serie'), findsOneWidget);
    await tester.tap(find.text('Solo questa occorrenza'));
    await tester.pumpAndSettle();

    final rule = RecurrenceRule.tryParse(
        db.getTodos().single['recurrence_rule'] as String)!;
    expect(rule.excluded, {DateUtils.dateOnly(giorno)});
    expect(tester.takeException(), isNull);
  });

  testWidgets('la superficie segue il tema, la barra identifica l’evento',
      (tester) async {
    await apri(tester, timed: [occorrenza(titolo: 'Lezione', colorIndex: 3)]);

    final event = find.byType(AgendaEventBox);
    final scheme = Theme.of(tester.element(event)).colorScheme;
    final card = tester.widget<Material>(
      find.descendant(of: event, matching: find.byType(Material)),
    );
    final bar = tester.widget<Container>(
      find.byKey(const ValueKey('agenda-event-accent')),
    );
    final accent = (bar.decoration! as BoxDecoration).color!;
    expect(card.color, scheme.surfaceContainer);
    expect(accent,
        ColorResolver.indicatorOn(const Color(0xFF87C55F), card.color!));
  });

  testWidgets('titolo a sinistra, orario a destra', (tester) async {
    await apri(tester, timed: [occorrenza(titolo: 'Lezione')]);
    await tester.binding.setSurfaceSize(null);

    final titolo = tester.getRect(find.text('Lezione'));
    final orario = tester.getRect(find.text('09:00 - 11:00'));

    expect(titolo.left, lessThan(orario.left));
    expect(titolo.right, lessThanOrEqualTo(orario.left));
    // Sulla stessa riga, non uno sotto l'altro.
    expect(titolo.center.dy, closeTo(orario.center.dy, 1));
  });

  testWidgets('titoli completi e dettagli leggibili su una agenda stretta',
      (tester) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const evento = 'Riunione con il gruppo per preparare il prossimo incontro';
    const todo = 'Ritirare i documenti e portarli in ufficio prima di pranzo';

    await apri(
      tester,
      timed: [occorrenza(titolo: evento)],
      todos: [
        Todo(
            id: 'agenda-lungo',
            title: todo,
            dueDate: giorno,
            startMinutes: 750,
            priority: 3),
      ],
    );

    for (final titolo in [evento, todo]) {
      final finder = find.text(titolo);
      final text = tester.widget<Text>(finder);
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: titolo.length),
      );
      expect(text.maxLines, isNull);
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(boxes.map((box) => box.top).toSet().length, greaterThan(1));
      expect(
          paragraph.getBoxesForSelection(
            TextSelection(
                baseOffset: titolo.length - 1, extentOffset: titolo.length),
          ),
          isNotEmpty);
    }
    expect(tester.getTopLeft(find.text('09:00 - 11:00')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text(evento)).dy));
    expect(find.textContaining('dalle '), findsOneWidget);
    expect(find.text('Urgente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('i tutto-il-giorno stanno in cima, e senza orario',
      (tester) async {
    await apri(
      tester,
      allDay: [occorrenza(titolo: 'Compleanno', allDay: true, colorIndex: 5)],
      timed: [occorrenza(titolo: 'Lezione')],
    );

    final compleanno = tester.getRect(find.text('Compleanno'));
    final lezione = tester.getRect(find.text('Lezione'));

    expect(compleanno.top, lessThan(lezione.top), reason: 'prima lui');
    // Un evento di giornata intera non ha un orario da dire: le 00:00 e le 23:59
    // sono gli orari veri dell'evento, non qualcosa da mostrare.
    expect(find.textContaining('00:00'), findsNothing);
  });

  testWidgets('l\'intestazione dice il giorno e la linea scende per il gruppo',
      (tester) async {
    await apri(
      tester,
      allDay: const [],
      timed: [occorrenza(titolo: 'Lezione')],
      todos: [Todo(id: 't1', title: 'Bolletta', dueDate: giorno)],
    );

    expect(find.text('14'), findsOneWidget);
    expect(find.text('lun'), findsOneWidget);

    // L'intestazione copre il tratto iniziale della linea senza misurare
    // due volte le righe del gruppo.
    final linea = find.byWidgetPredicate(
      (widget) => widget is Container && widget.constraints?.maxWidth == 2,
    );
    final rettangolo = tester.getRect(linea);
    final header = find.byKey(const ValueKey('agenda-day-header'));
    final areaHeader = tester.getRect(header);

    expect(tester.widget<ColoredBox>(header).color.a, 1);
    expect(areaHeader.contains(rettangolo.topCenter), isTrue);
    expect(
      areaHeader.bottom,
      greaterThanOrEqualTo(tester.getRect(find.text('lun')).bottom),
    );
    expect(rettangolo.bottom - areaHeader.bottom, greaterThan(8));
    // Scende **fino in fondo al gruppo**: è quello che tiene insieme
    // l'intestazione e le righe.
    expect(
      rettangolo.bottom,
      closeTo(tester.getRect(find.byType(AgendaDayGroup)).bottom, 1),
    );
  });
}
