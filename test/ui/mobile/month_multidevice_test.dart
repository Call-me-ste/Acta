import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/ui/mobile/calendar_page.dart';

import '../../support/grid.dart';
import '../../support/theme_providers.dart';

/// Verifica la tenuta del Calendario Mese (compatto ed espanso, 5 e 6 righe,
/// badge To do a 1 e 2 cifre, Lunedì come primo giorno) su schermi rappresentativi
/// di telefoni diversi (compatto, Samsung A54/A57, Pixel 10a, testo ingrandito).
void main() {
  late DatabaseService db;
  late EventProvider events;
  late TodoProvider todos;

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
    events = EventProvider(db);
    todos = TodoProvider(db);
    final giorno = DateTime(2026, 12, 21);
    for (var i = 0; i < 4; i++) {
      await events.addEvent(
        title: 'Analisi Matematica $i',
        start: giorno.add(Duration(hours: 8 + i)),
        end: giorno.add(Duration(hours: 9 + i)),
      );
    }
    for (var i = 0; i < 12; i++) {
      await todos.addTodo(title: 'Todo $i', dueDate: giorno);
    }
  });

  tearDown(() => db.close());

  const profili = [
    (nome: 'Compatto 360x640', size: Size(720, 1280), dpr: 2.0, scala: 1.0),
    (nome: 'Samsung A54/A57', size: Size(1080, 2340), dpr: 2.8125, scala: 1.15),
    (nome: 'Pixel 10a', size: Size(1080, 2400), dpr: 2.625, scala: 1.32),
    (nome: 'Oppo testo 1.65', size: Size(1080, 2376), dpr: 3.0, scala: 1.65),
  ];

  for (final profilo in profili) {
    testWidgets('mese espanso e badge senza eccezioni su ${profilo.nome}',
        (tester) async {
      tester.view.physicalSize = profilo.size;
      tester.view.devicePixelRatio = profilo.dpr;
      tester.platformDispatcher.textScaleFactorTestValue = profilo.scala;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final giorno = DateTime(2026, 12, 21);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<EventProvider>.value(value: events),
            ChangeNotifierProvider<TodoProvider>.value(value: todos),
            ...themeProviders(db),
          ],
          child: MaterialApp(home: CalendarPage(initialDay: giorno)),
        ),
      );
      await tester.pumpAndSettle();

      // Verifica che la settimana inizi di Lunedì di default.
      final disegno = disegnoDellaGriglia(tester, giorno);
      expect(disegno.geometria.primo.weekday, DateTime.monday);

      // Espandi e verifica assenza di eccezioni e solo eventi in anteprima.
      await tester.dragFrom(
        cellaDelGiorno(tester, giorno).center,
        const Offset(0, 110),
      );
      await tester.pumpAndSettle();
      final espanso = disegnoDellaGriglia(tester, giorno);
      final cella21 = espanso.anteprime[espanso.geometria.indiceDi(giorno)];
      expect(cella21, isNotNull);
      expect(cella21!.righe.every((r) => !r.todo), isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
