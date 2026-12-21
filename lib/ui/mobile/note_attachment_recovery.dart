import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/sync/encrypted_sync_gateway.dart';
import '../../features/notes/note_attachment_store.dart';
import '../../features/sync/sync_controller.dart';
import '../../theme/design_tokens.dart';
import '../shared/motion.dart';
import 'backup_password_dialogs.dart';
import 'recovery_input.dart';

export 'recovery_input.dart' show showRecoveryInput;

void openSecurityRecoveryPage(BuildContext context, NoteAttachmentStore store) {
  Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => _RecoveryPage(store: store)),
  );
}

class SecurityRecoveryTile extends StatelessWidget {
  const SecurityRecoveryTile({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.read<NoteAttachmentStore?>();
    if (store == null) return const SizedBox.shrink();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.key_outlined),
      title: const Text('Sicurezza e recupero'),
      subtitle: const Text('Password di backup, chiave e dati cifrati'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openSecurityRecoveryPage(context, store),
    );
  }
}

Future<bool> recoverDriveArchive(
  BuildContext context,
  NoteAttachmentStore store,
  SyncController sync,
) async {
  final account = sync.account;
  if (account == null) return false;
  final gateway = sync.createGateway();
  var hasEnvelope = false;
  try {
    hasEnvelope = await EncryptedSyncGateway.hasKeyEnvelope(gateway);
  } catch (_) {}
  if (!context.mounted) return false;

  var accepted = false;
  var useKeyInstead = !hasEnvelope;
  if (hasEnvelope) {
    accepted = await showUnlockPasswordDialog(
      context,
      title: 'Apri l’archivio su Drive',
      description: 'Inserisci la password di backup impostata su Google Drive.',
      action: 'Sblocca archivio',
      label: 'Password di backup',
      submit: (password) async {
        final key = await EncryptedSyncGateway.unlockKeyEnvelope(gateway, password);
        if (sync.account?.email != account.email) {
          throw StateError('L’account Google è cambiato. Riprova.');
        }
        await store.adoptArchiveKey(key);
        await store.markPasswordRecoveryConfigured();
      },
      onUseRecoveryKey: () => useKeyInstead = true,
    );
  }
  if (!accepted && useKeyInstead && context.mounted) {
    accepted = await showRecoveryInput(
      context,
      title: 'Apri l’archivio su Drive',
      action: 'Verifica chiave',
      submit: (code) => store.useRecoveryCode(
        code,
        verify: (key) async {
          await EncryptedSyncGateway(gateway, key).verifyExistingArchiveKey();
          if (sync.account?.email != account.email) {
            throw StateError('L’account Google è cambiato. Riprova.');
          }
        },
      ),
    );
  }
  if (accepted) await sync.syncNow();
  return accepted;
}

class _RecoveryPage extends StatefulWidget {
  const _RecoveryPage({required this.store});
  final NoteAttachmentStore store;

  @override
  State<_RecoveryPage> createState() => _RecoveryPageState();
}

class _RecoveryPageState extends State<_RecoveryPage> {
  late Future<({bool? keyStatus, bool passwordSet})> _status = _readStatus();
  bool _savingPassword = false;

  Future<({bool? keyStatus, bool passwordSet})> _readStatus() async {
    try {
      final verified = await widget.store.recoveryCopyConfirmed();
      final pwd = await widget.store.passwordRecoveryConfigured();
      return (keyStatus: verified, passwordSet: pwd);
    } on StateError {
      return (keyStatus: null, passwordSet: false);
    }
  }

  void _refresh() => setState(() => _status = _readStatus());

  Future<void> _setDrivePassword(SyncController sync) async {
    if (_savingPassword) return;
    final pwd = await showCreateBackupPasswordDialog(
      context,
      title: 'Password di backup su Drive',
      description:
          'Protegge la tua chiave cifrata su Drive: se cambi o rompi il '
          'telefono ti basterà questa password per recuperare tutto.',
      action: 'Salva su Drive',
    );
    if (pwd == null || !mounted) return;
    setState(() => _savingPassword = true);
    try {
      final key = await widget.store.archiveKey();
      await EncryptedSyncGateway.writeKeyEnvelope(sync.createGateway(), key, pwd);
      await widget.store.markPasswordRecoveryConfigured();
      if (!mounted) return;
      _refresh();
      _say('Password di backup salvata su Drive');
    } catch (_) {
      if (mounted) _say('Impossibile salvare la password su Drive. Riprova.');
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  void _say(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _saveCopy() async {
    final String code;
    try {
      code = await widget.store.recoveryCode();
    } catch (_) {
      if (mounted) _refresh();
      return;
    }
    if (!mounted) return;
    final copied = await showActaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Conserva la chiave di Acta'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Salvala in un gestore di password o in un posto sicuro, '
              'separato dal telefono. Chi la possiede può aprire i tuoi dati cifrati.',
            ),
            const SizedBox(height: AppSpacing.m),
            Text(code, style: const TextStyle(fontFamily: 'monospace')),
            TextButton.icon(
              onPressed: () => copiaSegretoNegliAppunti(code),
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copia chiave'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Chiudi')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ho salvato la chiave')),
        ],
      ),
    );
    if (!mounted || copied != true) return;
    final confirmed = await showRecoveryInput(
      context,
      title: 'Verifica la copia salvata',
      action: 'Conferma copia',
      submit: widget.store.confirmRecoveryCopy,
    );
    if (confirmed && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncController?>();
    final driveReady = sync?.isSignedIn == true && sync?.isBusy == false;
    return Scaffold(
      appBar: AppBar(title: const Text('Sicurezza e recupero')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.l),
        children: [
          const Text(
            'I tuoi dati sono cifrati end-to-end. Per riaprirli su un nuovo '
            'telefono ti serve la password di backup oppure la chiave di Acta.',
          ),
          const SizedBox(height: AppSpacing.m),
          if (_savingPassword) const LinearProgressIndicator(),
          FutureBuilder<({bool? keyStatus, bool passwordSet})>(
            future: _status,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return ListTile(
                  title: const Text('Impossibile leggere la chiave'),
                  subtitle: const Text('Tocca per riprovare'),
                  onTap: _refresh,
                );
              }
              final data = snapshot.data!;
              final status = data.keyStatus;
              return Column(
                children: [
                  ListTile(
                    key: const ValueKey('password-backup-drive'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(data.passwordSet
                        ? Icons.verified_user_outlined
                        : Icons.password_outlined),
                    title: Text(data.passwordSet
                        ? 'Password di backup attiva'
                        : 'Imposta password di backup (Consigliato)'),
                    subtitle: Text(sync?.isSignedIn == true
                        ? (data.passwordSet
                            ? 'Tocca per cambiare la password su Drive'
                            : 'Recupera tutto su un nuovo telefono con una password')
                        : 'Collega Google Drive per il recupero con password'),
                    trailing: driveReady ? const Icon(Icons.chevron_right) : null,
                    onTap: driveReady && !_savingPassword
                        ? () => _setDrivePassword(sync!)
                        : null,
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(status == true
                        ? Icons.verified_user_outlined
                        : Icons.key_outlined),
                    title: Text(switch (status) {
                      true => 'Chiave di recupero verificata',
                      false => 'Chiave di recupero (avanzata)',
                      null => 'Chiave assente su questo telefono',
                    }),
                    subtitle: Text(status == null
                        ? 'Si crea con il primo backup cifrato o archivio Drive.'
                        : 'Alternativa offline in formato PLANNER1'),
                    onTap: status == null ? null : _saveCopy,
                    trailing: status == null ? null : const Icon(Icons.chevron_right),
                  ),
                ],
              );
            },
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restore_outlined),
            title: const Text('Recupera su questo telefono'),
            subtitle: Text(sync?.isSignedIn == true
                ? 'Sblocca l’archivio Drive con password o chiave'
                : 'Collega Drive oppure apri una copia da Dati e backup'),
            onTap: driveReady
                ? () async {
                    if (await recoverDriveArchive(context, widget.store, sync!) &&
                        mounted) {
                      _refresh();
                    }
                  }
                : null,
          ),
          const SizedBox(height: AppSpacing.s),
          const Text(
            'Né Google né altri possono leggere i tuoi dati. Se perdi sia '
            'il telefono sia password e chiave, i dati cifrati non sono recuperabili.',
          ),
        ],
      ),
    );
  }
}
