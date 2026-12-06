import 'package:flutter/material.dart';

import '../../features/events/domain/event_occurrence.dart';
import '../../theme/color_resolver.dart';
import '../../theme/design_tokens.dart';
import '../shared/event_colors.dart';
import '../shared/formatters.dart';
import 'agenda_entry_text.dart';

/// Evento in agenda. La barretta indica il colore dell'evento, mentre
/// sfondo, titolo e orario seguono il tema.
class AgendaEventBox extends StatelessWidget {
  const AgendaEventBox({
    super.key,
    required this.occurrence,
    this.onTap,
    this.onLongPress,
  });

  final EventOccurrence occurrence;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fondo = scheme.surfaceContainer;
    final barra = ColorResolver.indicatorOn(
      occurrenceColor(context, occurrence),
      fondo,
    );
    final titolo = ColorResolver.textOn(scheme.onSurface, fondo);
    final orario = ColorResolver.textOn(scheme.onSurfaceVariant, fondo);
    final raggio = BorderRadius.circular(AppRadius.chip);

    return Material(
      color: fondo,
      borderRadius: raggio,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: raggio,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.m,
            vertical: AppSpacing.s,
          ),
          child: Row(
            children: [
              Container(
                key: const ValueKey('agenda-event-accent'),
                width: 4,
                height: 22,
                decoration: BoxDecoration(
                  color: barra,
                  borderRadius: BorderRadius.circular(AppRadius.bar),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: AgendaEntryText(
                  title: Text(
                    occurrence.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: titolo,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  details: [
                    if (!occurrence.event.allDay)
                      Text(
                        formatTimeRange(occurrence.start, occurrence.end),
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: orario),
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
