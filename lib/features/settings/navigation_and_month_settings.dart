part of 'app_settings_controller.dart';

/// Le sezioni assegnabili ai 3 slot personalizzabili della barra inferiore
/// (attorno a Calendario al centro e Altro a destra).
enum SchedaBarra { todo, agenda, note, impostazioni }

/// Livello di dettaglio delle celle del Calendario Mese quando è compatto.
enum StileMeseCompatto { minimal, anteprime }

/// Primo giorno della settimana nella griglia del mese.
enum InizioSettimana { lunedi, domenica }

extension NavigationAndMonthSettings on AppSettingsController {
  static const barSlotsKey = 'bottomBarSlots';
  static const monthCompactStyleKey = 'monthCompactStyle';
  static const weekStartKey = 'weekStart';
  static const widgetTodoModeKey = 'widgetTodoMode';
  static const widgetTodoModeUpdatedAtKey = 'widgetTodoModeUpdatedAt';

  static const List<SchedaBarra> defaultBarSlots = [
    SchedaBarra.note,
    SchedaBarra.todo,
    SchedaBarra.agenda,
  ];

  static List<SchedaBarra> parseBarSlots(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return List<SchedaBarra>.of(defaultBarSlots);
    }
    final parsed = <SchedaBarra>[];
    for (final part in raw.split(',')) {
      final trimmed = part.trim();
      for (final value in SchedaBarra.values) {
        if (value.name == trimmed && !parsed.contains(value)) {
          parsed.add(value);
          break;
        }
      }
      if (parsed.length == 3) break;
    }
    for (final fallback in defaultBarSlots) {
      if (parsed.length == 3) break;
      if (!parsed.contains(fallback)) parsed.add(fallback);
    }
    return parsed;
  }

  void _loadNavigationAndMonth(Map<String, String> values) {
    _barSlots = parseBarSlots(values[barSlotsKey]);
    _stileMeseCompatto = AppSettingsController._enumOf(
      StileMeseCompatto.values,
      values[monthCompactStyleKey],
      StileMeseCompatto.minimal,
    );
    _inizioSettimana = AppSettingsController._enumOf(
      InizioSettimana.values,
      values[weekStartKey],
      InizioSettimana.lunedi,
    );
    _todoNeiWidget = AppSettingsController._enumOf(
      TodoInCalendario.values,
      values[widgetTodoModeKey],
      TodoInCalendario.compatta,
    );
    _todoNeiWidgetAggiornatoIl =
        int.tryParse(values[widgetTodoModeUpdatedAtKey] ?? '') ?? 0;
  }

  List<SchedaBarra> get barSlots => List<SchedaBarra>.unmodifiable(_barSlots);

  StileMeseCompatto get stileMeseCompatto => _stileMeseCompatto;

  InizioSettimana get inizioSettimana => _inizioSettimana;

  int get primoGiornoSettimana => _inizioSettimana == InizioSettimana.domenica
      ? DateTime.sunday
      : DateTime.monday;

  TodoInCalendario get todoNeiWidget => _todoNeiWidget;

  int get todoNeiWidgetAggiornatoIl => _todoNeiWidgetAggiornatoIl;

  void setTodoNeiWidget(TodoInCalendario modo) {
    if (modo == _todoNeiWidget && _todoNeiWidgetAggiornatoIl > 0) return;
    _todoNeiWidget = modo;
    _todoNeiWidgetAggiornatoIl = DateTime.now().millisecondsSinceEpoch;
    final stamp = '$_todoNeiWidgetAggiornatoIl';
    _write(widgetTodoModeKey, modo.name);
    scheduleMicrotask(() => _store.set(widgetTodoModeUpdatedAtKey, stamp));
  }

  /// Imposta lo slot [slotIndex] (0, 1 o 2) su [scheda].
  /// Se [scheda] era già in un altro slot, i due slot si scambiano così non
  /// esistono duplicati.
  void setBarSlot(int slotIndex, SchedaBarra scheda) {
    if (slotIndex < 0 || slotIndex >= 3) return;
    if (_barSlots[slotIndex] == scheda) return;
    final next = List<SchedaBarra>.of(_barSlots);
    final existing = next.indexOf(scheda);
    if (existing != -1) {
      next[existing] = next[slotIndex];
    }
    next[slotIndex] = scheda;
    _barSlots = next;
    _write(barSlotsKey, next.map((e) => e.name).join(','));
  }

  void resetBarSlots() {
    _barSlots = List<SchedaBarra>.of(defaultBarSlots);
    _remove(barSlotsKey);
  }

  void setStileMeseCompatto(StileMeseCompatto stile) {
    if (stile == _stileMeseCompatto) return;
    _stileMeseCompatto = stile;
    _write(monthCompactStyleKey, stile.name);
  }

  void setInizioSettimana(InizioSettimana valore) {
    if (valore == _inizioSettimana) return;
    _inizioSettimana = valore;
    _write(weekStartKey, valore.name);
  }
}
