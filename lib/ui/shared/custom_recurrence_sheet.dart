import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/recurrence/domain/recurrence_expansion.dart';
import '../../features/recurrence/domain/recurrence_label.dart';
import '../../features/recurrence/domain/recurrence_move.dart';
import '../../features/recurrence/domain/recurrence_rule.dart';
import '../../theme/design_tokens.dart';
import 'motion.dart';

Future<RecurrenceRule?> chooseCustomRecurrence(
  BuildContext context,
  RecurrenceRule? initial,
  DateTime anchor,
) =>
    showActaSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CustomRecurrenceSheet(initial: initial, anchor: anchor),
    );

enum _End { never, onDate, afterCount }

class _CustomRecurrenceSheet extends StatefulWidget {
  const _CustomRecurrenceSheet({required this.initial, required this.anchor});

  final RecurrenceRule? initial;
  final DateTime anchor;

  @override
  State<_CustomRecurrenceSheet> createState() => _CustomRecurrenceSheetState();
}

class _CustomRecurrenceSheetState extends State<_CustomRecurrenceSheet> {
  static const _frequencies = {
    RecurrenceFrequency.daily: 'Giorni',
    RecurrenceFrequency.weekly: 'Settimane',
    RecurrenceFrequency.monthly: 'Mesi',
    RecurrenceFrequency.yearly: 'Anni',
  };
  static const _days = ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom'];
  static const _fullDays = [
    'Lunedì',
    'Martedì',
    'Mercoledì',
    'Giovedì',
    'Venerdì',
    'Sabato',
    'Domenica',
  ];

  late final _interval = TextEditingController(
    text: '${widget.initial?.interval ?? 1}',
  );
  late final _count =
      TextEditingController(text: '${widget.initial?.count ?? 10}');
  late var _frequency = widget.initial?.frequency ?? RecurrenceFrequency.weekly;
  late final _initialDays = {
    for (final day in widget.initial?.weekdays ?? const <int>{})
      (day - 1 + (widget.initial?.offsetDays ?? 0)) % 7 + 1,
  };
  late final _daysSelected = {..._initialDays};
  late final _initialUntil = switch (widget.initial) {
    RecurrenceRule(until: final DateTime date, :final offsetDays) =>
      moveDay(date, offsetDays),
    _ => null,
  };
  late DateTime? _until = _initialUntil;
  late _End _end = _until != null
      ? _End.onDate
      : widget.initial?.count != null
          ? _End.afterCount
          : _End.never;
  bool _endChanged = false;

  @override
  void dispose() {
    _interval.dispose();
    _count.dispose();
    super.dispose();
  }

  RecurrenceRule? get _rule {
    final interval = int.tryParse(_interval.text);
    final count = _end == _End.afterCount
        ? int.tryParse(_count.text)
        : _endChanged
            ? null
            : widget.initial?.count;
    if (interval == null ||
        interval < 1 ||
        (_end == _End.afterCount && (count == null || count < 1)) ||
        (_end == _End.onDate &&
            (_until == null ||
                _until!.isBefore(DateUtils.dateOnly(widget.anchor))))) {
      return null;
    }
    final candidate = RecurrenceRule(
      frequency: _frequency,
      interval: interval,
      weekdays: _frequency == RecurrenceFrequency.weekly
          ? Set.unmodifiable(_daysSelected)
          : const {},
      until: _end == _End.onDate ? _until : null,
      count: count,
    );
    final initial = widget.initial;
    if (initial != null &&
        candidate.frequency == initial.frequency &&
        candidate.interval == initial.interval &&
        candidate.count == initial.count &&
        candidate.until == _initialUntil &&
        candidate.weekdays.length == _initialDays.length &&
        candidate.weekdays.containsAll(_initialDays)) {
      return initial;
    }
    return candidate;
  }

  Future<void> _pickDate() async {
    final first = DateUtils.dateOnly(widget.anchor);
    final prior = _until;
    final initial = prior == null || prior.isBefore(first) ? first : prior;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(initial.year + 30),
    );
    if (picked != null && mounted) setState(() => _until = picked);
  }

  Widget _number(TextEditingController controller, String label) => TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: 4,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: label, counterText: ''),
      );

  @override
  Widget build(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    final rule = _rule;
    final anchor = widget.anchor;
    final firstDates = rule == null
        ? const <DateTime>[]
        : expandOccurrences(
            rule,
            start: anchor,
            rangeStart: anchor,
            rangeEnd: DateTime(anchor.year + 3, anchor.month, anchor.day),
          ).take(3).toList();
    final shownDays = _daysSelected.isEmpty ? {anchor.weekday} : _daysSelected;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.l,
          0,
          AppSpacing.l,
          AppSpacing.l + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Ripetizione personalizzata',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.m),
            Row(
              children: [
                Expanded(child: _number(_interval, 'Ogni')),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  flex: 2,
                  child: DropdownButton<RecurrenceFrequency>(
                    value: _frequency,
                    isExpanded: true,
                    onChanged: (value) => setState(() => _frequency = value!),
                    items: [
                      for (final entry in _frequencies.entries)
                        DropdownMenuItem(
                            value: entry.key, child: Text(entry.value)),
                    ],
                  ),
                ),
              ],
            ),
            if (_frequency == RecurrenceFrequency.weekly) ...[
              const SizedBox(height: AppSpacing.m),
              const Text('Nei giorni'),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (var day = 1; day <= 7; day++)
                    FilterChip(
                      key: ValueKey('recurrence-day-$day'),
                      label: Text(_days[day - 1],
                          semanticsLabel: _fullDays[day - 1]),
                      selected: shownDays.contains(day),
                      onSelected:
                          !shownDays.contains(day) || shownDays.length > 1
                              ? (on) => setState(() {
                                    if (_daysSelected.isEmpty) {
                                      _daysSelected.add(anchor.weekday);
                                    }
                                    if (on) {
                                      _daysSelected.add(day);
                                    } else {
                                      _daysSelected.remove(day);
                                    }
                                  })
                              : null,
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.m),
            const Text('Termina'),
            DropdownButton<_End>(
              value: _end,
              isExpanded: true,
              onChanged: (value) => setState(() {
                _end = value!;
                _endChanged = true;
              }),
              items: const [
                DropdownMenuItem(value: _End.never, child: Text('Mai')),
                DropdownMenuItem(
                    value: _End.onDate, child: Text('In una data')),
                DropdownMenuItem(
                    value: _End.afterCount,
                    child: Text('Dopo un numero di volte')),
              ],
            ),
            if (_end == _End.onDate)
              OutlinedButton(
                onPressed: _pickDate,
                child: Text(_until == null
                    ? 'Scegli data di fine'
                    : material.formatMediumDate(_until!)),
              ),
            if (_end == _End.afterCount) _number(_count, 'Numero di volte'),
            if (rule != null) ...[
              const SizedBox(height: AppSpacing.s),
              Text(recurrenceLabel(rule, anchor: anchor),
                  key: const ValueKey('custom-recurrence-summary')),
              if (firstDates.isNotEmpty)
                Text(firstDates.map(material.formatShortDate).join(' · '),
                    style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: AppSpacing.m),
            FilledButton(
              onPressed:
                  rule == null ? null : () => Navigator.pop(context, rule),
              child: const Text('Applica ripetizione'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annulla'),
            ),
          ],
        ),
      ),
    );
  }
}
