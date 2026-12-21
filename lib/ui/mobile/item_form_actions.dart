part of 'item_form.dart';

/// Le azioni del form, estratte per tenere `item_form.dart` sotto le 300 righe.
/// La part condivide lo stato: qui si legge e si scrive lo stesso `_ItemFormState`.
extension _ItemFormActions on _ItemFormState {
  void _initDates(Event? event, Todo? todo) {
    final anchor = event?.start ?? todo?.dueDate;
    final rule = _rule;
    if (rule != null && anchor != null) {
      _occurrenceDay =
          recurrenceDay(rule, anchor, widget.occurrenceDay ?? anchor);
    }
    _day = _occurrenceDay ?? dateOnly(event?.start ?? widget.day);
    _endDay = event == null
        ? _day
        : moveDay(_day, calendarDayDifference(event.start, event.end));
    _todo = ParteTodo.da(todo, giorno: widget.day);
    if (todo != null && _occurrenceDay != null) {
      _todo = _todo.conScadenza(_occurrenceDay);
    }
  }

  ItemNoteDraft _draftNoteLinks() {
    final id = widget.event?.id ?? widget.todo?.id;
    return ItemNoteDraft(id == null
        ? const []
        : widget.noteProvider
                ?.linksOfEntity(widget.event != null ? 'event' : 'todo', id) ??
            const []);
  }

  Widget _noteLinksField() => ItemNoteLinks(
        draft: _noteLinks,
        provider: widget.noteProvider!,
        recurring: _rule != null,
      );

  Future<void> _pickDay({required bool isStart}) async {
    final picked = await askItemDay(context, isStart ? _day : _endDay);
    if (picked == null || !mounted) return;
    aggiorna(() {
      if (isStart) {
        final days = DateTime.utc(_endDay.year, _endDay.month, _endDay.day)
            .difference(DateTime.utc(_day.year, _day.month, _day.day))
            .inDays;
        _day = dateOnly(picked);
        _endDay = DateTime(picked.year, picked.month, picked.day + days);
      } else {
        _endDay = dateOnly(picked);
      }
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await askItemTime(context,
        start: _start, end: _end, isStart: isStart, sameDay: _day == _endDay);
    if (picked == null || !mounted) return;
    aggiorna(() {
      _start = picked.start;
      _end = picked.end;
    });
  }

  bool _sameEventBounds(Event? event, DateTime day, DateTime endDay) =>
      event != null &&
      day == dateOnly(event.start) &&
      endDay == dateOnly(event.end) &&
      _start == TimeOfDay.fromDateTime(event.start) &&
      _end == TimeOfDay.fromDateTime(event.end) &&
      _allDay == event.allDay;

  void _tornaIndietro() {
    if (_title.text.trim().isEmpty) {
      Navigator.pop(context);
    } else {
      _save(daIndietro: true);
    }
  }

  Future<void> _save({bool daIndietro = false}) async {
    if (_saving) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      aggiorna(() => _error = 'Serve un titolo');
      return;
    }

    aggiorna(() {
      _saving = true;
      _error = null;
    });
    final isEvent = _type == ItemType.evento;
    final origin = _occurrenceDay;
    final target = isEvent ? _day : _todo.dueDate;
    RecurrenceMoveScope? scope;
    var daysToAnchor = 0;
    if (origin != null && target != null && _rule != null) {
      if (calendarDayDifference(origin, target) != 0) {
        scope = await askRecurrenceMoveScope(context);
        if (!mounted) return;
        if (scope == null) {
          aggiorna(() => _saving = false);
          return;
        }
      } else {
        final anchor = widget.event?.start ?? widget.todo?.dueDate ?? origin;
        daysToAnchor = calendarDayDifference(origin, anchor);
      }
    }
    final startDay = moveDay(_day, daysToAnchor);
    final endDay = moveDay(_endDay, daysToAnchor);
    final dueDate = _todo.dueDate;
    final error = await saveItem(
      context,
      ItemDraft(
        isEvent: isEvent,
        title: title,
        day: startDay,
        endDay: endDay,
        keepEventBounds: _sameEventBounds(widget.event, startDay, endDay),
        startMinutes: minutesOfDay(_start),
        endMinutes: minutesOfDay(_end),
        allDay: _allDay,
        priority: _todo.priority,
        dueDate: dueDate == null || daysToAnchor == 0
            ? dueDate
            : moveDay(dueDate, daysToAnchor),
        todoStartMinutes: _todo.startMinutes,
        todoEndMinutes: _todo.endMinutes,
        colorIndex: _colorIndex,
        colorHex: _colorHex,
        recurrenceRule: _rule?.toRuleString() ?? '',
        categoryIds: _categoryIds,
        location: _location,
        mapPin: _mapPin,
        note: _note,
        reminderLeads: _leads,
        reminderSound: _sound,
      ),
      event: widget.event,
      todo: widget.todo,
      noteProvider: widget.noteProvider,
      noteDraft: _noteLinks,
      moveOrigin: origin,
      moveScope: scope,
    ).catchError((Object error) {
      if (error is LinkedItemUnavailable) return error.message;
      if (error is RecurringItemChanged) {
        return 'La serie è cambiata. Riaprila e riprova.';
      }
      return isDeviceStorageFull(error)
          ? deviceStorageFullMessage
          : 'Impossibile salvare. Riprova.';
    });

    if (!mounted) return;
    if (error != null) {
      aggiorna(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.pop(context);
    if (daIndietro) {
      messenger?.showSnackBar(SnackBar(
        content:
            Text(_type == ItemType.evento ? 'Evento salvato' : 'To do salvato'),
      ));
    }
  }

  Future<void> _delete() async {
    final deleted = await deleteFromForm(
      context,
      title: _title.text,
      isEvent: _type == ItemType.evento,
      event: widget.event,
      todo: widget.todo,
      day: _occurrenceDay ?? widget.occurrenceDay,
    );
    if (deleted && mounted) Navigator.pop(context);
  }

  /// La prima categoria con un colore diventa il default dell'elemento, se
  /// l'utente non ha già scelto un colore a mano.
  void _cambiaCategorie(List<String> ids) {
    aggiorna(() {
      _categoryIds = ids;
      if (_coloreSceltoAMano) return;
      final colore = coloreDellaCategoria(
        evento: _type == ItemType.evento,
        categorie: context.read<CategoryController>().byIds(ids),
      );
      if (colore != null) {
        _colorIndex = colore.index;
        _colorHex = colore.hex;
      }
    });
  }
}
