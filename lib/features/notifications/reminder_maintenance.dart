import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../core/database/database_service.dart';
import 'flutter_local_notifications_sink.dart';
import 'notification_scheduler.dart';
import 'notification_settings_controller.dart';
import 'reminder_platform.dart';

Future<void> runReminderMaintenance() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = DatabaseService();
  var done = false;
  try {
    await initializeDateFormatting('it_IT');
    await database.init(
      primaDiMigrare: (_) async => throw const MigrationBackupRequired(),
    );
    final settings = NotificationSettingsController(database.settings)..load();
    final scheduler = NotificationScheduler(
      database,
      settings,
      FlutterLocalNotificationsSink(),
      platform: const ReminderPlatform(),
    );
    final rebuild =
        await ReminderPlatform.channel.invokeMethod<bool>('rebuild') ?? false;
    await scheduler.riconcilia(ripianifica: rebuild);
    done = true;
  } catch (error) {
    debugPrint('Manutenzione promemoria Acta: ${error.runtimeType}');
  } finally {
    database.close();
    await ReminderPlatform.channel.invokeMethod<void>('finish', done);
  }
}
