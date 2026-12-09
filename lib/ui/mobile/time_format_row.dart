import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../shared/motion.dart';
import '../shared/settings_icon.dart';

class TimeFormatRow extends StatelessWidget {
  const TimeFormatRow({super.key});

  static const labels = {
    TimeFormatPreference.sistema: 'Come il dispositivo',
    TimeFormatPreference.ore12: '12 ore · 5:00 PM',
    TimeFormatPreference.ore24: '24 ore · 17:00',
  };

  @override
  Widget build(BuildContext context) {
    final selected =
        context.select<AppSettingsController, TimeFormatPreference>(
      (settings) => settings.timeFormat,
    );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading:
          const SettingsIcon(Icons.schedule_outlined, SettingsIconTone.aspetto),
      title: const Text('Formato orario'),
      subtitle: Text(labels[selected]!),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final settings = context.read<AppSettingsController>();
        final choice = await showActaSheet<TimeFormatPreference>(
          context: context,
          builder: (context) => SafeArea(
            top: false,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: TimeFormatPreference.values.length,
              itemBuilder: (context, index) {
                final value = TimeFormatPreference.values[index];
                return ListTile(
                  title: Text(labels[value]!),
                  selected: value == selected,
                  trailing: value == selected ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, value),
                );
              },
            ),
          ),
        );
        if (context.mounted && choice != null) settings.setTimeFormat(choice);
      },
    );
  }
}
