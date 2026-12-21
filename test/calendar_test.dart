import 'package:falimees/data/calendar.dart';
import 'package:falimees/data/demo.dart';
import 'package:falimees/data/models.dart';
import 'package:falimees/data/store.dart';
import 'package:falimees/features/forms.dart';
import 'package:falimees/shared/calendar_localizations.dart';
import 'package:falimees/shared/csv_export.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final midnight = DateTime.utc(2026, 12, 31, 18, 30);
  final before = midnight.subtract(const Duration(seconds: 1));
  final today = DateTime.utc(2027);
  final yesterday = DateTime.utc(2026, 12, 31);
  final tomorrow = DateTime.utc(2027, 1, 2);

  test('IST midnight changes the hostel day and expiry without moving date-only fields', () {
    expect(nextMoveIn(before), '2027-01-01');
    expect(nextMoveIn(midnight), '2027-01-02');
    expect(
      dateLabel(before.toIso8601String(), time: true),
      '31/12/2026, 23:59 IST',
    );
    expect(
      dateLabel(midnight.toIso8601String(), time: true),
      '01/01/2027, 00:00 IST',
    );
    expect(dateLabel('2026-12-31', time: true), '31/12/2026');
    expect(
      dateLabel('2026-12-31T13:30:00-05:00', time: true),
      '01/01/2027, 00:00 IST',
    );
    expect(
      toCsv([
        {'paid_on': '2026-12-31', 'actual_at': midnight.toIso8601String()},
      ]),
      contains('"31/12/2026","01/01/2027, 00:00 IST"'),
    );
    expect(boundsFor('preferred_date', before).contains(today), isTrue);
    expect(boundsFor('preferred_date', midnight).contains(today), isFalse);
    expect(boundsFor('preferred_date', midnight).contains(tomorrow), isTrue);
    expect(boundsFor('arrival_on', midnight).contains(today), isTrue);
    expect(
      boundsFor('arrival_on', midnight).contains(DateTime.utc(2027, 1, 4)),
      isFalse,
    );
  });
  test(
    'typed calendar dates are strict, including leap years and age limits',
    () {
      const loc = HostelLocalizations();
      expect(loc.parseCompactDate('29/02/2024'), DateTime(2024, 2, 29));
      expect(loc.formatCompactDate(DateTime(2024, 2, 9)), '09/02/2024');
      for (final bad in [
        '29/02/2023',
        '31/04/2026',
        '1/2/2026',
        '02/14/2026',
        '2026-02-14',
      ]) {
        expect(loc.parseCompactDate(bad), isNull);
      }
      final dob = boundsFor('birth_date', midnight);
      expect(dob.contains(DateTime.utc(2011)), isTrue);
      expect(dob.contains(DateTime.utc(2011, 1, 2)), isFalse);
      expect(
        boundsFor('birth_date', DateTime.utc(2024, 2, 29)).last,
        DateTime.utc(2008, 2, 29),
      );
    },
  );
  test('accounting dates, holds, and report periods have different bounds', () {
    for (final key in ['paid_on', 'incurred_on']) {
      expect(boundsFor(key, midnight).contains(tomorrow), isFalse);
      expect(boundsFor(key, midnight).contains(yesterday), isTrue);
    }
    final pay = boundsFor('paid_on', midnight, earliest: '2027-01-01');
    expect(pay.contains(yesterday), isFalse);
    expect(pay.contains(today), isTrue);
    for (final key in ['due_on', 'until_date']) {
      expect(boundsFor(key, midnight).contains(yesterday), isFalse);
      expect(boundsFor(key, midnight).contains(today), isTrue);
    }
    for (final kind in ['opening_rent', 'opening_deposit']) {
      final due = boundsFor('due_on', midnight, kind: kind);
      expect(due.contains(yesterday), isTrue);
      expect(due.contains(tomorrow), isFalse);
    }
    checkReportRange('2025-01-01', '2027-01-01', midnight);
    for (final range in [
      ['2024-12-31', '2027-01-01'],
      ['2027-01-01', '2026-12-31'],
      ['2027-01-01', '2027-01-02'],
    ]) {
      expect(
        () => checkReportRange(range.first, range.last, midnight),
        throwsFormatException,
      );
    }
  });
  test(
    'future minutes, overnight leave, completion and cancellation cutoffs',
    () {
      for (final key in ['departure', 'due_at', 'expected_departure']) {
        expect(boundsFor(key, before).first, today);
        expect(boundsFor(key, midnight).first, DateTime.utc(2027, 1, 1, 0, 1));
      }
      final back = boundsFor(
        'return',
        before,
        departure: '2027-01-01T23:59:00+05:30',
      );
      expect(back.first, tomorrow);
      final completed = boundsFor(
        'actual_at',
        midnight,
        earliest: '2026-12-31T18:27:22Z',
      );
      expect(completed.first, DateTime.utc(2026, 12, 31, 23, 57));
      expect(completed.last, today);
      final slot = {'starts_at': '2026-12-31T19:30:00Z'};
      expect(canCancelLaundry(slot, before), isTrue);
      expect(canCancelLaundry(slot, midnight), isFalse);
      expect(canCancelLaundry(slot, midnight, staff: true), isTrue);
      expect(
        canCancelLaundry(
          slot,
          midnight.add(const Duration(hours: 1)),
          staff: true,
        ),
        isFalse,
      );
    },
  );
  test('demo rejects direct invalid submissions before any mutation', () {
    final db = DemoDatabase();
    expect(
      () => db.admission('refer', {'preferred_date': dateInput()}, 'manager'),
      throwsFormatException,
    );
    expect(
      () => db.command('admin', 'record.create', {
        'kind': 'task',
        'details': {'due_at': '2000-01-01T01:00:00Z'},
      }),
      throwsFormatException,
    );
    expect(
      () => db.command('manager', 'booking.approve', {
        'id': 'booking-nora',
        'arrival_on': '2000-01-01',
      }),
      throwsFormatException,
    );
    expect(db.find('bookings', 'booking-nora')['status'], 'submitted');
  });

  test('changing report dates filters demo transactions and dated tasks', () {
    final db = DemoDatabase();
    final day = hostelDay(DateTime.now());
    final previous = dateInput(day.subtract(const Duration(days: 1)));
    final current = dateInput(day);
    final earlier = db
        .report('admin', DemoDatabase.propertyId, previous, previous)
        .single;
    final latest = db
        .report('admin', DemoDatabase.propertyId, current, current)
        .single;
    for (final key in ['billed', 'rent_collected', 'tasks_completed']) {
      expect(earlier[key], 0);
      expect(latest[key], greaterThan(0));
    }
  });

  Future<void> openForm(
    WidgetTester t,
    List<FormFieldSpec> fields,
    JsonRow saved,
  ) async {
    final store = FalimeesStore(null);
    addTearDown(store.dispose);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [HostelCalendarDelegate()],
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCommandForm(
                context,
                store,
                title: 'Test',
                action: 'test',
                fields: fields,
                submit: (values) async {
                  saved.addAll(values);
                  return {};
                },
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
  }

  testWidgets('move-in calendar starts tomorrow and saves a date-only value', (
    t,
  ) async {
    final saved = <String, dynamic>{};
    await openForm(t, [
      FormFieldSpec(
        'preferred_date',
        'Move in',
        type: 'date',
        initial: nextMoveIn(),
      ),
    ], saved);
    await t.tap(find.byType(TextFormField));
    await t.pumpAndSettle();
    final picker = t.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    expect(dateInput(picker.firstDate), nextMoveIn());
    expect(dateInput(picker.currentDate), dateInput());
    expect(find.text(dateLabel(nextMoveIn())), findsWidgets);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(saved['preferred_date'], nextMoveIn());
  });
  testWidgets('leave return depends on departure and saves in UTC', (t) async {
    final saved = <String, dynamic>{};
    await openForm(t, const [
      FormFieldSpec('departure', 'Depart', type: 'datetime'),
      FormFieldSpec('return', 'Return', type: 'datetime'),
    ], saved);
    final fields = find.byType(TextFormField);
    expect(t.widget<TextFormField>(fields.last).enabled, isFalse);
    for (final i in [0, 1]) {
      await t.tap(fields.at(i));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.text('Time in IST'), findsOneWidget);
      await t.tap(find.text('Set time'));
      await t.pumpAndSettle();
      expect(t.widget<TextFormField>(fields.last).enabled, isTrue);
    }
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(saved['departure'], endsWith('Z'));
    expect(
      DateTime.parse(saved['return'])
          .isAfter(DateTime.parse(saved['departure'])),
      isTrue,
    );
  });
}
