import 'package:flutter/material.dart';

import '../../features/events/domain/event_occurrence.dart';
import '../../features/todos/domain/todo.dart';
import '../shared/empty_state.dart';
import '../shared/event_colors.dart';
import 'day_todo_section.dart';
import 'event_tile.dart';
import 'item_detail_sheet.dart';

List<Widget> impegniSottoIlMese({
  required DateTime giorno,
  required List<EventOccurrence> eventi,
  required List<Todo> todo,
}) =>
    [
      if (todo.isNotEmpty)
        SliverToBoxAdapter(
          child: DayTodoSection(day: giorno, todos: todo),
        ),
      EventiSottoIlMese(giorno: giorno, eventi: eventi),
    ];

class EventiSottoIlMese extends StatelessWidget {
  const EventiSottoIlMese({
    super.key,
    required this.giorno,
    required this.eventi,
  });

  final DateTime giorno;
  final List<EventOccurrence> eventi;

  @override
  Widget build(BuildContext context) {
    if (eventi.isEmpty) {
      return const SliverToBoxAdapter(
        child: SizedBox(
          height: 220,
          child: EmptyState(
            icon: Icons.event_busy_outlined,
            message: 'Nessun evento in questo giorno',
          ),
        ),
      );
    }

    final palette = activePalette(context);
    final brightness = Theme.of(context).brightness;
    return SliverList.builder(
      addAutomaticKeepAlives: false,
      itemCount: eventi.length,
      itemBuilder: (context, index) {
        final occurrence = eventi[index];
        return EventTile(
          occurrence: occurrence,
          color: occurrenceColorFor(palette, brightness, occurrence),
          onTap: () => showItemDetail(
            context,
            event: occurrence.event,
            day: giorno,
          ),
        );
      },
    );
  }
}
