import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/events/event_provider.dart';
import 'package:planner/features/notes/note_attachment_store.dart';
import 'package:planner/features/notes/note_provider.dart';
import 'package:planner/features/todos/todo_provider.dart';
import 'package:planner/ui/mobile/item_sheet.dart';
import 'package:planner/ui/mobile/note_editor_page.dart';

import '../../support/theme_providers.dart';

void main() {
  for (final type in ItemType.values) {
    testWidgets('creazione, annullamento e rimozione dei link da ${type.name}',
        (tester) async {
      final db = DatabaseService();
      await db.init(dbPath: ':memory:');
      addTearDown(db.close);
      final notes = NoteProvider(db);
      final events = EventProvider(db);
      final todos = TodoProvider(db);
      final saved =
          await notes.addNote(title: 'Documenti', content: 'preventivo');
      await notes.addNote(title: 'Promemoria di prova');
      final day = DateTime(2026, 9, 14);
      final isEvent = type == ItemType.evento;
      final kind = isEvent ? 'event' : 'todo';

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: events),
          ChangeNotifierProvider.value(value: todos),
          ChangeNotifierProvider.value(value: notes),
          Provider.value(value: NoteAttachmentStore(db, Directory.systemTemp)),
          ...themeProviders(db),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showItemForm(
                  context,
                  type: type,
                  day: day,
                  event: isEvent ? events.events.firstOrNull : null,
                  todo: isEvent ? null : todos.todos.firstOrNull,
                  initialTitle: 'Trasferta',
                ),
                child: const Text('Apri modulo'),
              ),
            ),
          ),
        ),
      ));

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> back() async {
        await tester.pageBack();
        await tester.pumpAndSettle();
      }

      await tap(find.text('Apri modulo'));
      await tap(find.text('Note collegate'));
      await tap(find.text('Collega una nota'));
      await tester.enterText(find.byType(TextField), 'preventivo');
      await tester.pumpAndSettle();
      expect(find.text('Promemoria di prova'), findsNothing);
      await tap(find.text('Documenti'));
      await tap(find.text('Collega una nota'));
      expect(find.text('Documenti'), findsNothing);
      await back();
      await tap(find.text('Crea una nota'));
      expect(find.byType(NoteEditorPage), findsOneWidget);
      expect(find.byKey(const ValueKey('nota-allega')), findsOneWidget);
      await tap(find.byKey(const ValueKey('indietro-nota')));
      expect(notes.notes, hasLength(2));

      await tap(find.text('Crea una nota'));
      await tester.enterText(
        find.byKey(const ValueKey('note-title')),
        'Verbale',
      );
      await tester.enterText(
        find.byKey(const ValueKey('note-content')),
        'Prenotare il treno',
      );
      await tap(find.byKey(const ValueKey('nota-checklist')));
      await tap(find.byKey(const ValueKey('indietro-nota')));
      final verbale = notes.search('Verbale').single;
      expect(verbale.content, '- [ ] Prenotare il treno');
      expect(notes.linksOfNote(verbale.id), isEmpty);
      expect(find.text('Verbale'), findsOneWidget);
      expect(notes.linksOfNote(saved.id), isEmpty);
      await back();
      await tap(find.text('Salva'));

      final id = isEvent ? events.events.single.id : todos.todos.single.id;
      expect(notes.linksOfEntity(kind, id), hasLength(2));
      expect(notes.search('Verbale'), hasLength(1));
      await tap(find.text('Apri modulo'));
      await tap(find.text('Note collegate (2)'));
      await tap(find.text('Documenti'));
      expect(find.byType(NoteEditorPage), findsOneWidget);
      await tap(find.text('Trasferta'));
      expect(find.text('Note collegate (2)'), findsOneWidget);
      Navigator.of(tester.element(find.text('Note collegate (2)'))).pop();
      await tester.pumpAndSettle();
      await tap(find.byKey(const ValueKey('indietro-nota')));
      await tap(find.widgetWithText(ListTile, 'Documenti').findRemoveButton());
      await tap(find.text('Crea una nota'));
      await tester.enterText(
          find.byKey(const ValueKey('note-title')), 'Appunto da tenere');
      await tap(find.byKey(const ValueKey('indietro-nota')));
      await back();
      await tap(find.byTooltip('Annulla'));
      expect(notes.linksOfEntity(kind, id), hasLength(2));
      expect(notes.linksOfNote(notes.search('Appunto da tenere').single.id),
          isEmpty);

      await tap(find.text('Apri modulo'));
      await tap(find.text('Note collegate (2)'));
      await tap(find.widgetWithText(ListTile, 'Documenti').findRemoveButton());
      await back();
      await tap(find.text('Salva'));
      expect(notes.linksOfEntity(kind, id), hasLength(1));
      expect(notes.byId(saved.id)?.title, 'Documenti');
    });
  }
}

extension on Finder {
  Finder findRemoveButton() => find.descendant(
        of: this,
        matching: find.byTooltip('Rimuovi collegamento'),
      );
}
