import 'package:flutter/material.dart';

import '../../features/events/domain/event_occurrence.dart';
import '../../features/recurrence/domain/recurrence_label.dart';
import '../../features/recurrence/domain/recurrence_rule.dart';
import '../../theme/design_tokens.dart';
import '../shared/formatters.dart';

/// Una riga dell'agenda sotto il mese, con altezza adattabile al testo.
///
/// La ricorrenza si legge a schermo — "ogni lun-ven" invece di una data che
/// sembra l'unica volta — ed è l'unica cosa che distingue un evento singolo da
/// una serie, quindi sta nel sottotitolo e non in un'icona.
class EventTile extends StatelessWidget {
  const EventTile({
    super.key,
    required this.occurrence,
    required this.color,
    required this.onTap,
  });

  final EventOccurrence occurrence;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = recurrenceLabel(
      RecurrenceRule.tryParse(occurrence.event.recurrenceRule),
      anchor: occurrence.event.start,
    );
    // Un evento senza orario non ha un orario da mostrare: "00:00 – 23:59"
    // sarebbe rumore.
    final time = occurrence.event.allDay
        ? 'Tutto il giorno'
        : formatTimeRange(occurrence.start, occurrence.end);

    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.m,
            vertical: AppSpacing.s,
          ),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 12,
                child: DecoratedBox(
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                ),
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(occurrence.title, style: theme.textTheme.bodyLarge),
                    Text(
                      label.isEmpty ? time : '$time · $label',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
