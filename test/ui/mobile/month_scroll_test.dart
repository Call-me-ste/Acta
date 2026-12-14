import 'dart:ui' show GestureSettings;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/ui/mobile/calendar_page.dart';
import 'package:planner/ui/mobile/month_header.dart';
import 'package:planner/ui/mobile/month_view.dart';

import '../../support/theme_providers.dart';
import '../../support/grid.dart';

/// La vista mese si **scorre**: la griglia sale e gli eventi del giorno prendono
/// lo spazio. È la richiesta dell'utente, e il caso che contava era quello
/// **vuoto**: senza eventi non c'era niente da scorrere e il mese restava
/// bloccato.
void main() {
  late DatabaseService db;
  late EventProvider events;

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
    events = EventProvider(db);
  });

  tearDown(() => db.close());

  Future<void> pumpPagina(WidgetTester tester, DateTime day,
      {double width = 1080}) async {
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<EventProvider>.value(value: events),
          ChangeNotifierProvider(create: (_) => TodoProvider(db)),
          ...themeProviders(db),
        ],
        child: MaterialApp(home: CalendarPage(initialDay: day)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('scorrendo, la griglia sale e restano gli eventi',
      (tester) async {
    for (var i = 0; i < 8; i++) {
      await events.addEvent(
        title: 'Evento $i',
        start: DateTime(2026, 9, 14, 8 + i),
        end: DateTime(2026, 9, 14, 9 + i),
      );
    }

    await pumpPagina(tester, DateTime(2026, 9, 14));

    final calendario = grigliaDelMese(DateTime(2026, 9, 14));
    final prima = tester.getRect(calendario).top;

    await tester.drag(calendario, const Offset(0, -150));
    await tester.pumpAndSettle();

    expect(
      tester.getRect(calendario).top,
      lessThan(prima),
      reason: 'la griglia non è salita: la pagina non scorre',
    );
    // Gli eventi del giorno sono ancora lì, sopra lo spazio liberato.
    expect(find.text('Evento 0'), findsOneWidget);
  });

  testWidgets('anche con il giorno vuoto la griglia sale', (tester) async {
    // Nessun evento: è il caso che l'utente vedeva bloccato ("troppo bloccato").
    await pumpPagina(tester, DateTime(2026, 9, 14));

    final calendario = grigliaDelMese(DateTime(2026, 9, 14));
    final prima = tester.getRect(calendario).top;

    await tester.drag(calendario, const Offset(0, -200));
    await tester.pumpAndSettle();

    expect(
      tester.getRect(calendario).top,
      lessThan(prima),
      reason: 'senza eventi la griglia non si muove: il mese resta bloccato',
    );
  });

  testWidgets('il gesto verticale ridimensiona e lascia intatto il cambio mese',
      (tester) async {
    final primo = DateTime(2026, 8, 14);
    final secondo = DateTime(2026, 9);
    await pumpPagina(tester, primo);

    final prima = cellaDelGiorno(tester, primo);
    await tester.dragFrom(prima.center, const Offset(0, 100));
    await tester.pumpAndSettle();
    final estesa = cellaDelGiorno(tester, primo);
    expect(estesa.height, greaterThan(prima.height));
    expect(disegnoDellaGriglia(tester, primo).sfondoSettimane, isNotNull);

    await tester.dragFrom(estesa.center, const Offset(-240, 8));
    await tester.pumpAndSettle();
    final vista = find.byType(MonthView, skipOffstage: false);
    expect(tester.widget<MonthView>(vista).focusedDay.month, secondo.month);

    final giorno = DateTime(2026, 9, 11);
    await toccaGiorno(tester, giorno);
    await tester.pumpAndSettle();
    expect(tester.widget<MonthView>(vista).selectedDay, giorno);
    final cella = cellaDelGiorno(tester, giorno);
    expect(cella.height, closeTo(estesa.height, .1));

    await tester.dragFrom(cella.center, const Offset(4, -105));
    await tester.pumpAndSettle();
    final scorsa = cellaDelGiorno(tester, giorno);
    expect(scorsa.height, closeTo(estesa.height, .1));
    expect(scorsa.top, lessThan(cella.top));
    final chiudi =
        find.byKey(const ValueKey('compatta-celle-mese'), skipOffstage: false);
    await Scrollable.ensureVisible(tester.element(chiudi), alignment: .6);
    await tester.pumpAndSettle();
    expect(
      cellaDelGiorno(tester, DateTime(2026, 9, 30)).bottom,
      lessThanOrEqualTo(tester.getTopLeft(chiudi).dy),
    );
    expect(chiudi.hitTestable(), findsOneWidget);
    await tester.tap(chiudi);
    await tester.pumpAndSettle();
    expect(cellaDelGiorno(tester, giorno).height, closeTo(prima.height, .1));
    expect(tester.widget<MonthView>(vista).selectedDay, giorno);
    expect(disegnoDellaGriglia(tester, giorno).sfondoSettimane, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('celle e lista seguono il dito e la transizione può invertirsi',
      (tester) async {
    final giorno = DateTime(2026, 9, 3);
    tester.view.gestureSettings = const GestureSettings(physicalTouchSlop: 24);
    await events.addEvent(
      title: 'Evento del giorno',
      start: giorno.add(const Duration(hours: 8)),
      end: giorno.add(const Duration(hours: 9)),
    );
    await pumpPagina(tester, giorno);

    final griglia = grigliaDelMese(giorno);
    final stato = tester.element(griglia);
    final pagina = tester.widget(griglia);
    final lista = find.descendant(
      of: find.byType(MonthView),
      matching: find.byType(SliverList),
    );
    final delegate = tester.widget<SliverList>(lista).delegate;
    final divider = find.descendant(
      of: find.byType(MonthView),
      matching: find.byType(Divider),
    );
    final grigliaPrima = rettangoloDellaGriglia(tester, giorno);
    final listaPrima = tester.getTopLeft(divider).dy;
    final down =
        await tester.startGesture(cellaDelGiorno(tester, giorno).center);
    await down.moveBy(const Offset(0, 12));
    await tester.pump();
    final pittore = disegnoDellaGriglia(tester, giorno);
    expect(rettangoloDellaGriglia(tester, giorno).height - grigliaPrima.height,
        closeTo(12, .01));
    await down.moveBy(const Offset(0, 48));
    await tester.pump();

    final durante = rettangoloDellaGriglia(tester, giorno);
    expect(tester.widget(griglia), same(pagina));
    expect(disegnoDellaGriglia(tester, giorno), same(pittore));
    expect(tester.widget<SliverList>(lista).delegate, same(delegate));
    expect(durante.top, closeTo(grigliaPrima.top, .01));
    expect(durante.height - grigliaPrima.height, closeTo(60, .01));
    expect(tester.getTopLeft(divider).dy - listaPrima, closeTo(60, .01));
    final disegno = disegnoDellaGriglia(tester, giorno);
    expect(disegno.sfondoSettimane?.a, inExclusiveRange(0, .65));
    expect(
      (Canvas canvas) => disegno.paint(canvas, durante.size),
      paints..rrect(color: disegno.sfondoSettimane),
    );

    await down.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));
    final assestamento = rettangoloDellaGriglia(tester, giorno);
    expect(assestamento.height, greaterThan(durante.height));
    await tester.pumpAndSettle();
    final chiudi =
        find.byKey(const ValueKey('compatta-celle-mese'), skipOffstage: false);
    await Scrollable.ensureVisible(tester.element(chiudi), alignment: .6);
    await tester.pumpAndSettle();
    final aperta = rettangoloDellaGriglia(tester, giorno).height;
    final up = await tester.startGesture(tester.getCenter(chiudi));
    await up.moveBy(const Offset(0, -55));
    await tester.pump();
    expect(rettangoloDellaGriglia(tester, giorno).height,
        closeTo(aperta - 55, .01));
    expect(tester.element(griglia), same(stato));
    await up.up();
    await tester.pumpAndSettle();
    expect(rettangoloDellaGriglia(tester, giorno).height,
        closeTo(grigliaPrima.height, .01));
    expect(disegnoDellaGriglia(tester, giorno).sfondoSettimane, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('uno swipe rapido può partire anche dall’intestazione del mese',
      (tester) async {
    final giorno = DateTime(2026, 9, 3);
    await pumpPagina(tester, giorno);
    final prima = rettangoloDellaGriglia(tester, giorno).height;

    await tester.flingFrom(
        tester.getCenter(find.byType(MonthHeader)), const Offset(0, 100), 2000);
    await tester.pumpAndSettle();

    expect(rettangoloDellaGriglia(tester, giorno).height, greaterThan(prima));
    expect(tester.takeException(), isNull);
  });

  testWidgets('il mese esteso mostra eventi, To do e il conteggio degli altri',
      (tester) async {
    final giorno = DateTime(2026, 9, 3);
    db.categories.upsert({'id': 'lavoro', 'name': 'Lavoro', 'emoji': '💼'});
    final todos = TodoProvider(db);
    await todos.addTodo(title: 'Spesa', dueDate: giorno);
    todos.dispose();
    for (var i = 0; i < 4; i++) {
      await events.addEvent(
        title: i == 0 ? 'Riunione con il gruppo di lavoro' : 'OK',
        start: giorno.add(Duration(hours: 8 + i)),
        end: giorno.add(Duration(hours: 9 + i)),
        categoryIds: const ['lavoro'],
      );
    }

    await pumpPagina(tester, giorno, width: 1260);
    expect(disegnoDellaGriglia(tester, giorno).anteprime, isEmpty);
    await tester.dragFrom(
        cellaDelGiorno(tester, giorno).center, const Offset(0, 110));
    await tester.pumpAndSettle();

    final disegno = disegnoDellaGriglia(tester, giorno);
    final giornoDisegnato =
        disegno.anteprime[disegno.geometria.indiceDi(giorno)]!;
    expect(
      giornoDisegnato.righe.map((riga) => riga.titolo.text?.toPlainText()),
      ['Riunione con il gruppo di lavoro', 'Spesa', 'OK'],
    );
    final [evento, todo, secondo] = giornoDisegnato.righe;
    expect(
        evento.titolo.text?.toPlainText(), 'Riunione con il gruppo di lavoro');
    expect(evento.titolo.didExceedMaxLines, isTrue);
    expect(evento.emoji, isNull);
    expect(todo.titolo.text?.toPlainText(), 'Spesa');
    expect(todo.todo, isTrue);
    expect(secondo.emoji?.text?.toPlainText(), '💼');
    expect(giornoDisegnato.altre?.text?.toPlainText(), '+2');

    final chiudi =
        find.byKey(const ValueKey('compatta-celle-mese'), skipOffstage: false);
    await Scrollable.ensureVisible(tester.element(chiudi), alignment: .6);
    await tester.pumpAndSettle();
    await tester.tap(chiudi);
    await tester.pumpAndSettle();
    expect(disegnoDellaGriglia(tester, giorno).anteprime, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
