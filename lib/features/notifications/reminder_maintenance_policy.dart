import '../../core/database/database_service.dart';
import 'notification_settings_controller.dart';

/// Detects items beyond the currently scheduled window without expanding their
/// recurrences. An empty agenda or a database containing only notes needs no job.
bool hasFutureReminderSources(
  DatabaseService database,
  NotificationSettingsController settings,
  DateTime today,
) {
  if (!settings.attive) return false;
  final day = today.millisecondsSinceEpoch;
  final row = database.instance.select(
    '''
    SELECT EXISTS(
      SELECT 1 FROM events
      WHERE ((all_day = 1 AND ?) OR (COALESCE(all_day, 0) = 0 AND ?))
        AND (start_time >= ? OR COALESCE(recurrence_rule, '') <> '')
    ) OR EXISTS(
      SELECT 1 FROM todos
      WHERE ? AND COALESCE(completed, 0) = 0 AND due_date IS NOT NULL
        AND (due_date >= ? OR COALESCE(recurrence_rule, '') <> '')
    ) AS has_sources
    ''',
    [
      settings.tuttoIlGiornoAttivo ? 1 : 0,
      settings.eventoAttivo ? 1 : 0,
      day,
      settings.todoAttivo ? 1 : 0,
      day,
    ],
  ).single;
  return row['has_sources'] == 1;
}
