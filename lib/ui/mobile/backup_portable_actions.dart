part of 'backup_page.dart';

extension _BackupPortableActions on BackupPage {
  Directory _pool(BackupController backups) =>
      Directory(p.join(backups.percorsoCartella, 'note-attachments'));

  Future<void> _condividiCifrata(
    BuildContext context,
    NoteAttachmentStore store,
    BackupController backups,
    File database, {
    String? password,
    String filePrefix = 'Acta',
  }) async {
    final stage =
        await (await getTemporaryDirectory()).createTemp('planner-backup-');
    try {
      final key = await store.archiveKey();
      final file = password != null
          ? await const PortableEncryptedBackup().writeWithPassword(
              database: database,
              blobPool: _pool(backups),
              staging: stage,
              key: key,
              password: password,
              filePrefix: filePrefix,
            )
          : await const PortableEncryptedBackup().write(
              database: database,
              blobPool: _pool(backups),
              staging: stage,
              key: key,
            );
      if (context.mounted) await condividi(file.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  Future<void> _esportaConScelta(
    BuildContext context,
    NoteAttachmentStore store,
    BackupController backups,
    File database,
  ) async {
    final mode = await showExportProtectionChoice(context);
    if (mode == null || !context.mounted) return;
    if (mode == ExportProtectionMode.password) {
      final pwd = await showCreateBackupPasswordDialog(
        context,
        title: 'Scegli una password',
        description:
            'Ti servirà per riaprire questa copia su un altro telefono. '
            'Puoi salvarla nel tuo gestore password.',
        action: 'Esporta copia',
      );
      if (pwd == null || !context.mounted) return;
      await _condividiCifrata(
        context,
        store,
        backups,
        database,
        password: pwd,
      );
      return;
    }
    var verified = false;
    try {
      verified = await store.recoveryCopyConfirmed();
    } catch (_) {
      verified = false;
    }
    if (!context.mounted) return;
    await _condividiCifrata(context, store, backups, database);
    if (!verified && context.mounted) {
      _dici(
        context,
        'Ricorda di salvare la chiave di Acta in Sicurezza e recupero per '
        'poter aprire questa copia su un altro telefono.',
      );
    }
  }

  Future<void> _trasferisciSuNuovoTelefono(BuildContext context) async {
    final copie = context.read<BackupController>();
    if (copie.occupato) return;
    final code = await showPhoneTransferDialog(context);
    if (code == null || !context.mounted) return;

    await copie.adesso();
    if (!context.mounted) return;
    if (copie.errore != null) {
      _dici(context, copie.errore!);
      return;
    }
    final ultima = copie.copie.firstOrNull;
    if (ultima == null) {
      _dici(context, 'Non c\'è nessuna copia da trasferire');
      return;
    }
    final store = context.read<NoteAttachmentStore?>();
    final file = File(p.join(copie.percorsoCartella, ultima.name));
    try {
      if (store != null) {
        await _condividiCifrata(
          context,
          store,
          copie,
          file,
          password: code,
          filePrefix: 'Acta-Trasferimento',
        );
      } else {
        await condividi(file.path);
      }
    } catch (error) {
      if (context.mounted) {
        _dici(
          context,
          switch (error) {
            PortableBackupTooLarge() => error.message,
            _ when isDeviceStorageFull(error) => deviceStorageFullMessage,
            _ => 'Impossibile preparare il file di trasferimento.',
          },
        );
      }
    }
  }

  Future<bool> _ripristinaCifrata(
    BuildContext context,
    NoteAttachmentStore store,
    BackupController backups,
    File sealed,
  ) async {
    Directory? directory;
    try {
      final stage = directory =
          await (await getTemporaryDirectory()).createTemp('planner-restore-');
      final isV2 = await const PortableEncryptedBackup()
          .hasPasswordEnvelope(sealed);
      SecretKey? key;
      var adoptAfterRestore = false;

      try {
        final local = await store.existingArchiveKey();
        await const PortableEncryptedBackup().verifyKey(sealed, local);
        key = local;
      } on PortableBackupTooLarge {
        rethrow;
      } catch (_) {
        key = null;
      }

      if (key == null) {
        if (!context.mounted) return false;
        if (isV2) {
          var fallbackToRecoveryKey = false;
          final unlocked = await showUnlockPasswordDialog(
            context,
            title: 'Apri la copia protetta',
            description:
                'Inserisci la password scelta all\'esportazione oppure il codice '
                'a 9 cifre del trasferimento.',
            action: 'Sblocca copia',
            submit: (secret) async {
              key = await const PortableEncryptedBackup()
                  .unlockWithPassword(sealed, secret);
              adoptAfterRestore = true;
            },
            onUseRecoveryKey: () => fallbackToRecoveryKey = true,
          );
          if (!context.mounted) return false;
          if (!unlocked && !fallbackToRecoveryKey) return false;
        }
        if (key == null) {
          final accepted = await showRecoveryInput(
            context,
            title: 'Apri la copia cifrata',
            action: 'Verifica chiave',
            submit: (code) => store.useRecoveryCode(
              code,
              verify: (candidate) async {
                try {
                  await const PortableEncryptedBackup()
                      .verifyKey(sealed, candidate);
                } on PortableBackupTooLarge {
                  rethrow;
                } catch (_) {
                  throw const FormatException(
                      'Chiave diversa o copia illeggibile. Controlla e riprova.');
                }
              },
            ),
          );
          if (!accepted || !context.mounted) return false;
          key = await store.existingArchiveKey();
        }
      }

      if (!context.mounted || key == null) return false;
      final activeKey = key!;
      await _conSyncInPausa(context, () async {
        final database = await const PortableEncryptedBackup().read(
          sealed: sealed,
          staging: stage,
          blobPool: _pool(backups),
          key: activeKey,
        );
        await backups.ripristinaEsterna(database.path);
        if (backups.errore == null && adoptAfterRestore) {
          await store.adoptArchiveKey(activeKey, replaceExisting: true);
        }
      });
      return true;
    } on StateError catch (error) {
      if (context.mounted) _dici(context, error.message);
      return false;
    } catch (error) {
      if (context.mounted) {
        _dici(
          context,
          switch (error) {
            PortableBackupTooLarge() => error.message,
            _ when isDeviceStorageFull(error) => deviceStorageFullMessage,
            _ =>
              'Impossibile aprire la copia. Controlla password o chiave e riprova.',
          },
        );
      }
      return false;
    } finally {
      await directory?.delete(recursive: true);
    }
  }
}
