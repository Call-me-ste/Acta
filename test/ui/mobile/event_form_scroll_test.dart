import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/ui/mobile/item_common_fields.dart';
import 'package:planner/ui/mobile/item_sheet.dart';

import '../../support/theme_providers.dart';

/// Il form evento deve **scorrere**: con `isScrollControlled` il drag di
/// chiusura del foglio rubava il gesto e il contenuto restava fermo (segnalato
/// dall'utente e riprodotto sul device). Questo test fallisce se il gesto torna
/// a essere mangiato dal foglio.
void main() {
  late DatabaseService db;
  late EventProvider events;

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
    events = EventProvider(db);
  });

  tearDown(() => db.close());

  testWidgets(
      'a scala 100% il modulo scorre anche con pochissimo spazio sopra la tastiera',
      (tester) async {
    tester.view.physicalSize = const Size(320, 540);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<EventProvider>.value(value: events),
        ...themeProviders(db),
      ],
      child: MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                    body: TextButton(
                      onPressed: () => showItemForm(context,
                          type: ItemType.evento, day: DateTime(2026, 9, 14)),
                      child: const Text('apri'),
                    ),
                  ))),
    ));
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 430);
    await tester.pumpAndSettle();

    final title = find.byType(TextField).first;
    await Scrollable.ensureVisible(tester.element(title), alignment: .5);
    await tester.pumpAndSettle();
    expect(title.hitTestable(), findsOneWidget);
    await tester.enterText(title, 'Prova Samsung');
    final editable = find.byType(EditableText).first;
    final active = tester.state<EditableTextState>(editable);

    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();
    expect(tester.state<EditableTextState>(editable), same(active));
    expect(active.widget.focusNode.hasFocus, isTrue);

    final todo = find.text('To do');
    await Scrollable.ensureVisible(tester.element(todo), alignment: .5);
    await tester.pumpAndSettle();
    expect(todo.hitTestable(), findsOneWidget);
    await tester.tap(todo);
    await tester.pumpAndSettle();
    expect(find.text('Prova Samsung'), findsOneWidget);
    expect(find.text('Rimuovi scadenza'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il form evento si scorre con la tastiera aperta',
      (tester) async {
    // Viewport da telefono con i campi del nuovo evento.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<EventProvider>.value(value: events),
          ...themeProviders(db),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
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

    final fields =
        tester.widget<ItemCommonFields>(find.byType(ItemCommonFields));

    // **Il caso che l'utente vede**: tastiera aperta. L'emulatore dell'ambiente
    // ha la tastiera hardware, quindi la soft keyboard non compare mai: senza
    // questo inset il form entra tutto nello schermo e non c'è niente da
    // scorrere (e il test non proverebbe nulla).
    tester.view.viewInsets = const FakeViewPadding(bottom: 1000);
    await tester.pumpAndSettle();
    expect(tester.widget<ItemCommonFields>(find.byType(ItemCommonFields)),
        same(fields));

    final campo = find.text('Titolo');
    final prima = tester.getRect(campo);
    final salva = find.text('Salva');
    final posizioneSalva = tester.getRect(salva);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();

    final dopo = tester.getRect(campo);
    expect(tester.getRect(salva), posizioneSalva);

    expect(
      dopo.top,
      lessThan(prima.top),
      reason: 'il contenuto non si è mosso: il gesto è stato preso dal foglio',
    );
  });
}
