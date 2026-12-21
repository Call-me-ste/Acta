import 'package:flutter/material.dart';

import '../../core/sync/recovery_envelope.dart';
import '../../theme/design_tokens.dart';
import '../shared/motion.dart';
import 'backup_password_dialogs.dart';

enum ExportProtectionMode { password, recoveryKey }

/// Chiede all'utente come proteggere una copia `.planner` esportata fuori dal
/// telefono (password consigliata per l'utente medio, o chiave di Acta v1).
Future<ExportProtectionMode?> showExportProtectionChoice(
  BuildContext context,
) =>
    showActaSheet<ExportProtectionMode>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.l,
            AppSpacing.s,
            AppSpacing.l,
            AppSpacing.l,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Come vuoi proteggere la copia?',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Scegli come riaprire il file se dovrai ripristinarlo su un altro telefono.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.m),
              ListTile(
                key: const ValueKey('esporta-con-password'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.password_outlined),
                title: const Text('Con una password (Consigliata)'),
                subtitle: const Text(
                  'La scegli adesso e puoi salvarla nel gestore password',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    Navigator.pop(context, ExportProtectionMode.password),
              ),
              ListTile(
                key: const ValueKey('esporta-con-chiave'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.key_outlined),
                title: const Text('Con la chiave di Acta'),
                subtitle: const Text(
                  'Per chi ha già conservato la chiave di recupero PLANNER1',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    Navigator.pop(context, ExportProtectionMode.recoveryKey),
              ),
            ],
          ),
        ),
      ),
    );

/// Mostra il codice monouso a 9 cifre per trasferire i dati da telefono a
/// telefono (Quick Share / Bluetooth / chat) senza bisogno di Google Drive.
Future<String?> showPhoneTransferDialog(BuildContext context) {
  final code = RecoveryEnvelope.generateTransferCode();
  return showActaDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Trasferisci su un nuovo telefono'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '1. Premi «Prepara e invia» e manda il file al nuovo telefono '
            '(con Quick Share, Bluetooth o cavo).\n'
            '2. Sul nuovo telefono apri Acta → Dati e backup → Ripristina da un file '
            'e inserisci questo codice monouso:',
          ),
          const SizedBox(height: AppSpacing.m),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.m,
              horizontal: AppSpacing.m,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: Text(
              code,
              key: const ValueKey('codice-trasferimento'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => copiaSegretoNegliAppunti(code),
              icon: const Icon(Icons.copy_outlined, size: 18),
              label: const Text('Copia codice'),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton.icon(
          key: const ValueKey('avvia-trasferimento'),
          onPressed: () => Navigator.pop(context, code),
          icon: const Icon(Icons.send_outlined),
          label: const Text('Prepara e invia'),
        ),
      ],
    ),
  );
}
