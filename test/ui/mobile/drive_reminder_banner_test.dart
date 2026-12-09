import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/database/database_service.dart';
import 'package:planner/core/sync/sync_service.dart';
import 'package:planner/core/sync/unconfigured_sync_auth.dart';
import 'package:planner/features/settings/app_settings_controller.dart';
import 'package:planner/features/sync/sync_controller.dart';
import 'package:planner/ui/mobile/drive_reminder_banner.dart';
import 'package:planner/ui/shared/settings_icon.dart';
import 'package:provider/provider.dart';

class _AvailableDrive extends UnconfiguredSyncAuthService {
  @override
  bool get isSupported => true;
}

void main() {
  for (final (label, opensDrive, enabled) in [
    ('Sì, apri Google Drive', true, true),
    ('Ricorda più tardi', false, true),
    ('Non ricordarmelo più', false, false),
  ]) {
    testWidgets('banner Drive a 280 dp e testo 200%, $label', (tester) async {
      final db = DatabaseService();
      await tester.runAsync(() => db.init(dbPath: ':memory:'));
      addTearDown(db.close);
      db.settings.set('driveReminder', '0');
      final settings = AppSettingsController(db.settings)..load();
      addTearDown(settings.dispose);
      final sync = SyncController(
        auth: _AvailableDrive(),
        sync: SyncService(db),
        createGateway: () => throw StateError('Drive di prova'),
      );
      addTearDown(sync.dispose);
      tester.view.physicalSize = const Size(280, 510);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: sync),
        ],
        child: const MaterialApp(home: Scaffold(body: DriveReminderBanner())),
      ));
      final banner = find.text('Proteggi i tuoi dati con Drive');
      expect(banner, findsOneWidget);
      await tester.tap(banner);
      await tester.pumpAndSettle();
      final choice = find.text(label);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(find.text('Sincronizzazione'),
          opensDrive ? findsOneWidget : findsNothing);
      expect(banner, findsNothing);
      expect(settings.driveReminderEnabled, enabled);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('icone leggibili in entrambi i temi', (tester) async {
    for (final brightness in Brightness.values) {
      final theme = ThemeData(brightness: brightness);
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Column(children: [
            for (final tone in SettingsIconTone.values)
              SettingsIcon(Icons.circle, tone),
          ]),
        ),
      ));
      for (final icon in find.byType(SettingsIcon).evaluate()) {
        final root = find.byWidget(icon.widget);
        final glyph = tester.widget<Icon>(
            find.descendant(of: root, matching: find.byType(Icon)));
        final container = tester.widget<Container>(
            find.descendant(of: root, matching: find.byType(Container)));
        final background = (container.decoration! as BoxDecoration).color!;
        final a = glyph.color!.computeLuminance();
        final b = background.computeLuminance();
        final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
        expect(ratio, greaterThanOrEqualTo(4.5));
      }
    }
  });
}
