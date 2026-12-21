import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/events/domain/event_occurrence.dart';
import '../../features/todos/domain/todo.dart';
import '../../features/todos/todo_provider.dart';
import '../../features/todos/todo_recurrence.dart';
import '../../theme/design_tokens.dart';
import '../shared/empty_state.dart';
import '../shared/event_colors.dart';
import '../shared/feedback.dart';
import 'day_todo_section.dart';
import 'event_tile.dart';
import 'item_detail_sheet.dart';
import 'todo_compact_row.dart';

List<Widget> impegniSottoIlMese({
  required DateTime giorno,
  required List<EventOccurrence> eventi,
  required List<Todo> todo,
  required bool compatta,
}) =>
    [
      if (compatta && todo.isNotEmpty)
        SliverToBoxAdapter(
          child: DayTodoSection(day: giorno, todos: todo),
        ),
      _RigheSottoIlMese(
        giorno: giorno,
        eventi: eventi,
        todo: compatta ? const [] : todo,
      ),
    ];

class _RigheSottoIlMese extends StatelessWidget {
  const _RigheSottoIlMese({
    required this.giorno,
    required this.eventi,
    required this.todo,
  });

  final DateTime giorno;
  final List<EventOccurrence> eventi;
  final List<Todo> todo;

  @override
  Widget build(BuildContext context) {
    if (eventi.isEmpty && todo.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.m,
            AppSpacing.xl + AppSpacing.l,
            AppSpacing.m,
          ),
          child: SizedBox(
            height: 148,
            child: EmptyState(
              icon: Icons.event_busy_outlined,
              message: 'Nessun evento in questo giorno',
            ),
          ),
        ),
      );
    }

    final palette = activePalette(context);
    final brightness = Theme.of(context).brightness;
    return SliverList.builder(
      addAutomaticKeepAlives: false,
      itemCount: eventi.length + todo.length,
      itemBuilder: (context, index) {
        if (index >= eventi.length) {
          final riga = todo[index - eventi.length];
          final provider = context.read<TodoProvider>();
          return Padding(
            key: ValueKey(riga.id),
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: TodoCompactRow(
              todo: riga,
              card: true,
              dalCalendario: true,
              done: provider.isDoneOn(riga, giorno),
              onOpen: () => showItemDetail(context, todo: riga, day: giorno),
              onToggle: () {
                tickFeedback();
                provider.toggleForDay(riga, giorno);
              },
            ),
          );
        }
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
