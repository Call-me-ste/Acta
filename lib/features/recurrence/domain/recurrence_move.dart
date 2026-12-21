import 'recurrence_expansion.dart';
import 'recurrence_rule.dart';

enum RecurrenceMoveScope { occurrence, following, series }

DateTime moveDay(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

DateTime recurrenceExclusionDay(RecurrenceRule rule, DateTime occurrence) =>
    moveDay(occurrence, -rule.offsetDays);

int calendarDayDifference(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;

DateTime? recurrenceDay(RecurrenceRule rule, DateTime start, DateTime day) {
  final exact = expandOccurrences(
    rule,
    start: start,
    rangeStart: day,
    rangeEnd: day,
  );
  if (exact.isNotEmpty) return exact.first;
  if (moveDay(day, 0) != moveDay(start, 0)) return null;
  return expandOccurrences(rule,
          start: start,
          rangeStart: day,
          rangeEnd: DateTime(day.year + 30, day.month, day.day))
      .firstOrNull;
}

class RecurrenceMove {
  RecurrenceMove({
    required this.rule,
    required DateTime start,
    required this.origin,
    required this.target,
    required this.scope,
  }) : start = moveDay(start, 0);

  final RecurrenceRule rule;
  final DateTime start;
  final DateTime origin;
  final DateTime target;
  final RecurrenceMoveScope scope;

  int get displacement => calendarDayDifference(origin, target);
  DateTime get _anchor => rule.anchor ?? start;
  DateTime get _cut => recurrenceExclusionDay(rule, origin);

  DateTime get newStart => scope == RecurrenceMoveScope.series
      ? moveDay(start, displacement)
      : target;

  RecurrenceRule? get remaining {
    switch (scope) {
      case RecurrenceMoveScope.occurrence:
        return rule.withCalendar(excluded: {...rule.excluded, _cut});
      case RecurrenceMoveScope.following:
        final earlier = expandOccurrences(rule,
            start: start, rangeStart: start, rangeEnd: moveDay(origin, -1));
        if (earlier.isEmpty) return null;
        return rule.withCalendar(until: moveDay(_cut, -1), splitEnd: true);
      case RecurrenceMoveScope.series:
        return null;
    }
  }

  RecurrenceRule? get moved => switch (scope) {
        RecurrenceMoveScope.occurrence => null,
        RecurrenceMoveScope.following => rule.withCalendar(
            anchor: _anchor,
            from: _cut,
            offsetDays: rule.offsetDays + displacement,
            excluded: rule.excluded.where((day) => !day.isBefore(_cut)).toSet(),
          ),
        RecurrenceMoveScope.series => rule.withCalendar(
            anchor: _anchor,
            offsetDays: rule.offsetDays + displacement,
          ),
      };

  bool includes(DateTime day) => switch (scope) {
        RecurrenceMoveScope.occurrence => day == origin,
        RecurrenceMoveScope.following => !day.isBefore(origin),
        RecurrenceMoveScope.series => true,
      };
}
