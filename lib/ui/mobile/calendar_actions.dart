import 'package:flutter/material.dart';

import '../../features/calendar/calendar_focus.dart';
import '../../features/settings/app_settings_controller.dart';
import '../../theme/design_tokens.dart';
import 'back_to_today_button.dart';

/// Le scorciatoie di creazione e il ritorno alla data di oggi.
class CalendarActions extends StatelessWidget {
  const CalendarActions({
    super.key,
    required this.mostrato,
    required this.today,
    required this.onToday,
    required this.onNewEvent,
    required this.onNewTodo,
  });

  /// Le azioni **cosi' come le vuole il calendario**: la regola di quando
  /// offrire «torna a oggi» sta qui, con il widget, e la pagina dice solo cosa
  /// fare. Sta qui anche per il tetto di righe di `calendar_page.dart`.
  static Widget perLaPagina({
    required CalendarView view,
    required DateTime selectedDay,
    required DateTime focusedDay,
    required DateTime now,
    required ValueChanged<DateTime> onToday,
    required VoidCallback onNewEvent,
    required VoidCallback onNewTodo,
  }) =>
      CalendarActions(
        mostrato: shouldOfferToday(
          view: view,
          selectedDay: selectedDay,
          focusedDay: focusedDay,
          today: now,
        ),
        today: now,
        onToday: () => onToday(now),
        onNewEvent: onNewEvent,
        onNewTodo: onNewTodo,
      );

  /// Se il ritorno a oggi va mostrato: guardando oggi non occupa spazio.
  final bool mostrato;

  /// Il giorno verso cui riporta, per l'etichetta «Oggi 17 set».
  final DateTime today;

  final VoidCallback onToday;
  final VoidCallback onNewEvent;
  final VoidCallback onNewTodo;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (mostrato) ...[
          Flexible(child: BackToTodayButton(onPressed: onToday, today: today)),
          const SizedBox(width: AppSpacing.s),
        ],
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filledTonal(
              onPressed: onNewTodo,
              tooltip: 'Nuovo To do',
              icon: const Icon(Icons.add_task),
            ),
            const SizedBox(height: AppSpacing.s),
            FloatingActionButton(
              onPressed: onNewEvent,
              tooltip: 'Nuovo evento',
              child: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }
}
