import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../features/backup/backup_controller.dart';
import '../shared/settings_icon.dart';
import 'backup_page.dart';
import 'settings_extras.dart';

class BackupStatusRow extends StatelessWidget {
  const BackupStatusRow({super.key});

  @override
  Widget build(BuildContext context) {
    final backup = context.watch<BackupController?>();
    final data = backup?.ultimaVerificata;
    final busy = backup?.occupato ?? false;
    final status = switch ((data, backup?.statoCaricato, busy)) {
      (_, _, true) => 'Copia in corso…',
      (final DateTime verified, _, false) =>
        'Ultima copia verificata · ${DateFormat('d/M/y, HH:mm').format(verified)}',
      (null, true, false) => 'Nessuna copia verificata',
      _ => 'Backup, Google Drive e recupero',
    };
    final errore = backup?.errore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const SettingsIcon(
              Icons.settings_backup_restore, SettingsIconTone.dati),
          title: const Text('Copie di sicurezza'),
          subtitle: Text([
            status,
            if (errore != null) errore,
            if (!busy &&
                errore == null &&
                data != null &&
                (backup?.serveIntervento ?? false))
              'È il momento di creare una nuova copia.',
          ].join('\n')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => apriPagina(context, const BackupPage()),
        ),
        if (backup != null && !busy && backup.serveIntervento)
          OutlinedButton(
            onPressed: backup.adesso,
            child: Text(errore == null ? 'Crea una copia' : 'Riprova'),
          ),
      ],
    );
  }
}
