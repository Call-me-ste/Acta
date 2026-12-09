import 'dart:ui' show GestureSettings;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/ui/mobile/calendar_page.dart';

import '../../support/grid.dart';
import '../../support/theme_providers.dart';

void main() {
  final day = DateTime(2026, 8, 9);
  final otherDay = DateTime(2026, 8, 10);
  const firstTitle = 'Impegno di domenica';
  const otherTitle = 'Appuntamento distinto del lunedì 👩‍👩‍👧‍👦';

  Future<void> start(WidgetTester tester,
      {required Size size, required double scale}) async {
    final db = DatabaseService();
    await db.init(dbPath: ':memory:');
    addTearDown(db.close);
    final events = EventProvider(db);
    await events.addEvent(
      title: firstTitle,
      start: day.add(const Duration(hours: 8)),
      end: day.add(const Duration(hours: 9)),
    );
    await events.addEvent(
      title: otherTitle,
      start: otherDay.add(const Duration(hours: 8)),
      end: otherDay.add(const Duration(hours: 9)),
    );
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.gestureSettings = const GestureSettings(physicalTouchSlop: 8);
    tester.view.padding = const FakeViewPadding(top: 36, bottom: 24);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: events),
          ChangeNotifierProvider(create: (_) => TodoProvider(db)),
          ...themeProviders(db),
        ],
        child: MaterialApp(home: CalendarPage(initialDay: day)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('un secondo dito durante lo swipe non cambia il giorno',
      (tester) async {
    await start(tester, size: const Size(360, 800), scale: 1.15);
    final primo = await tester.startGesture(cellaDelGiorno(tester, day).center);
    await primo.moveBy(const Offset(0, 60));
    await tester.pump();
    final secondo = await tester.startGesture(
      cellaDelGiorno(tester, otherDay).center,
      pointer: 2,
    );
    await secondo.up();
    await primo.up();
    await tester.pumpAndSettle();
    expect(
        disegnoDellaGriglia(tester, day)
            .giorni[disegnoDellaGriglia(tester, day).geometria.indiceDi(day)]
            .evidenza,
        1);
    await toccaGiorno(tester, otherDay);
    await tester.pumpAndSettle();
    expect(
        disegnoDellaGriglia(tester, day)
            .giorni[
                disegnoDellaGriglia(tester, day).geometria.indiceDi(otherDay)]
            .evidenza,
        1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('swipe laterali opposti durante l’assestamento si compensano',
      (tester) async {
    await start(tester, size: const Size(360, 800), scale: 1.15);
    final y = tester.getTopLeft(grigliaDelMese(day)).dy + 120;
    for (var i = 0; i < 6; i++) {
      await tester.dragFrom(Offset(315, y), const Offset(-255, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.dragFrom(Offset(45, y), const Offset(255, 0));
      await tester.pumpAndSettle();
      expect(find.text('Agosto 2026'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in [
    (const Size(280, 510), 2.0),
    (const Size(360, 740), 1.15),
    (const Size(760, 340), 1.65),
  ]) {
    testWidgets('interruzione e cambio dimensione con $size e scala $scale',
        (tester) async {
      await start(tester, size: size, scale: scale);
      final griglia = grigliaDelMese(day);
      final h = rettangoloDellaGriglia(tester, day).height;
      final punto = tester.getTopLeft(griglia) + Offset(size.width / 2, 60);
      final drag = await tester.startGesture(punto);
      await drag.moveBy(const Offset(0, 55));
      await tester.pump();
      expect(rettangoloDellaGriglia(tester, day).height, greaterThan(h));
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(rettangoloDellaGriglia(tester, day).height, closeTo(h, .01));

      final down = await tester.startGesture(punto);
      await down.moveBy(const Offset(0, 70));
      await down.up();
      await tester.pump(const Duration(milliseconds: 16));
      tester.view.physicalSize = Size(size.height, size.width);
      await tester.pumpAndSettle();
      expect(disegnoDellaGriglia(tester, day).anteprime, isNotEmpty);
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(find.text('Agosto 2026'), findsOneWidget);
      expect(disegnoDellaGriglia(tester, day).anteprime, isNotEmpty);
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    });
  }
}
