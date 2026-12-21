import 'package:flutter/material.dart';

import '../../features/settings/app_settings_controller.dart';
import '../../theme/design_tokens.dart';

/// Le scorciatoie di creazione flottanti sul lato destro del calendario.
/// Il ritorno a oggi vive nell'intestazione (`[21]`) e nel ri-tocco della
/// scheda Calendario, così nessuna pillola copre le celle o gli eventi.
class CalendarActions extends StatelessWidget {
  const CalendarActions({
    super.key,
    required this.onNewEvent,
    required this.onNewTodo,
  });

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
        onNewEvent: onNewEvent,
        onNewTodo: onNewTodo,
      );

  final VoidCallback onNewEvent;
  final VoidCallback onNewTodo;

  @override
  Widget build(BuildContext context) {
    return Column(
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
    );
  }
}
