import '../../features/calendar/month_window.dart';
import '../../features/events/domain/event_occurrence.dart';
import '../../features/events/event_provider.dart';
import '../../features/filters/filtro_condiviso.dart';
import '../../features/todos/todo_provider.dart';
import 'month_cache.dart';

/// Gli eventi del mese restano disponibili anche quando cambiano le to do.
class FinestreDeiMesi {
  final CachePerMese<DatiGrigliaMese> _memoria = CachePerMese();
  final _eventi = CachePerMese<Map<DateTime, List<EventOccurrence>>>();

  Map<DateTime, List<EventOccurrence>> eventiDi(
    DateTime mese,
    EventProvider eventi,
    FiltroCondiviso filtro,
  ) =>
      _eventi.di(
        mese: mese,
        firma: (eventi.generazione, filtro.firma),
        prepara: () => MonthWindow.raggruppaEventi(eventi, mese, filtro),
      );

  DatiGrigliaMese di({
    required DateTime mese,
    required EventProvider eventi,
    required TodoProvider todo,
    required FiltroCondiviso filtro,
  }) =>
      _memoria.di(
        mese: mese,
        firma: (
          eventi.generazione,
          todo.generazione,
          filtro.firma,
        ),
        prepara: () {
          final riepilogo = MonthWindow.riepilogaTodo(todo, mese, filtro);
          return (
            eventsByDay: eventiDi(mese, eventi, filtro),
            todoCounts: riepilogo.todoCounts,
            todoPreviews: riepilogo.todoPreviews,
          );
        },
      );
}
