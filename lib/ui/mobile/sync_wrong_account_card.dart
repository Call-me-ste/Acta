import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/backup/backup_controller.dart';
import '../../features/backup/domain/backup_file.dart';
import '../../features/sync/sync_controller.dart';
import '../shared/motion.dart';

/// Card guidata mostrata quando l'archivio locale appartiene a un account
/// Google diverso da quello attualmente connesso.
class SyncWrongAccountCard extends StatelessWidget {
  const SyncWrongAccountCard({super.key, required this.controller});

  final SyncController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final current = controller.account?.email;
    final owner = controller.archiveOwnerEmail;
    final detail = owner != null && current != null
        ? 'I dati su questo telefono erano collegati a $owner, '
            'ma ora hai effettuato l’accesso con $current.'
        : 'I dati su questo telefono risultano già collegati a un altro '
            'account Google.';

    return Card(
      key: const ValueKey('sync-wrong-account-card'),
      color: colors.errorContainer.withValues(alpha: 0.35),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.error.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.manage_accounts_outlined, color: colors.error),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Account Google diverso',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: colors.onSurface),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(detail, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 6),
            Text(
              'Scegli come procedere: nessun dato sul telefono andrà perso.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('sync-switch-account'),
              onPressed: controller.isBusy ? null : controller.switchAccount,
              icon: const Icon(Icons.switch_account_outlined),
              label: const Text('Cambia account Google'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('sync-bind-current'),
              onPressed:
                  controller.isBusy ? null : () => _confirmBindCurrent(context),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(
                current == null
                    ? 'Usa questo account per i dati locali'
                    : 'Usa $current per questi dati',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmBindCurrent(BuildContext context) async {
    final current = controller.account?.email ?? 'questo account Google';
    final confirmed = await showActaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Usare questo account Google?'),
        content: Text(
          'Acta creerà prima una copia locale di sicurezza, poi collegherà '
          'tutti gli eventi, i To do e le note presenti su questo telefono a '
          '$current e avvierà la sincronizzazione.\n\n'
          'I dati sull’account precedente non verranno cancellati.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            key: const ValueKey('sync-confirm-bind'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Usa questo account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final backup = context.read<BackupController?>();
    await controller.bindCurrentAccount(
      beforeSwitch: backup == null
          ? null
          : () async {
              await backup.servizio.snapshot(
                motivo: BackupReason.preRipristino,
              );
            },
    );
  }
}
