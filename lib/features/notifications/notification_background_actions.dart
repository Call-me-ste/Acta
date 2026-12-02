part of 'flutter_local_notifications_sink.dart';

Future<void> _ultimaAzione = Future.value();

@pragma('vm:entry-point')
void _azioneNotificaAndroid(NotificationResponse risposta) {
  _ultimaAzione = _ultimaAzione.then((_) => _eseguiAzione(risposta));
}

Future<void> _eseguiAzione(NotificationResponse risposta) async {
  final payload = risposta.payload;
  final target = NotificationTarget.parse(payload);
  if (payload == null || target == null) return;

  final db = DatabaseService();
  try {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await initializeDateFormatting('it_IT');
    await db.init(
      primaDiMigrare: (_) async => throw const MigrationBackupRequired(),
    );
    final impostazioni = NotificationSettingsController(db.settings)..load();
    final azioni = NotificationActions(db);
    final ok = switch (risposta.actionId) {
      notificationSnoozeAction => azioni.rimanda(
          target,
          payload,
          DateTime.now(),
          impostazioni,
        ),
      notificationDoneAction => azioni.completa(target),
      _ => false,
    };
    if (!ok) return;

    final sink = FlutterLocalNotificationsSink();
    final id = risposta.id;
    if (id != null) await sink.annulla(id);
    await NotificationScheduler(db, impostazioni, sink).riconcilia();
  } catch (errore) {
    debugPrint('Azione notifica Planner: $errore');
  } finally {
    db.close();
  }
}
