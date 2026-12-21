import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/settings/app_settings_controller.dart';
import 'package:planner/ui/mobile/time_wheel_sheet.dart';
import 'package:planner/ui/shared/acta_time_format.dart';
import 'package:provider/provider.dart';

void main() {
  test('mezzanotte, mezzogiorno e minuti nel formato AM/PM', () {
    expect(
        actaTimeLabel(const TimeOfDay(hour: 0, minute: 5), use24Hours: false),
        '12:05 AM');
    expect(
        actaTimeLabel(const TimeOfDay(hour: 12, minute: 5), use24Hours: false),
        '12:05 PM');
    expect(
        actaTimeLabel(const TimeOfDay(hour: 17, minute: 5), use24Hours: true),
        '17:05');
  });

  testWidgets('il selettore segue il dispositivo e rispetta la scelta in Acta',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 600);
    addTearDown(tester.view.reset);
    final db = DatabaseService();
    await db.init(dbPath: ':memory:');
    final settings = AppSettingsController(db.settings)..load();
    addTearDown(db.close);
    addTearDown(settings.dispose);
    TimeOfDay? result;
    var initial = const TimeOfDay(hour: 17, minute: 7);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              alwaysUse24HourFormat: true,
              textScaler: const TextScaler.linear(1.7),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(builder: (context) {
              return TextButton(
                onPressed: () async {
                  result = await showActaTimeWheel(context, initial: initial);
                },
                child: const Text('Orario'),
              );
            }),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Orario'));
    await tester.pumpAndSettle();
    final wheels = find.byType(ListWheelScrollView);
    final confirm = find.widgetWithText(FilledButton, 'Conferma');
    final separator = find.text(':');
    expect(wheels, findsNWidgets(2));
    expect(separator, findsOneWidget);
    final title = find.text('Scegli l’orario');
    final titleBefore = tester.getTopLeft(title);
    final edge = tester.getCenter(separator);
    final gesture = await tester.startGesture(edge);
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(0, 70));
    await tester.pump();
    expect(tester.getTopLeft(title), titleBefore);
    await gesture.up();
    await tester.pumpAndSettle();
    void expectCentredSeparator() {
      final hours = tester.getCenter(wheels.at(0));
      final minutes = tester.getCenter(wheels.at(1));
      expect(tester.getCenter(separator).dx,
          closeTo((hours.dx + minutes.dx) / 2, 1));
      expect(tester.getCenter(separator).dy, closeTo(hours.dy, 1));
      expect(minutes.dx - hours.dx, greaterThanOrEqualTo(90));
    }

    expectCentredSeparator();
    expect(confirm, findsOneWidget);
    final button = tester.widget<FilledButton>(confirm);
    final hourWheel = tester.widget<ListWheelScrollView>(wheels.first);
    final rowHeight = hourWheel.itemExtent;
    await tester.drag(wheels.at(1), Offset(0, -rowHeight * 3));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(confirm), same(button));
    expect(tester.widget<ListWheelScrollView>(wheels.first), same(hourWheel));
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    settings.setTimeFormat(TimeFormatPreference.ore12);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Orario'));
    await tester.pumpAndSettle();
    expect(wheels, findsNWidgets(3));
    expectCentredSeparator();
    expect(tester.getCenter(wheels.last).dx,
        greaterThan(tester.getCenter(wheels.at(1)).dx));
    final row = tester.widget<ListWheelScrollView>(wheels.last).itemExtent;
    await tester.drag(wheels.last, Offset(0, row));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(result, const TimeOfDay(hour: 5, minute: 7));
    expect(tester.takeException(), isNull);
    expect(
        AppSettingsController(db.settings)..load(),
        isA<AppSettingsController>().having(
          (value) => value.timeFormat,
          'formato salvato',
          TimeFormatPreference.ore12,
        ));

    initial = const TimeOfDay(hour: 23, minute: 59);
    await tester.tap(find.text('Orario'));
    await tester.pumpAndSettle();
    await tester.drag(wheels.at(0), Offset(0, -row));
    await tester.pumpAndSettle();
    await tester.drag(wheels.at(1), Offset(0, -row));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(result, const TimeOfDay(hour: 0, minute: 0));
  });
}
