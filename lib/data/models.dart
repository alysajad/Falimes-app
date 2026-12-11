import 'package:intl/intl.dart';

typedef JsonRow = Map<String, dynamic>;

String money(dynamic value) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: (integer(value) % 100 == 0) ? 0 : 2,
).format(integer(value) / 100);
int integer(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;
int parsePaise(String value) {
  final clean = value.trim().replaceAll(',', '');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(clean)) {
    throw const FormatException(
      'Enter a positive amount with at most two decimal places.',
    );
  }
  final parts = clean.split('.');
  final n =
      int.parse(parts[0]) * 100 +
      (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
  if (n <= 0 || n > 100000000000) {
    throw const FormatException(
      'Enter an amount greater than zero and within the supported limit.',
    );
  }
  return n;
}

// Hostel scheduling uses Indian local calendar days on every client device.
DateTime hostelTime(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 5, minutes: 30));
DateTime hostelDay(DateTime instant) {
  final local = hostelTime(instant);
  return DateTime.utc(local.year, local.month, local.day);
}

bool laundryWithinWindow(DateTime start, DateTime now) =>
    start.isAfter(now) &&
    !hostelDay(start).isBefore(hostelDay(now)) &&
    hostelDay(start).isBefore(hostelDay(now).add(const Duration(days: 2)));

String dateLabel(dynamic value, {bool time = false}) {
  if (value == null || '$value'.isEmpty) return '—';
  final d = DateTime.tryParse('$value');
  if (d == null) return '$value';
  final local = '$value'.length > 10
      ? d.toUtc().add(const Duration(hours: 5, minutes: 30))
      : d;
  return DateFormat(time ? 'd MMM, h:mm a' : 'd MMM yyyy').format(local);
}

String dateInput([DateTime? date]) =>
    DateFormat('yyyy-MM-dd').format(date ?? DateTime.now());
String label(String text) => text
    .replaceAll('_', ' ')
    .split(' ')
    .map((s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1))
    .join(' ');
String readableError(Object error) {
  final raw = error
      .toString()
      .replaceFirst('Exception: ', '')
      .replaceFirst('FormatException: ', '');
  if (raw.contains('PGRST202')) {
    return 'The database has not been set up yet. Apply the Falimees migrations in your Supabase project.';
  }
  if (raw.contains('duplicate') || raw.contains('23505')) {
    return 'This record or reservation already exists. Refresh and check before trying again.';
  }
  if (raw.contains('SocketException') ||
      raw.contains('Failed to fetch') ||
      raw.contains('ClientException')) {
    return 'Could not reach the server. Check your connection and retry.';
  }
  return raw.length > 400
      ? 'The request could not be completed. Refresh and try again.'
      : raw;
}

class Snapshot {
  Snapshot(this.data);
  final JsonRow data;
  JsonRow get profile => Map<String, dynamic>.from(data['profile'] ?? {});
  List<JsonRow> rows(String key) => (data[key] as List? ?? [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
  JsonRow? find(String table, dynamic id) {
    for (final r in rows(table)) {
      if (r['id'] == id) return r;
    }
    return null;
  }

  String person(dynamic id) => find('profiles', id)?['full_name'] ?? 'Resident';
  String property(dynamic id) =>
      find('properties', id)?['name'] ?? 'All properties';
  List<JsonRow> records(String kind) =>
      rows('records').where((r) => r['kind'] == kind).toList();
  int get due => data['resident_due'] != null
      ? integer(data['resident_due'])
      : rows('charges').fold(0, (sum, c) => sum + integer(c['balance']));
  JsonRow? get activeStay => rows('stays')
      .where(
        (s) => s['resident_id'] == profile['id'] && s['status'] == 'active',
      )
      .firstOrNull;
}
