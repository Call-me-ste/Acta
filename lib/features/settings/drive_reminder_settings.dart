part of 'app_settings_controller.dart';

extension DriveReminderSettings on AppSettingsController {
  static const _key = 'driveReminder';
  static const _interval = Duration(days: 3);

  void _loadDriveReminder(Map<String, String> values) {
    final saved = values[_key];
    if (saved == 'never') {
      _driveReminderAt = null;
      return;
    }
    final persisted = AppSettingsController._millisOrNull(saved);
    _driveReminderAt = persisted ?? _afterThreeDays(DateTime.now());
    if (persisted == null) {
      _store.set(_key, '${_driveReminderAt!.millisecondsSinceEpoch}');
    }
  }

  bool get driveReminderEnabled => _driveReminderAt != null;

  DateTime? driveReminderDueAt(DateTime? lastSync) {
    final due = _driveReminderAt;
    if (due == null || lastSync == null) return due;
    final afterSync = lastSync.add(_interval);
    return afterSync.isAfter(due) ? afterSync : due;
  }

  void remindAboutDriveLater(DateTime now) {
    _driveReminderAt = _afterThreeDays(now);
    _write(_key, '${_driveReminderAt!.millisecondsSinceEpoch}');
  }

  void disableDriveReminder() {
    _driveReminderAt = null;
    _write(_key, 'never');
  }

  void setDriveReminderEnabled(bool enabled) {
    if (enabled == driveReminderEnabled) return;
    if (enabled) {
      remindAboutDriveLater(DateTime.now());
    } else {
      disableDriveReminder();
    }
  }

  static DateTime _afterThreeDays(DateTime now) =>
      DateTime.fromMillisecondsSinceEpoch(
          now.add(_interval).millisecondsSinceEpoch);
}
