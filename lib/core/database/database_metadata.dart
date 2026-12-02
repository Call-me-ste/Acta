import 'package:sqlite3/sqlite3.dart';

import '../app_version.dart';
import 'settings_store.dart';

/// La versione dell'app che ha aperto il database l'ultima volta.
///
/// Sta fuori da `database_service.dart` per il tetto delle 300 righe: qui c'e'
/// solo la lettura di una chiave che esiste in `app_settings`, e che va letta
/// **prima** di applicare lo schema. Un database molto vecchio puo' non avere
/// ancora la tabella: in quel caso non c'e' nessuna versione da confrontare.
String? readAppVersion(Database db) {
  final tabella = db.select(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name = 'app_settings'",
  );
  if (tabella.isEmpty) return null;
  final righe = db.select(
    'SELECT value FROM app_settings WHERE key = ?',
    [AppVersion.settingsKey],
  );
  return righe.isEmpty ? null : righe.first['value'] as String;
}

void writeAppVersion(Database db, String version,
    {required String? from, required bool existing}) {
  const priorityBuild = 61;
  const appliedKey = 'notificaPrioritaMassimaMigrata61';
  final store = SettingsStore(db);
  if (!existing || from == version) {
    if (from != version) store.set(AppVersion.settingsKey, version);
    return;
  }
  int build(String? value) => int.tryParse(value?.split('+').last ?? '') ?? 0;
  db.execute('BEGIN IMMEDIATE');
  try {
    if (build(from) < priorityBuild &&
        build(version) >= priorityBuild &&
        store.get(appliedKey) == null) {
      store.set(SettingsStore.reminderPriorityKey, '1');
      store.set(appliedKey, '1');
    }
    store.set(AppVersion.settingsKey, version);
    db.execute('COMMIT');
  } catch (_) {
    db.execute('ROLLBACK');
    rethrow;
  }
}
