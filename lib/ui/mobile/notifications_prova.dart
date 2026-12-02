import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../features/notifications/domain/reminder_plan.dart';
import '../../features/notifications/notification_settings_controller.dart';
import '../../features/notifications/notification_sink.dart';
import '../../features/notifications/reminder_platform.dart';
import 'notifications_rows.dart';

export '../../features/notifications/domain/reminder_plan.dart'
    show idAvvisoDiProva;

/// La riga **«Prova: mandami un avviso fra un minuto»**.
///
/// Serve a una domanda sola, che è quella di tutti: *funziona?* Chi non sa se la
/// catena è a posto non deve aspettare che scada un todo o che cominci un evento
/// — e non deve credere sulla parola.
///
class RigaProvaAvviso extends StatelessWidget {
  const RigaProvaAvviso({super.key, this.onScheduled});

  final VoidCallback? onScheduled;

  @override
  Widget build(BuildContext context) {
    return RigaScelta(
      chiave: 'notifica-prova',
      icona: Icons.play_circle_outline,
      titolo: 'Invia un avviso di prova',
      nota: 'Programma un avviso e blocca lo schermo',
      freccia: false,
      onTocca: () => _prova(context),
    );
  }

  Future<void> _prova(BuildContext context) async {
    final notifiche = context.read<NotificationSettingsController>();
    final sink = context.read<NotificationSink>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await sink.permessoConcesso()) {
      if (context.mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Consenti prima le notifiche di Acta.')),
        );
      }
      return;
    }
    final esatto = await sink.puoPianificareEsatto();
    final quando = DateTime.now()
        .add(const Duration(minutes: 1))
        .copyWith(millisecond: 0, microsecond: 0);
    final ore = notifiche.quietHours;

    try {
      await sink.pianifica(
        ScheduledReminder(
          id: idAvvisoDiProva,
          itemId: 'prova',
          when: quando,
          title: 'Avviso di prova',
          kind: ReminderKind.evento,
          // Suona come suonerebbe un evento vero a quest'ora: dentro le ore
          // silenziose la prova è **muta**, ed è la verità — non una promessa.
          sound: notifiche.suona,
          quiet: ore != null && isQuiet(quando, ore),
        ),
        notifiche,
      );
    } catch (_) {
      if (context.mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Prova non programmata. Riprova.')),
        );
      }
      return;
    }
    await const ReminderPlatform().recordPreview(quando);
    if (!context.mounted) return;
    onScheduled?.call();

    final ora = DateFormat('HH:mm:ss').format(quando);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(esatto
              ? 'Avviso previsto alle $ora'
              : 'Avviso previsto alle $ora. Android può ritardarlo.')));
  }
}
