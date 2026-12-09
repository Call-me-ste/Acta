part of 'app_settings_controller.dart';

extension OverdueConfirmationSettings on AppSettingsController {
  static const windowKey = 'overdueWindowDays';
  static const eventsKey = 'confirmOverdueEvents';

  static int parseWindow(String? value) => AppSettingsController._clampInt(
        value,
        AppSettingsController.defaultOverdueWindowDays,
        1,
        365,
      );

  void _loadOverdueConfirmations(Map<String, String> values) {
    _overdueWindowDays = parseWindow(values[windowKey]);
    _confirmOverdueEvents = values[eventsKey] == '1';
  }

  int get overdueWindowDays => _overdueWindowDays;
  bool get confirmOverdueEvents => _confirmOverdueEvents;

  void setOverdueWindowDays(int value) {
    _overdueWindowDays = value.clamp(1, 365);
    _write(windowKey, '$_overdueWindowDays');
  }

  void setConfirmOverdueEvents(bool enabled) {
    if (enabled == _confirmOverdueEvents) return;
    _confirmOverdueEvents = enabled;
    _write(eventsKey, enabled ? '1' : '0');
  }
}
