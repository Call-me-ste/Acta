import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../../features/sync/sync_controller.dart';
import '../../theme/design_tokens.dart';
import '../shared/settings_icon.dart';
import 'sync_settings_page.dart';

class DriveReminderBanner extends StatefulWidget {
  const DriveReminderBanner({super.key});

  @override
  State<DriveReminderBanner> createState() => _DriveReminderBannerState();
}

class _DriveReminderBannerState extends State<DriveReminderBanner>
    with WidgetsBindingObserver {
  Timer? _timer;
  DateTime? _scheduled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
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
      setState(() => _scheduled = null);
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
    final visible = due != null && !due.isAfter(now);
    _wakeAt(due != null && due.isAfter(now) ? due : null);
    if (!visible) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Material(
        color: colors.surfaceContainerLow,
        child: ListTile(
          leading:
              const SettingsIcon(Icons.cloud_outlined, SettingsIconTone.dati),
          title: const Text('Proteggi i tuoi dati con Drive'),
          subtitle: const Text('Sincronizzazione e promemoria'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _ask(context, context.read<AppSettingsController>()),
        ),
      ),
    );
  }

  Future<void> _ask(
      BuildContext context, AppSettingsController settings) async {
    final choice = await showModalBottomSheet<_DriveChoice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _DriveReminderActions(),
    );
    if (!context.mounted || choice == null) return;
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

class _DriveReminderActions extends StatelessWidget {
  const _DriveReminderActions();

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.l,
            0,
            AppSpacing.l,
            AppSpacing.m,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Proteggi i tuoi dati con Drive',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.s),
              const Text(
                  'Con Google Drive puoi ritrovare i tuoi dati se cambi o perdi il dispositivo.'),
              const SizedBox(height: AppSpacing.m),
              FilledButton(
                onPressed: () => Navigator.pop(context, _DriveChoice.yes),
                child: const Text('Sì, apri Google Drive'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, _DriveChoice.later),
                child: const Text('Ricorda più tardi'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, _DriveChoice.never),
                child: const Text('Non ricordarmelo più'),
              ),
            ],
          ),
        ),
      );
}
