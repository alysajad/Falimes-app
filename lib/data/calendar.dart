import 'models.dart';

// UTC components here hold the hostel wall clock. Convert to an instant
// only when writing a timestamp.
DateTime calendarDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);
DateTime minuteOf(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day, d.hour, d.minute);
DateTime? parseDay(String? text) {
  if (text == null || !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(text)) return null;
  final parsed = DateTime.tryParse('${text}T00:00:00Z');
  return parsed != null && dateInput(parsed) == text ? parsed : null;
}

DateTime? parseDisplayDay(String? text) {
  final parts = text?.trim().split('/');
  if (parts == null || parts.length != 3) return null;
  return parseDay('${parts[2]}-${parts[1]}-${parts[0]}');
}

DateTime? wallTime(String? value) {
  if (value == null ||
      !RegExp(
        r'^\d{4}-\d{2}-\d{2}T(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:\.\d+)?)?(?:Z|[+-](?:0\d|1[0-5]):[0-5]\d)$',
      ).hasMatch(value) ||
      parseDay(value.substring(0, 10)) == null) {
    return null;
  }
  final instant = DateTime.tryParse(value);
  return instant == null ? null : hostelTime(instant);
}

String nextMoveIn([DateTime? now]) =>
    dateInput(hostelDay(now ?? DateTime.now()).add(const Duration(days: 1)));

class CalendarBounds {
  const CalendarBounds(this.first, this.last, this.message);
  final DateTime first, last;
  final String message;
  bool contains(DateTime? d) =>
      d != null && !d.isBefore(first) && !d.isAfter(last);
  DateTime clamp(DateTime d) => d.isBefore(first)
      ? first
      : d.isAfter(last)
      ? last
      : d;
}

CalendarBounds boundsFor(
  String key,
  DateTime now, {
  String? kind,
  String? departure,
  String? earliest,
}) {
  final today = hostelDay(now);
  final current = hostelTime(now);
  final start = DateTime.utc(1900);
  final end = DateTime.utc(2100, 12, 31);
  final lastMinute = DateTime.utc(2100, 12, 31, 23, 59);
  const minute = Duration(minutes: 1);
  final next = minuteOf(current).add(minute);
  switch (key) {
    case 'birth_date':
      final year = today.year - 16;
      final limit = DateTime.utc(year, today.month, today.day);
      return CalendarBounds(
        start,
        limit.month == today.month
            ? limit
            : DateTime.utc(year, today.month + 1, 0),
        'Residents must be at least 16 years old.',
      );
    case 'preferred_date':
      return CalendarBounds(
        today.add(const Duration(days: 1)),
        end,
        'Choose tomorrow or a later move-in date.',
      );
    case 'paid_on':
    case 'incurred_on':
      final incurred = parseDay(earliest);
      return CalendarBounds(
        incurred ?? start,
        today,
        incurred == null
            ? 'Choose today or an earlier date.'
            : 'Choose a payment date from the expense date through today.',
      );
    case 'due_on':
      if (kind == 'opening_rent' || kind == 'opening_deposit') {
        return CalendarBounds(
          start,
          today,
          'Opening balances cannot be dated in the future.',
        );
      }
      return CalendarBounds(today, end, 'Choose today or a later due date.');
    case 'until_date':
      return CalendarBounds(today, end, 'A hold must end today or later.');
    case 'arrival_on':
      return CalendarBounds(
        today,
        today.add(const Duration(days: 2)),
        'Choose an arrival within the 48-hour reservation window.',
      );
    case 'departure':
    case 'expected_departure':
    case 'due_at':
      return CalendarBounds(next, lastMinute, 'Choose a future time in IST.');
    case 'return':
      final leave = wallTime(departure);
      final after = leave == null ? next : minuteOf(leave).add(minute);
      return CalendarBounds(
        after.isAfter(next) ? after : next,
        lastMinute,
        'Return must be after departure.',
      );
    case 'actual_at':
      final created = wallTime(earliest);
      return CalendarBounds(
        created == null ? start : minuteOf(created),
        minuteOf(current),
        'Choose a completion time between task creation and now.',
      );
    default:
      throw ArgumentError('Missing calendar rule for $key');
  }
}

DateTime? taskStart(JsonRow record) {
  final created = DateTime.tryParse(record['created_at'] ?? '');
  final due = DateTime.tryParse(record['details']?['due_at'] ?? '');
  // Missed recurring work may be materialised after its scheduled time.
  return due != null && created != null && due.isBefore(created)
      ? due
      : created;
}

void checkReportRange(String from, String to, DateTime now) {
  final start = parseDay(from), end = parseDay(to);
  if (start == null ||
      end == null ||
      start.isBefore(DateTime.utc(2020)) ||
      end.isAfter(hostelDay(now)) ||
      start.isAfter(end) ||
      end.difference(start).inDays > 730) {
    throw const FormatException(
      'Choose dates from 2020 through today, at most 730 days apart.',
    );
  }
}

bool canCancelLaundry(JsonRow? slot, DateTime now, {bool staff = false}) {
  final start = DateTime.tryParse(slot?['starts_at'] ?? '');
  return start != null &&
      start.isAfter(now.add(Duration(hours: staff ? 0 : 1)));
}
