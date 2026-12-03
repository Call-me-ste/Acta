import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';

bool use24HourTime(BuildContext context, TimeFormatPreference? preference) =>
    switch (preference) {
      TimeFormatPreference.ore12 => false,
      TimeFormatPreference.ore24 => true,
      _ => MediaQuery.alwaysUse24HourFormatOf(context),
    };

String actaTimeLabel(TimeOfDay time, {required bool use24Hours}) {
  final minute = time.minute.toString().padLeft(2, '0');
  if (use24Hours) return '${time.hour.toString().padLeft(2, '0')}:$minute';
  final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
  return '$hour:$minute ${time.period == DayPeriod.am ? 'AM' : 'PM'}';
}

String formatActaTime(BuildContext context, TimeOfDay time,
        {bool listen = true}) =>
    actaTimeLabel(
      time,
      use24Hours: use24HourTime(
        context,
        listen
            ? context.select<AppSettingsController?, TimeFormatPreference?>(
                (settings) => settings?.timeFormat,
              )
            : context.read<AppSettingsController?>()?.timeFormat,
      ),
    );
