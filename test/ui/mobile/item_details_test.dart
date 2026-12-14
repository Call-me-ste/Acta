import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/domain/event.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/categories/category_controller.dart';
import 'package:planner/features/palette/palette_controller.dart';
import 'package:planner/features/settings/app_settings_controller.dart';
import 'package:planner/features/todos/domain/todo.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/ui/mobile/item_form.dart';
import 'package:planner/ui/mobile/item_type.dart';
import 'package:planner/ui/shared/color_field.dart';

/// Promemoria, posizione e note nel form: si **salvano davvero** e si
/// **rileggono** dal database, «Nessuno» pulisce, i suggerimenti dei posti non
/// superano il tetto.
void main() {
  late DatabaseService db;
  late EventProvider events;
  late TodoProvider todos;

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
    events = EventProvider(db);
    todos = TodoProvider(db);
  });

  tearDown(() => db.close());

  Widget harness(ItemForm form) => MultiProvider(
        providers: [
          // Il form legge i posti già usati dal database: senza questo provider
          // i suggerimenti restano vuoti (e i test non proverebbero niente).
          Provider<DatabaseService>.value(value: db),
          ChangeNotifierProvider<EventProvider>.value(value: events),
          ChangeNotifierProvider<TodoProvider>.value(value: todos),
          ChangeNotifierProvider<AppSettingsController>.value(
            value: AppSettingsController(db.settings)..load(),
          ),
          ChangeNotifierProvider<PaletteController>.value(
            value: PaletteController(db)
              ..load()
              ..allineaPresets(),
          ),
          ChangeNotifierProvider<CategoryController>.value(
            value: CategoryController(db),
          ),
        ],
        child: MaterialApp(home: Scaffold(body: form)),
      );

  Future<void> apri(WidgetTester tester, ItemForm form) async {
    // Tela alta: il form è lungo e i pulsanti stanno in fondo.
    await tester.binding.setSurfaceSize(const Size(400, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(harness(form));
    await tester.pumpAndSettle();
  }

  Future<void> salva(WidgetTester tester) async {
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
  }

  testWidgets('una To do salva, riapre e sostituisce la tinta personalizzata',
      (tester) async {
    final giorno = DateTime(2026, 9, 14);
    Future<void> scegliTinta(String hex, {String? iniziale}) async {
      await tester.tap(find.text('Colore'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('event-color-custom')));
      await tester.pumpAndSettle();
      if (iniziale != null) {
        expect(tester.widget<ColorField>(find.byType(ColorField)).initialHex,
            iniziale);
      }
      final campione = find.byKey(ValueKey('pronto-$hex'));
      await tester.ensureVisible(campione);
      await tester.tap(campione);
      await tester.tap(find.text('Usa questo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fatto'));
      await tester.pumpAndSettle();
    }

    await apri(tester, ItemForm(type: ItemType.todo, day: giorno));
    await tester.enterText(find.widgetWithText(TextField, 'Titolo'), 'Spesa');
    await scegliTinta('#4db6ac');
    await salva(tester);
    final creata = db.getTodos().map(Todo.fromRow).single;
    expect(creata.colorHex, '#4db6ac');

    await tester.pumpWidget(const SizedBox.shrink());
    await apri(
        tester, ItemForm(type: ItemType.todo, day: giorno, todo: creata));
    await scegliTinta('#f06292', iniziale: '#4db6ac');
    await salva(tester);
    final modificata = db.getTodos().map(Todo.fromRow).single;
    expect(modificata.colorHex, '#f06292');
    expect(modificata.id, creata.id);

    await tester.pumpWidget(const SizedBox.shrink());
    await apri(
        tester, ItemForm(type: ItemType.todo, day: giorno, todo: modificata));
    await tester.tap(find.text('Colore'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Nessuno'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fatto'));
    await tester.pumpAndSettle();
    await salva(tester);
    final senzaColore = db.getTodos().map(Todo.fromRow).single;
    expect(senzaColore.colorHex, isNull);
    expect(senzaColore.colorIndex, isNull);
  });

  testWidgets('posizione, note e promemoria si salvano e si rileggono',
      (tester) async {
    await apri(
      tester,
      ItemForm(type: ItemType.evento, day: DateTime(2026, 9, 14)),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Titolo'),
      'Dentista',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Posizione'),
      'Via Roma 1',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Note'),
      'portare la tessera',
    );
    // Promemoria su misura: due anticipi, con il suono spento.
    await tester.tap(find.text('Promemoria'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('anticipo-15')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('anticipo-60')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('anticipo-60')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Suono'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suono'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Silenzioso'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Fatto'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Fatto'));
    await tester.pumpAndSettle();

    await salva(tester);

    final salvato = db.getEvents().map(Event.fromRow).single;
    expect(salvato.location, 'Via Roma 1');
    expect(salvato.note, 'portare la tessera');
    expect(salvato.reminderLeads, [0, 15, 60]);
    expect(salvato.reminderSound, isFalse);
  });

  testWidgets('«Nessuno» pulisce gli anticipi: vuoto, non «default»',
      (tester) async {
    await events.addEvent(
      title: 'Dentista',
      start: DateTime(2026, 9, 14, 9),
      end: DateTime(2026, 9, 14, 10),
      reminderLeads: const [60],
      reminderSound: true,
    );

    await apri(
      tester,
      ItemForm(
        type: ItemType.evento,
        day: DateTime(2026, 9, 14),
        event: events.events.single,
      ),
    );

    // In modifica i valori ci sono già: la nota e l'anticipo si vedono.
    expect(find.widgetWithText(TextField, 'Posizione'), findsOneWidget);
    expect(find.text('1 ora prima'), findsOneWidget);

    await tester.tap(find.text('Promemoria'));
    await tester.pumpAndSettle();
    final nessuno = find.byKey(const ValueKey('nessun-promemoria'));
    final ora = find.byKey(const ValueKey('anticipo-60'));
    bool spuntato(Finder finder) =>
        tester.widget<CheckboxListTile>(finder).value!;
    expect(nessuno.hitTestable(), findsOneWidget);
    expect(find.text('10 minuti prima'), findsNothing);
    expect(spuntato(ora), isTrue);
    await tester.tap(nessuno);
    await tester.pumpAndSettle();
    expect(spuntato(nessuno), isTrue);
    expect(spuntato(ora), isFalse);
    await tester.ensureVisible(ora);
    await tester.pumpAndSettle();
    await tester.tap(ora);
    await tester.pumpAndSettle();
    expect(spuntato(nessuno), isFalse);
    expect(spuntato(ora), isTrue);
    await tester.tap(nessuno);
    await tester.pumpAndSettle();
    expect(spuntato(nessuno), isTrue);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Fatto'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Fatto'));
    await tester.pumpAndSettle();
    await salva(tester);

    final salvato = db.getEvents().map(Event.fromRow).single;
    expect(
      salvato.reminderLeads,
      isEmpty,
      reason: 'nessuno, non «usa il default delle impostazioni»',
    );
    expect(salvato.reminderSound, isTrue,
        reason: 'il suono non è stato toccato');
  });

  testWidgets('la scadenza delle 9 PM rimane selezionata insieme all’anticipo',
      (tester) async {
    AppSettingsController(db.settings)
        .setTimeFormat(TimeFormatPreference.ore12);
    final giorno = DateTime(2026, 9, 14);
    await todos.addTodo(
      title: 'Consegna',
      dueDate: giorno,
      endMinutes: 21 * 60,
    );
    await apri(
      tester,
      ItemForm(type: ItemType.todo, day: giorno, todo: todos.todos.single),
    );
    await tester.tap(find.text('Promemoria'));
    await tester.pumpAndSettle();
    expect(find.text('Scadenza alle 9:00 PM'), findsOneWidget);
    final esatta = find.byKey(const ValueKey('anticipo-0'));
    expect(tester.widget<CheckboxListTile>(esatta).value, isTrue);
    await tester.tap(find.byKey(const ValueKey('anticipo-15')));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(esatta).value, isTrue);
    await tester.tap(find.widgetWithText(FilledButton, 'Fatto'));
    await tester.pumpAndSettle();
    await salva(tester);

    final salvato = db.getTodos().map(Todo.fromRow).single;
    expect(salvato.startMinutes, isNull);
    expect(salvato.endMinutes, 21 * 60);
    expect(salvato.reminderLeads, [0, 15]);
  });

  testWidgets('si può aggiungere un anticipo personalizzato', (tester) async {
    await apri(
      tester,
      ItemForm(type: ItemType.evento, day: DateTime(2026, 9, 14)),
    );

    await tester.tap(find.text('Promemoria'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Anticipo personalizzato…'),
      120,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('elenco-promemoria')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anticipo personalizzato…'));
    await tester.pumpAndSettle();
    final wheels = find.byType(ListWheelScrollView);
    final unit = tester.widget<ListWheelScrollView>(wheels.last);
    await tester.drag(wheels.last, Offset(0, -unit.itemExtent * 2));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Aggiungi'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Fatto'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Fatto'));
    await tester.pumpAndSettle();

    expect(find.text("All'ora esatta · 5 giorni prima"), findsOneWidget);
  });

  testWidgets('Suono si trova nel promemoria', (tester) async {
    await apri(
      tester,
      ItemForm(type: ItemType.evento, day: DateTime(2026, 9, 14)),
    );

    expect(find.text('Suono'), findsNothing);
    await tester.tap(find.text('Promemoria'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Suono'));
    expect(find.text('Suono'), findsOneWidget);
  });

  testWidgets('i suggerimenti dei posti non superano il tetto e si scelgono',
      (tester) async {
    // Sei posti già usati che iniziano tutti per «Piazza»: il tetto è quattro.
    for (var i = 0; i < 6; i++) {
      await events.addEvent(
        title: 'Evento $i',
        start: DateTime(2026, 8, 1 + i, 9),
        end: DateTime(2026, 8, 1 + i, 10),
        location: 'Piazza numero $i',
      );
    }

    await apri(
      tester,
      ItemForm(type: ItemType.evento, day: DateTime(2026, 9, 14)),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Posizione'),
      'Piazza',
    );
    await tester.pumpAndSettle();

    final suggerimenti = find.byWidgetPredicate(
      (widget) =>
          widget is ActionChip &&
          widget.label is Text &&
          ((widget.label as Text).data ?? '').startsWith('Piazza'),
    );
    expect(suggerimenti, findsNWidgets(4));

    // Scegliendone uno il campo si riempie e i suggerimenti spariscono.
    await tester.tap(suggerimenti.first);
    await tester.pumpAndSettle();
    expect(suggerimenti, findsNothing);

    await tester.enterText(find.widgetWithText(TextField, 'Titolo'), 'Prova');
    await salva(tester);

    final salvato = db.getEvents().map(Event.fromRow).last;
    expect(salvato.location, startsWith('Piazza numero'));
  });

  testWidgets('il nome del luogo rimane quando si rimuove il pin', (tester) async {
    final event = await events.addEvent(
      title: 'Riunione',
      start: DateTime(2026, 9, 14, 9),
      end: DateTime(2026, 9, 14, 10),
      location: 'Piazza',
      mapPin: '41.902800,12.496400',
    );
    await apri(tester, ItemForm(type: ItemType.evento, day: event.start, event: event));
    final remove = find.byTooltip('Rimuovi posizione dalla mappa');
    await tester.ensureVisible(remove);
    await tester.pumpAndSettle();
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await salva(tester);
    final saved = events.events.single;
    expect(saved.location, 'Piazza');
    expect(saved.mapPin, isEmpty);
  });
}
