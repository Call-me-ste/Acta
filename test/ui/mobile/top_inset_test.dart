import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/theme/design_tokens.dart';
import 'package:planner/ui/mobile/item_sheet.dart';
import 'package:planner/ui/shared/top_inset.dart';

import '../../support/theme_providers.dart';

void main() {
  late DatabaseService db;

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
  });

  tearDown(() => db.close());

  testWidgets('topInset somma la barra di stato e il respiro', (tester) async {
    late double valore;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(top: 37)),
        child: Builder(
          builder: (context) {
            valore = topInset(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(valore, 37 + AppSpacing.l);
  });

  testWidgets('Salva resta sotto la barra di stato nel nuovo evento',
      (tester) async {
    const barraDiStato = 40.0;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 710);
    tester.view.padding = const FakeViewPadding(top: barraDiStato);
    tester.view.viewPadding = const FakeViewPadding(top: barraDiStato);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<DatabaseService>.value(value: db),
          ChangeNotifierProvider<EventProvider>.value(value: EventProvider(db)),
          ChangeNotifierProvider<TodoProvider>.value(value: TodoProvider(db)),
          ...themeProviders(db),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SafeArea(
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showItemForm(
                    context,
                    type: ItemType.evento,
                    day: DateTime(2026, 9, 14),
                  ),
                  child: const Text('apri'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();

    final salva = find.widgetWithText(FilledButton, 'Salva');
    expect(tester.getTopLeft(salva).dy,
        greaterThanOrEqualTo(barraDiStato + AppSpacing.l));
    expect(salva.hitTestable(), findsOneWidget);

    // Il foglio è già aperto quando cambiano l'area sicura e la tastiera.
    const barraAlta = 88.0;
    const tastiera = 350.0;
    tester.view.padding = const FakeViewPadding(top: barraAlta);
    tester.view.viewPadding = const FakeViewPadding(top: barraAlta);
    tester.view.viewInsets = const FakeViewPadding(bottom: tastiera);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(salva).dy,
        greaterThanOrEqualTo(barraAlta + AppSpacing.l));
    expect(salva.hitTestable(), findsOneWidget);

    // Con testo al 200% e tastiera alta anche la testata può scorrere.
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.ensureVisible(salva);
    await tester.pumpAndSettle();

    final rettangolo = tester.getRect(salva);
    expect(rettangolo.top, greaterThanOrEqualTo(barraAlta + AppSpacing.l));
    expect(rettangolo.bottom,
        lessThan(tester.view.physicalSize.height - tastiera));
    expect(salva.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
