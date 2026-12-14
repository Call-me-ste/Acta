part of 'backup_service.dart';

extension BackupSnapshot on BackupService {
  Future<BackupFile> _scrivi({
    String? nome,
    required DateTime quando,
    required BackupReason motivo,
  }) async {
    try {
      await cartella.create(recursive: true);
      final lavoro = await cartella.createTemp('.copia-');
      try {
        return await _preparaCopia(lavoro, nome, quando, motivo);
      } finally {
        await lavoro.delete(recursive: true);
      }
    } on FileSystemException catch (errore) {
      throw BackupFallito(isDeviceStorageFull(errore)
          ? deviceStorageFullMessage
          : 'Impossibile scrivere la copia sul dispositivo. Riprova.');
    }
  }

  Future<BackupFile> _preparaCopia(
    Directory lavoro,
    String? nomeFisso,
    DateTime quando,
    BackupReason motivo,
  ) async {
    final temporaneo = File(p.join(lavoro.path, 'copia.sqlite'));
    await _creaFileCopia(temporaneo,
        primaDiAggiornare: motivo == BackupReason.preAggiornamento);
    final esito = await verificaCopia(temporaneo);
    if (!esito.ok) {
      throw BackupFallito('La copia non ha superato la verifica. Riprova.');
    }

    await _salvaAllegati(temporaneo);

    // Il nome definitivo (e la sostituzione di una copia vecchia) arrivano solo
    // **dopo** la verifica: una copia scritta male non deve prendere il posto di
    // una buona.
    final foglio = BackupSidecar(
      appVersion: AppVersion.full,
      schemaVersion: esito.schemaVersion!,
      createdAt: quando,
      device: _dispositivo(),
      counts: esito.conteggi,
      checksum: esito.checksum,
      reason: motivo,
    );
    final schedaTemporanea = File(p.join(lavoro.path, 'copia.json'));
    await schedaTemporanea.writeAsString(jsonEncode(foglio.toJson()),
        flush: true);
    // Assegna e pubblica il nome nello stesso giro: due copie avviate nello
    // stesso secondo possono terminare in ordine diverso.
    final nome = nomeFisso ?? _nomeDisponibile(quando);
    final destinazione = temporaneo.renameSync(p.join(cartella.path, nome));
    schedaTemporanea
        .renameSync(p.join(cartella.path, BackupNaming.foglioDi(nome)));

    return BackupFile(
      name: nome,
      createdAt: quando,
      sizeBytes: destinazione.lengthSync(),
      sidecar: foglio,
      verified: true,
    );
  }

  String _nomeDisponibile(DateTime quando) {
    var duplicato = 1;
    var nome = BackupNaming.nome(quando);
    while (File(p.join(cartella.path, nome)).existsSync()) {
      nome = BackupNaming.nome(quando, duplicato: ++duplicato);
    }
    return nome;
  }

  Future<void> _creaFileCopia(File file,
      {required bool primaDiAggiornare}) async {
    for (var tentativo = 0;; tentativo++) {
      try {
        _database.instance.execute('VACUUM INTO ?', [file.path]);
        return;
      } on SqliteException catch (errore) {
        // SQLITE_BUSY / SQLITE_LOCKED possono passare mentre Android avvia i
        // servizi in background dopo l'aggiornamento.
        final occupato = errore.resultCode == 5 || errore.resultCode == 6;
        if (primaDiAggiornare && occupato && tentativo < 2) {
          if (file.existsSync()) file.deleteSync();
          await Future<void>.delayed(Duration(milliseconds: 250 << tentativo));
          continue;
        }
        throw BackupFallito(isDeviceStorageFull(errore)
            ? deviceStorageFullMessage
            : occupato
                ? 'Il database è occupato. Riprova tra poco.'
                : 'Impossibile creare la copia sul dispositivo. Riprova.');
      }
    }
  }
}
