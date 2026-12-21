import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../../features/sync/sync_controller.dart';
import '../../theme/design_tokens.dart';
import '../shared/motion.dart';
import '../shared/settings_icon.dart';
import 'sync_settings_page.dart';

/// Promemoria automatico (pop-up) che appare all'apertura del calendario dopo
/// 3 giorni senza sincronizzazione Google Drive, con scelte esplicite:
/// Collega, Ricordamelo più tardi, Mai.
class DriveReminderBanner extends StatefulWidget {
  const DriveReminderBanner({super.key});

  @override
  State<DriveReminderBanner> createState() => _DriveReminderBannerState();
}

class _DriveReminderBannerState extends State<DriveReminderBanner>
    with WidgetsBindingObserver {
  Timer? _timer;
  DateTime? _scheduled;
  bool _dialogOpen = false;
  bool _dismissedThisSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _dismissedThisSession = false;
      _wakeAt(null);
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  void _wakeAt(DateTime? when) {
    if (when == _scheduled) return;
    _timer?.cancel();
    _scheduled = when;
    if (when == null) return;
    _timer = Timer(when.difference(DateTime.now()), () {
      if (mounted) setState(() => _scheduled = null);
    });
  }

  void _schedulePopup(AppSettingsController settings) {
    if (_dialogOpen || _dismissedThisSession) return;
    _dialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _dialogOpen = false;
        return;
      }
      _ask(context, settings);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncController?>();
    final lastSync = sync?.isSignedIn == true ? sync?.lastSyncTime : null;
    final due = context.select<AppSettingsController, DateTime?>(
      (settings) => sync?.isSupported == true
          ? settings.driveReminderDueAt(lastSync)
          : null,
    );
    final now = DateTime.now();
    final shouldShow = due != null && !due.isAfter(now);
    _wakeAt(due != null && due.isAfter(now) ? due : null);
    if (shouldShow) {
      _schedulePopup(context.read<AppSettingsController>());
    }
    return const SizedBox.shrink();
  }

  Future<void> _ask(
    BuildContext context,
    AppSettingsController settings,
  ) async {
    _DriveChoice? choice;
    try {
      choice = await showActaDialog<_DriveChoice>(
        context: context,
        builder: (_) => const _DriveReminderDialog(),
      );
    } finally {
      _dialogOpen = false;
    }
    if (!context.mounted) return;
    if (choice == null) {
      _dismissedThisSession = true;
      return;
    }
    if (choice == _DriveChoice.never) {
      settings.disableDriveReminder();
      return;
    }
    settings.remindAboutDriveLater(DateTime.now());
    if (choice == _DriveChoice.yes) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const SyncSettingsPage()),
      );
    }
  }
}

enum _DriveChoice { yes, later, never }

class _DriveReminderDialog extends StatelessWidget {
  const _DriveReminderDialog();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      icon: const Center(
        child: SettingsIcon(Icons.cloud_outlined, SettingsIconTone.dati),
      ),
      title: const Text(
        'Proteggi i tuoi dati con Google Drive',
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'I tuoi eventi, to-do e note sono salvati solo su questo telefono. '
            'Collegando Google Drive restano cifrati e li ritrovi anche se '
            'cambi o rompi il dispositivo.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.l),
          FilledButton(
            key: const ValueKey('drive-popup-collega'),
            onPressed: () => Navigator.pop(context, _DriveChoice.yes),
            child: const Text('Collega Google Drive'),
          ),
          const SizedBox(height: AppSpacing.s),
          OutlinedButton(
            key: const ValueKey('drive-popup-dopo'),
            onPressed: () => Navigator.pop(context, _DriveChoice.later),
            child: const Text('Ricordamelo più tardi'),
          ),
          TextButton(
            key: const ValueKey('drive-popup-mai'),
            onPressed: () => Navigator.pop(context, _DriveChoice.never),
            child: const Text('Mai'),
          ),
        ],
      ),
    );
  }
}
