import '../events/domain/event_occurrence.dart';
import '../events/event_provider.dart';
import '../filters/filtro_condiviso.dart';
import '../todos/domain/todo.dart';
import '../todos/todo_provider.dart';
import '../todos/todo_recurrence.dart';
import '../todos/todo_windows.dart';

typedef DatiGrigliaMese = ({
  Map<DateTime, List<EventOccurrence>> eventsByDay,
  Map<DateTime, int> todoCounts,
  Map<DateTime, List<Todo>> todoPreviews,
});

/// Quello che la griglia del mese deve sapere, calcolato **una volta sola**.
///
/// Sta fuori dal widget perché è logica dei dati, non disegno: qui non entra
/// Material, e si può provare senza terminale. La vista dello mese chiedeva
/// queste quattro cose in mezzo al `build` (eventi per giorno, todo per giorno,
/// todo del giorno scelto, occorrenze del giorno scelto) e ogni ricostruzione le
/// rifaceva tutte — con la differenza che i todo li chiedeva **un giorno per
/// volta**, cioè ~45 giri su tutti i todo.
class MonthWindow {
  const MonthWindow({
    required this.eventsByDay,
    required this.todoCounts,
    required this.todosOfSelectedDay,
    required this.occurrencesOfSelectedDay,
    required this.needsMoreLine,
    this.todoPreviews = const {},
  });

  /// Gli eventi della griglia, per giorno (compresi i giorni di prima e dopo il
  /// mese che le righe mostrano).
  final Map<DateTime, List<EventOccurrence>> eventsByDay;

  /// Quanti todo **non fatti** cadono in ogni giorno della griglia, solo per i
  /// giorni che ne hanno almeno uno.
  final Map<DateTime, int> todoCounts;
  final Map<DateTime, List<Todo>> todoPreviews;

  /// I todo del giorno scelto: la sezione sotto la griglia.
  final List<Todo> todosOfSelectedDay;

  /// Le occorrenze del giorno scelto: la lista sotto la griglia.
  final List<EventOccurrence> occurrencesOfSelectedDay;

  /// Vero se un giorno della griglia ha più di tre eventi: la riga deve crescere
  /// per far stare il «+N».
  final bool needsMoreLine;

  /// La finestra della griglia: il mese più una settimana per parte.
  static (DateTime, DateTime) windowOf(DateTime focusedDay) {
    final first = DateTime(focusedDay.year, focusedDay.month, 1);
    final last = DateTime(focusedDay.year, focusedDay.month + 1, 0);
    return (
      DateTime(first.year, first.month, first.day - 7),
      DateTime(last.year, last.month, last.day + 7),
    );
  }

  /// Costruisce tutto quello che serve alla griglia, con **una** query per gli
  /// eventi e **una passata** sui todo.
  factory MonthWindow.of({
    required EventProvider events,
    required TodoProvider todos,
    required DateTime focusedDay,
    required DateTime selectedDay,
    required FiltroCondiviso filtro,
  }) {
    final dati = griglia(
      events: events,
      todos: todos,
      focusedDay: focusedDay,
      filtro: filtro,
    );
    final impegni = impegniDelGiorno(
      events: events,
      todos: todos,
      giorno: selectedDay,
      filtro: filtro,
    );
    return MonthWindow(
      eventsByDay: dati.eventsByDay,
      todoCounts: dati.todoCounts,
      todoPreviews: dati.todoPreviews,
      todosOfSelectedDay: impegni.todo,
      occurrencesOfSelectedDay: impegni.eventi,
      needsMoreLine:
          dati.eventsByDay.values.any((dayEvents) => dayEvents.length > 3),
    );
  }

  static DatiGrigliaMese griglia({
    required EventProvider events,
    required TodoProvider todos,
    required DateTime focusedDay,
    required FiltroCondiviso filtro,
  }) {
    final todo = riepilogaTodo(todos, focusedDay, filtro);
    return (
      eventsByDay: raggruppaEventi(events, focusedDay, filtro),
      todoCounts: todo.todoCounts,
      todoPreviews: todo.todoPreviews,
    );
  }

  static Map<DateTime, List<EventOccurrence>> raggruppaEventi(
    EventProvider events,
    DateTime mese,
    FiltroCondiviso filtro,
  ) {
    if (!filtro.mostraEventi) return const {};
    final (inizio, fine) = windowOf(mese);
    final byDay = <DateTime, List<EventOccurrence>>{};
    for (final occurrence in events.occurrencesBetween(
      inizio,
      DateTime(fine.year, fine.month, fine.day + 1),
    )) {
      if (filtro.passaEvento(occurrence)) {
        byDay.putIfAbsent(occurrence.date, () => []).add(occurrence);
      }
    }
    return byDay;
  }

  static ({
    Map<DateTime, int> todoCounts,
    Map<DateTime, List<Todo>> todoPreviews,
  }) riepilogaTodo(
    TodoProvider todos,
    DateTime mese,
    FiltroCondiviso filtro,
  ) {
    if (!filtro.mostraTodo) {
      return (todoCounts: const {}, todoPreviews: const {});
    }
    final (inizio, fine) = windowOf(mese);
    final counts = <DateTime, int>{};
    final previews = <DateTime, List<Todo>>{};
    for (final entry in todos.todosByDay(inizio, fine).entries) {
      var open = 0;
      final primi = <Todo>[];
      for (final todo in entry.value) {
        if (todos.isDoneOn(todo, entry.key) || !filtro.passaTodo(todo)) {
          continue;
        }
        open++;
        if (primi.length < 3) primi.add(todo);
      }
      if (open > 0) {
        counts[entry.key] = open;
        previews[entry.key] = primi;
      }
    }

    return (
      todoCounts: counts,
      todoPreviews: previews,
    );
  }

  static ({List<EventOccurrence> eventi, List<Todo> todo}) impegniDelGiorno({
    required EventProvider events,
    required TodoProvider todos,
    required DateTime giorno,
    required FiltroCondiviso filtro,
  }) =>
      (
        eventi: filtro.filtraEventi(events.occurrencesForDate(giorno)),
        todo: filtro.filtraTodo(todos.todosForDate(giorno)),
      );
}
