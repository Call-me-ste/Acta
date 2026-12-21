import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/notes/note_attachment_store.dart';
import '../../features/sync/sync_controller.dart';
import '../../theme/design_tokens.dart';

/// Card compatta a semaforo in cima a «Dati e backup»: dice subito se i dati
/// sono al sicuro in caso di rottura o cambio del telefono.
class BackupProtectionCard extends StatelessWidget {
  const BackupProtectionCard({
    super.key,
    required this.onOpenDrive,
    required this.onOpenSecurity,
  });

  final VoidCallback onOpenDrive;
  final VoidCallback onOpenSecurity;

  Future<({bool keySaved, bool passwordSet})> _load(
    NoteAttachmentStore? store,
  ) async {
    if (store == null) return (keySaved: false, passwordSet: false);
    try {
      if (!await store.hasLocalKey()) {
        return (keySaved: false, passwordSet: false);
      }
      final verified = await store.recoveryCopyConfirmed();
      final pwd = await store.passwordRecoveryConfigured();
      return (keySaved: verified || pwd, passwordSet: pwd);
    } catch (_) {
      return (keySaved: false, passwordSet: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncController?>();
    final store = context.read<NoteAttachmentStore?>();
    final driveLinked = sync?.isSignedIn == true;
    final driveSupported = sync?.isSupported == true;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return FutureBuilder<({bool keySaved, bool passwordSet})>(
      future: _load(store),
      builder: (context, snap) {
        final keySaved = snap.data?.keySaved ?? false;
        final passwordSet = snap.data?.passwordSet ?? false;

        final ({
          Color accent,
          IconData icon,
          String title,
          String body,
          VoidCallback? onTap,
        }) info;

        if (driveLinked && keySaved) {
          info = (
            accent: const Color(0xFF2E7D32),
            icon: Icons.verified_user_outlined,
            title: 'Dati protetti e recuperabili',
            body: passwordSet
                ? 'Cifrati su Drive con password di backup.'
                : 'Cifrati su Drive con chiave salvata.',
            onTap: onOpenSecurity,
          );
        } else if (driveLinked) {
          info = (
            accent: const Color(0xFFB26A00),
            icon: Icons.warning_amber_rounded,
            title: 'Completa il recupero',
            body: 'Imposta una password di backup su Drive.',
            onTap: onOpenSecurity,
          );
        } else {
          info = (
            accent: scheme.primary,
            icon: Icons.smartphone_outlined,
            title: 'Solo su questo telefono',
            body: driveSupported
                ? 'Collega Drive o esporta con password.'
                : 'Esporta con password o trasferisci su un altro telefono.',
            onTap: driveSupported ? onOpenDrive : null,
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.m),
          child: Material(
            key: const ValueKey('backup-semaforo'),
            color: info.accent.withValues(alpha: 0.10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              side: BorderSide(color: info.accent.withValues(alpha: 0.28)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.card),
              onTap: info.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.m,
                  vertical: AppSpacing.s + 2,
                ),
                child: Row(
                  children: [
                    Icon(info.icon, color: info.accent),
                    const SizedBox(width: AppSpacing.s),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(info.body, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    if (info.onTap != null)
                      Icon(Icons.chevron_right, color: info.accent),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
