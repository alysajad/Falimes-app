import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import 'calendar.dart';
import 'models.dart';
import 'profile_values.dart';

/// Deliberately separate, in-memory demo. It never writes to the live project.
class DemoDatabase {
  DemoDatabase() {
    _seed();
  }
  final Map<String, List<JsonRow>> tables = {};
  final Map<String, Uint8List> media = {};
  static const propertyId = 'garden-house';
  static const users = {
    'resident': 'ava',
    'manager': 'manager',
    'admin': 'admin',
  };
  String id() => const Uuid().v4();
  List<JsonRow> rows(String key) => tables.putIfAbsent(key, () => []);
  JsonRow find(String key, dynamic value) => rows(key).firstWhere(
    (x) => x['id'] == value,
    orElse: () => throw Exception('Record not found.'),
  );
  JsonRow insert(String key, JsonRow values) {
    final row = {
      'id': id(),
      'created_at': DateTime.now().toUtc().toIso8601String(),
      ...values,
    };
    rows(key).insert(0, row);
    return row;
  }

  void _seed() {
    final today = dateInput();
    rows('properties').addAll([
      {
        'id': propertyId,
        'name': 'Garden House',
        'locality': 'Kakkanad, Kochi',
        'phone': '+91 90000 00000',
        'upi_id': 'demo@upi',
        'payee': 'Falimees (demo)',
      },
      {
        'id': 'lake-house',
        'name': 'Lake House',
        'locality': 'Edappally, Kochi',
        'phone': '+91 90000 00001',
        'upi_id': 'lake-demo@upi',
        'payee': 'Falimees (demo)',
      },
    ]);
    for (final house in rows('properties')) {
      final garden = house['id'] == propertyId;
      insert('listings', {
        'property_id': house['id'],
        'published': true,
        'accepting': true,
        'description': garden
            ? 'A quiet house with a shared garden and study spaces.'
            : 'A shared home near the metro with a rooftop dining area.',
        'rent': garden ? 650000 : 700000,
        'deposit': 1000000,
        'rooms': garden ? 'Twin, Triple' : 'Single, Twin',
        'amenities': 'Wi-Fi, Laundry, Meals, Study area',
        'rules': 'Keep shared areas tidy. Quiet hours begin at 10 pm.',
        'photos': '',
        'map_url': '',
      });
    }
    for (final role in users.keys) {
      rows('profiles').add({
        'id': users[role],
        'full_name': role == 'resident'
            ? 'Ava Thomas'
            : role == 'manager'
            ? 'Meera Nair'
            : 'Falimees Admin',
        'email': '$role@example.test',
        'role': role,
        'status': 'active',
        'property_id': propertyId,
        'phone': '+919000000000',
        'address': 'Kochi, Kerala',
        'birth_date': '2002-04-12',
        'verified_birth_date': '2002-04-12',
        'emergency_contact': 'Anita · +919000000001',
        'emergency_name': 'Anita',
        'emergency_phone': '+919000000001',
        'gender': role == 'resident' ? 'female' : 'prefer_not_to_say',
        'avatar_id': role == 'resident' ? 'woman' : null,
        'guardian_name': 'Anita Thomas',
        'guardian_phone': '+919000000001',
        'guardian_verified': true,
        'identity_status': 'verified',
        'monthly_rent': 750000,
        'deposit_required': 1000000,
      });
    }
    rows('profiles').addAll([
      {
        'id': 'nora',
        'full_name': 'Nora James',
        'role': 'resident',
        'property_id': propertyId,
        'status': 'active',
        'identity_status': 'pending',
        'monthly_rent': 750000,
        'email': 'nora@example.test',
        'birth_date': '2004-05-01',
      },
      {
        'id': 'isha',
        'full_name': 'Isha Menon',
        'role': 'resident',
        'property_id': propertyId,
        'status': 'active',
        'identity_status': 'verified',
        'verified_birth_date': '2001-08-01',
        'monthly_rent': 800000,
        'emergency_contact': 'Family 9000000002',
        'email': 'isha@example.test',
      },
    ]);
    for (var i = 0; i < 12; i++) {
      rows('beds').add({
        'id': 'bed-$i',
        'property_id': propertyId,
        'room': '${101 + i ~/ 3}',
        'label': ['A', 'B', 'C'][i % 3],
        'blocked': false,
        'occupancy': i < 7 ? 'occupied' : 'available',
      });
    }
    rows('stays').add({
      'id': 'stay-ava',
      'resident_id': 'ava',
      'property_id': propertyId,
      'bed_id': 'bed-0',
      'status': 'active',
      'started_at': '2026-08-12T09:00:00Z',
    });
    rows('charges').addAll([
      {
        'id': 'rent-ava',
        'resident_id': 'ava',
        'property_id': propertyId,
        'kind': 'rent',
        'label': 'Monthly rent',
        'amount': 750000,
        'balance': 500000,
        'due_on': today,
      },
      {
        'id': 'deposit-ava',
        'resident_id': 'ava',
        'property_id': propertyId,
        'kind': 'deposit',
        'label': 'Refundable deposit',
        'amount': 1000000,
        'balance': 0,
        'due_on': '2026-08-12',
      },
      {
        'id': 'rent-isha',
        'resident_id': 'isha',
        'property_id': propertyId,
        'kind': 'rent',
        'label': 'Monthly rent',
        'amount': 800000,
        'balance': 800000,
        'due_on': today,
      },
    ]);
    rows('payments').addAll([
      {
        'id': 'payment-ava',
        'resident_id': 'ava',
        'property_id': propertyId,
        'amount': 250000,
        'reference': 'DEMO120042',
        'recipient': 'demo@upi',
        'payer': 'Anita Thomas (parent)',
        'paid_on': today,
        'intended_charge': 'rent-ava',
        'status': 'verified',
        'note': 'Bank transaction verified.',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': 'payment-isha',
        'resident_id': 'isha',
        'property_id': propertyId,
        'amount': 800000,
        'reference': 'DEMO120043',
        'recipient': 'demo@upi',
        'payer': 'Isha Menon',
        'paid_on': today,
        'intended_charge': 'rent-isha',
        'status': 'awaiting_admin',
        'note': 'Manager review complete.',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
    ]);
    rows('bookings').add({
      'id': 'booking-nora',
      'resident_id': 'nora',
      'property_id': propertyId,
      'preferred_date': dateInput(
        hostelDay(DateTime.now()).add(const Duration(days: 2)),
      ),
      'status': 'submitted',
      'note': 'Prefer a lower bunk.',
    });
    void record(
      String kind,
      String title,
      String status,
      JsonRow details, {
      String? resident = 'ava',
    }) {
      insert('records', {
        'kind': kind,
        'title': title,
        'status': status,
        'details': details,
        'property_id': propertyId,
        'resident_id': resident,
        'created_by': users['manager'],
        'admin_only': false,
        'version': 1,
      });
    }

    record('content', 'A little greener, together.', 'published', {
      'body':
          'Bring your reusable mug to the courtyard this Sunday. Tea is on us.',
      'category': 'Announcement',
    }, resident: null);
    record('content', 'House rules', 'published', {
      'body': 'Quiet hours begin at 10 pm. Keep shared spaces tidy, and check with your manager before inviting guests.',
      'category': 'Rules',
    }, resident: null);
    record('content', 'How do I submit rent?', 'published', {
      'body': 'Pay the hostel UPI account, then send your transaction reference from Payments. An administrator verifies the bank entry.',
      'category': 'FAQ',
    }, resident: null);
    record('ticket', 'A small leak in the bathroom', 'in_progress', {
      'body': 'The tap near room 101 is dripping.',
      'category': 'Maintenance',
    });
    record('task', 'Common spaces, freshly cleaned', 'completed', {
      'area': 'Ground floor',
      'category': 'Cleaning',
      'due_at': DateTime.now().toUtc().toIso8601String(),
    }, resident: null);
    record('task', 'Evening waste collection', 'scheduled', {
      'area': 'All floors',
      'category': 'Waste disposal',
      'due_at': DateTime.now()
          .toUtc()
          .add(const Duration(hours: 3))
          .toIso8601String(),
    }, resident: null);
    record('maintenance', 'Courtyard light replacement', 'in_progress', {
      'area': 'Courtyard',
      'category': 'Electrical',
    }, resident: null);
    record('fingerprint', 'Fingerprint registration', 'registered', {
      'body': 'Enrollment completed at the office.',
    });
    record('leave', 'Weekend visit home', 'submitted', {
      'departure': DateTime.now()
          .toUtc()
          .add(const Duration(days: 2))
          .toIso8601String(),
      'return': DateTime.now()
          .toUtc()
          .add(const Duration(days: 3))
          .toIso8601String(),
      'reason': 'Visiting family',
    });
    rows('machines').addAll([
      {
        'id': 'washer-1',
        'property_id': propertyId,
        'name': 'Washer 01',
        'active': true,
      },
      {
        'id': 'washer-2',
        'property_id': propertyId,
        'name': 'Washer 02',
        'active': true,
      },
    ]);
    final hostelToday = hostelDay(DateTime.now());
    for (var day = 0; day < 2; day++) {
      for (var hour = 8; hour < 20; hour++) {
        for (var m = 1; m <= 2; m++) {
          final start = hostelToday
              .add(Duration(days: day, hours: hour))
              .subtract(const Duration(hours: 5, minutes: 30));
          final booked = m == 1
              ? [10, 14].contains(hour)
              : [11, 16].contains(hour);
          final blocked = m == 2 && day == 1 && hour == 17;
          final slotId = 'slot-$day-$hour-$m';
          rows('slots').add({
            'id': slotId,
            'property_id': propertyId,
            'machine_id': 'washer-$m',
            'starts_at': start.toIso8601String(),
            'ends_at': start.add(const Duration(hours: 1)).toIso8601String(),
            'blocked': blocked,
            'available': !booked && !blocked,
          });
          if (booked) {
            rows('reservations').add({
              'id': 'demo-reservation-$day-$hour-$m',
              'slot_id': slotId,
              'resident_id': 'isha',
              'property_id': propertyId,
              'local_day': dateInput(hostelToday.add(Duration(days: day))),
              'status':
                  start.add(const Duration(hours: 1)).isAfter(DateTime.now())
                  ? 'reserved'
                  : 'elapsed',
            });
          }
        }
      }
    }
    rows('expenses').add({
      'id': 'expense-1',
      'property_id': propertyId,
      'kind': 'expense',
      'title': 'Cleaning supplies',
      'category': 'Housekeeping',
      'amount': 185000,
      'paid': 0,
      'status': 'submitted',
      'incurred_on': today,
      'payee': 'Local supplier',
      'created_by': 'manager',
    });
    rows('notifications').add({
      'id': 'welcome',
      'user_id': 'ava',
      'title': 'Make yourself at home.',
      'body': 'Your room, rent and everyday requests, all in one place.',
      'read_at': null,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  JsonRow snapshot(String role) {
    final uid = users[role];
    final data = <String, dynamic>{};
    for (final table in [
      'properties',
      'profiles',
      'beds',
      'bookings',
      'stays',
      'charges',
      'payments',
      'adjustments',
      'machines',
      'slots',
      'reservations',
      'expenses',
      'disbursements',
      'notifications',
      'attachments',
      'records',
      'messages',
      'ratings',
      'audit',
      'assignments',
    ]) {
      var values = rows(table).toList();
      if (role == 'resident') {
        if (table == 'profiles') {
          values = values.where((x) => x['id'] == uid).toList();
        } else if ([
          'stays',
          'charges',
          'payments',
          'adjustments',
          'bookings',
          'reservations',
        ].contains(table)) {
          values = values.where((x) => x['resident_id'] == uid).toList();
        } else if ([
          'expenses',
          'disbursements',
          'audit',
          'assignments',
          'ratings',
        ].contains(table)) {
          values = [];
        } else if (table == 'records') {
          values = values
              .where(
                (x) =>
                    x['resident_id'] == uid ||
                    (x['kind'] == 'content' && x['status'] == 'published'),
              )
              .toList();
        } else if (table == 'attachments') {
          values = values.where((x) => x['owner_id'] == uid).toList();
        }
      } else if (role == 'manager') {
        if (table == 'expenses') {
          values = values.where((x) => x['kind'] != 'salary').toList();
        }
        if (table == 'records') {
          values = values
              .where(
                (x) =>
                    (x['kind'] == 'deletion' &&
                        x['resident_id'] == uid &&
                        x['created_by'] == uid) ||
                    (x['admin_only'] != true &&
                        x['kind'] != 'rating' &&
                        x['kind'] != 'deletion'),
              )
              .toList();
        }
        if (table == 'attachments') {
          values = values
              .where((x) => !['identity', 'avatar'].contains(x['purpose']))
              .toList();
        }
        if (table == 'audit') values = [];
      }
      if (table == 'notifications') {
        values = values.where((x) => x['user_id'] == uid).toList();
      }
      data[table] = values;
    }
    if (role != 'resident') {
      data['applications'] = [
        for (final a in rows('applications'))
          if (role == 'admin' ||
              (a['property_id'] == propertyId &&
                  ['approved', 'activated'].contains(a['status'])))
            a,
      ];
      if (role == 'admin') data['listings'] = rows('listings');
    }
    data['profile'] = find('profiles', uid);
    data['task_summaries'] = rows('records')
        .where((r) => r['kind'] == 'task')
        .toList();
    data['storage_bytes'] = media.values.fold(0, (n, b) => n + b.length);
    data['generated_at'] = DateTime.now().toUtc().toIso8601String();
    return Map<String, dynamic>.from(jsonDecode(jsonEncode(data)));
  }

  JsonRow command(String role, String action, JsonRow p) {
    final uid = users[role]!;
    JsonRow? target;
    final kind = p['kind'];
    final instant = DateTime.now().toUtc();
    final now = instant.toIso8601String();
    void checkDay(String key, {String? earliest, String? fallback}) {
      final bounds = boundsFor(key, instant, kind: kind, earliest: earliest);
      if (!bounds.contains(parseDay(p[key] ?? fallback))) {
        throw FormatException(bounds.message);
      }
    }

    void checkTime(String key, JsonRow details, {String? earliest}) {
      final bounds = boundsFor(
        key,
        instant,
        departure: details['departure'],
        earliest: earliest,
      );
      final value = wallTime(details[key]);
      if (value == null ||
          !bounds.contains(minuteOf(value)) ||
          (key == 'actual_at' && value.isAfter(hostelTime(instant)))) {
        throw FormatException(bounds.message);
      }
    }

    void staff() {
      if (role == 'resident') throw Exception('Staff access required.');
    }

    void admin() {
      if (role != 'admin') throw Exception('Administrator approval required.');
    }

    switch (action) {
      case 'profile.update':
        checkDay('birth_date');
        target = find('profiles', uid);
        for (final key in ['phone', 'emergency_phone', 'guardian_phone']) {
          if (phoneError(p[key], required: key != 'guardian_phone') != null) {
            throw Exception('Include a valid country code for $key.');
          }
        }
        if (!profileGenders.containsKey(p['gender'])) {
          throw Exception('Choose a gender option.');
        }
        if (p['avatar_id'] != null &&
            !profileAvatars.containsKey(p['avatar_id'])) {
          throw Exception('Choose an available avatar.');
        }
        if (target['verified_birth_date'] != null &&
            target['verified_birth_date'] != p['birth_date']) {
          throw Exception(
            'Ask an administrator to correct a verified birth date.',
          );
        }
        if (p['profile_photo_id'] != null) {
          final attachment = find('attachments', p['profile_photo_id']);
          if (attachment['owner_id'] != uid ||
              attachment['purpose'] != 'avatar') {
            throw Exception('Profile photo is not yours.');
          }
        }
        if (p['guardian_name'] != target['guardian_name'] ||
            p['guardian_phone'] != target['guardian_phone']) {
          target['guardian_verified'] = false;
        }
        target.addAll({
          for (final key in [
            'full_name',
            'phone',
            'address',
            'birth_date',
            'emergency_contact',
            'emergency_name',
            'emergency_phone',
            'guardian_name',
            'guardian_phone',
            'gender',
            'avatar_id',
            'profile_photo_id',
          ])
            key: p[key],
        });
      case 'profile.verify_guardian':
        staff();
        target = find('profiles', p['id']);
        target['guardian_verified'] = true;
        target['guardian_consent'] = p['note'];
      case 'profile.verify_identity':
        admin();
        target = find('profiles', p['id']);
        if (p['status'] == 'verified') {
          final age = boundsFor('birth_date', instant);
          if (!age.contains(parseDay(target['birth_date']))) {
            throw FormatException(age.message);
          }
          target['verified_birth_date'] = target['birth_date'];
        }
        target['identity_status'] = p['status'];
      case 'profile.rent':
        admin();
        target = find('profiles', p['id']);
        target['monthly_rent'] = p['amount'];
        target['deposit_required'] = p['deposit'];
      case 'profile.access':
        admin();
        target = find('profiles', p['id']);
        if (target['role'] == 'admin') {
          throw Exception('Keep an active administrator.');
        }
        target['status'] = p['status'];
      case 'manager.assign':
        admin();
        target = insert('assignments', {
          'user_id': p['id'],
          'property_id': p['property_id'],
        });
      case 'property.save':
        admin();
        target = p['id'] == null
            ? insert('properties', p)
            : find('properties', p['id']);
        target.addAll(p);
      case 'bed.create':
        admin();
        target = insert('beds', {
          ...p,
          'blocked': false,
          'occupancy': 'available',
        });
      case 'bed.block':
        staff();
        target = find('beds', p['id']);
        if (target['occupancy'] == 'occupied' ||
            target['occupancy'] == 'reserved') {
          throw Exception('Bed is allocated.');
        }
        target['blocked'] = target['blocked'] != true;
        target['occupancy'] = target['blocked'] ? 'maintenance' : 'available';
      case 'booking.request':
        checkDay('preferred_date');
        if (rows('stays').any(
          (s) =>
              s['resident_id'] == uid &&
              ['active', 'reserved'].contains(s['status']),
        )) {
          throw Exception('Ask your manager for a room transfer.');
        }
        target = insert('bookings', {
          ...p,
          'resident_id': uid,
          'property_id': propertyId,
          'status': 'submitted',
        });
      case 'booking.approve':
        staff();
        target = find('bookings', p['id']);
        checkDay('arrival_on', fallback: target['preferred_date']);
        final bed = find('beds', p['bed_id']);
        if (bed['occupancy'] != 'available') {
          throw Exception('This bed is unavailable.');
        }
        target['arrival_on'] = p['arrival_on'] ?? target['preferred_date'];
        bed['occupancy'] = 'reserved';
        target['status'] = 'reserved';
        insert('stays', {
          'booking_id': target['id'],
          'bed_id': bed['id'],
          'resident_id': target['resident_id'],
          'property_id': propertyId,
          'status': 'reserved',
          'expires_at': DateTime.now()
              .toUtc()
              .add(const Duration(hours: 48))
              .toIso8601String(),
        });
      case 'booking.cancel':
      case 'booking.reject':
        target = find('bookings', p['id']);
        target['status'] = action.endsWith('reject') ? 'rejected' : 'cancelled';
        for (final s in rows(
          'stays',
        ).where((s) => s['booking_id'] == target!['id'])) {
          s['status'] = 'cancelled';
          find('beds', s['bed_id'])['occupancy'] = 'available';
        }
      case 'stay.check_in':
        staff();
        target = find('stays', p['id']);
        final person = find('profiles', target['resident_id']);
        if (target['status'] != 'reserved' ||
            DateTime.tryParse(target['expires_at'] ?? '')?.isAfter(instant) !=
                true) {
          throw Exception('A valid reservation is required.');
        }
        if (person['identity_status'] != 'verified') {
          throw Exception('An administrator must verify identity first.');
        }
        final age = boundsFor('birth_date', instant);
        if (!age.contains(parseDay(person['verified_birth_date']))) {
          throw FormatException(age.message);
        }
        target['status'] = 'active';
        target['started_at'] = now;
        find('beds', target['bed_id'])['occupancy'] = 'occupied';
        insert('charges', {
          'resident_id': person['id'],
          'property_id': propertyId,
          'kind': 'rent',
          'label': 'Monthly rent',
          'amount': person['monthly_rent'],
          'balance': person['monthly_rent'],
          'due_on': dateInput(),
        });
      case 'stay.move':
        staff();
        target = find('stays', p['id']);
        final bed = find('beds', p['bed_id']);
        if (bed['occupancy'] != 'available') {
          throw Exception('Bed is unavailable.');
        }
        find('beds', target['bed_id'])['occupancy'] = 'available';
        target['bed_id'] = bed['id'];
        bed['occupancy'] = 'occupied';
      case 'stay.check_out':
        staff();
        target = find('stays', p['id']);
        target['status'] = 'ended';
        target['ended_at'] = now;
        find('beds', target['bed_id'])['occupancy'] = 'available';
      case 'charge.create':
        checkDay('due_on');
        admin();
        if (kind == 'opening_deposit') {
          target = insert('adjustments', {
            ...p,
            'effective_on': p['due_on'],
            'reason': p['label'],
          });
          break;
        }
        target = insert('charges', {
          ...p,
          'balance': p['amount'],
          'property_id': propertyId,
        });
      case 'billing.run':
        admin();
        target = {'id': 'demo-billing'};
      case 'payment.submit':
        checkDay('paid_on');
        final c = find('charges', p['charge_id']);
        if (integer(p['amount']) > integer(c['balance'])) {
          throw Exception('Amount exceeds this charge.');
        }
        if (rows('payments').any((r) => r['reference'] == p['reference'])) {
          throw Exception('Payment reference already exists.');
        }
        target = insert('payments', {
          ...p,
          'resident_id': uid,
          'property_id': c['property_id'],
          'intended_charge': c['id'],
          'status': 'submitted',
        });
      case 'payment.review':
        staff();
        target = find('payments', p['id']);
        target['status'] = p['status'];
        target['note'] = p['note'];
      case 'payment.resubmit':
        target = find('payments', p['id']);
        target.addAll(p);
        target['status'] = 'submitted';
      case 'payment.withdraw':
        target = find('payments', p['id']);
        target['status'] = 'withdrawn';
      case 'payment.decide':
        admin();
        target = find('payments', p['id']);
        if (target['status'] == 'verified') {
          throw Exception('Already verified.');
        }
        if (p['status'] == 'verified') {
          if (p['bank_confirmed'] != true) {
            throw Exception('Confirm the bank transaction first.');
          }
          final c = find('charges', target['intended_charge']);
          if (integer(c['balance']) < integer(target['amount'])) {
            throw Exception('Payment exceeds remaining balance.');
          }
          c['balance'] = integer(c['balance']) - integer(target['amount']);
        }
        target['status'] = p['status'];
        target['note'] = p['note'];
      case 'payment.reverse':
        admin();
        target = find('payments', p['id']);
        if (target['status'] != 'verified') {
          throw Exception('Only verified payments can be reversed.');
        }
        final c = find('charges', target['intended_charge']);
        c['balance'] = integer(c['balance']) + integer(target['amount']);
        target['status'] = 'reversed';
      case 'finance.adjust':
        admin();
        if (kind == 'credit') {
          final c = find('charges', p['id']);
          if (integer(p['amount']) > integer(c['balance'])) {
            throw Exception('Credit exceeds balance.');
          }
          c['balance'] = integer(c['balance']) - integer(p['amount']);
        }
        target = insert('adjustments', {...p, 'reason': p['note']});
      case 'record.create':
        final details = p['details'] as JsonRow? ?? {};
        if (kind == 'leave') {
          checkTime('departure', details);
          checkTime('return', details);
        }
        if (kind == 'guest') checkTime('expected_departure', details);
        if (kind == 'task') checkTime('due_at', details);
        if (kind == 'rating') {
          final score = integer((p['details'] as JsonRow)['score']);
          if (score < 1 || score > 5) {
            throw Exception('Choose a score from 1 to 5.');
          }
        }
        target = insert('records', {
          ...p,
          'resident_id': role == 'resident' || kind == 'deletion'
              ? uid
              : p['resident_id'],
          'property_id': p['property_id'] ?? propertyId,
          'status': kind == 'content'
              ? 'draft'
              : kind == 'task'
              ? 'scheduled'
              : kind == 'guest'
              ? 'checked_in'
              : kind == 'fingerprint'
              ? 'pending'
              : kind == 'feedback'
              ? 'published'
              : 'submitted',
          'admin_only': kind == 'deletion' || p['admin_only'] == true,
          'version': 1,
          'created_by': uid,
        });
      case 'task.repeat':
        staff();
        target = find('records', p['id']);
        target['details'] = {
          ...Map<String, dynamic>.from(target['details']),
          'repeat_days': p['cadence_days'],
        };
      case 'retention.configure':
        throw Exception(
          'Configure client retention in the live administrator workspace.',
        );
      case 'retention.hold':
        throw Exception(
          'Record authorized holds in the live administrator workspace.',
        );
      case 'record.transition':
        target = find('records', p['id']);
        if (target['version'] != p['version']) {
          throw Exception('Refresh this record.');
        }
        final completing =
            target['kind'] == 'task' && p['status'] == 'completed';
        if (completing) {
          checkTime(
            'actual_at',
            p,
            earliest: taskStart(target)?.toUtc().toIso8601String(),
          );
        }
        if (target['kind'] == 'leave' &&
            ['approved', 'departed'].contains(p['status'])) {
          final key = p['status'] == 'approved' ? 'departure' : 'return';
          if (DateTime.tryParse(target['details'][key] ?? '')
                  ?.isAfter(instant) !=
              true) {
            throw const FormatException('The requested leave time has passed.');
          }
        }
        target['status'] = p['status'];
        target['version'] = integer(target['version']) + 1;
        target['updated_at'] = now;
        target['details'] = {
          ...Map<String, dynamic>.from(target['details'] ?? {}),
          'last_note': p['note'],
          'last_action_at': now,
          if (completing) 'actual_at': p['actual_at'],
        };
      case 'record.message':
        target = insert('messages', {
          'record_id': p['id'],
          'author_id': uid,
          'body': p['body'],
        });
      case 'machine.create':
        staff();
        target = insert('machines', {...p, 'active': true});
      case 'laundry.reserve':
        final slot = find('slots', p['id']);
        if (slot['available'] != true ||
            slot['blocked'] == true ||
            !laundryWithinWindow(
              DateTime.parse(slot['starts_at']),
              DateTime.now(),
            )) {
          throw Exception('This slot has been taken.');
        }
        final day = dateInput(hostelDay(DateTime.parse(slot['starts_at'])));
        if (rows('reservations').any(
          (r) =>
              r['resident_id'] == uid &&
              r['local_day'] == day &&
              r['status'] == 'reserved',
        )) {
          throw Exception('You already have a booking that day.');
        }
        slot['available'] = false;
        target = insert('reservations', {
          'resident_id': uid,
          'property_id': propertyId,
          'slot_id': slot['id'],
          'local_day': day,
          'status': 'reserved',
        });
      case 'laundry.cancel':
        target = find('reservations', p['id']);
        final reservedSlot = find('slots', target['slot_id']);
        if (target['status'] != 'reserved' ||
            (role == 'resident' && target['resident_id'] != uid) ||
            !canCancelLaundry(
              reservedSlot,
              instant,
              staff: role != 'resident',
            )) {
          throw Exception(
            'Cancel more than one hour before the start. Contact your hostel office for later changes.',
          );
        }
        target['status'] = 'cancelled';
        find('slots', target['slot_id'])['available'] = true;
      case 'laundry.block':
        staff();
        target = find('slots', p['id']);
        if (!canCancelLaundry(target, instant, staff: true)) {
          throw const FormatException('This slot has started.');
        }
        for (final reservation in rows('reservations').where(
          (r) => r['slot_id'] == target!['id'] && r['status'] == 'reserved',
        )) {
          reservation['status'] = 'cancelled';
        }
        target['blocked'] = target['blocked'] != true;
        target['available'] = target['blocked'] != true;
      case 'expense.create':
        checkDay('incurred_on');
        staff();
        if (kind == 'salary') admin();
        target = insert('expenses', {
          ...p,
          'paid': 0,
          'status': 'submitted',
          'created_by': uid,
        });
      case 'expense.decide':
        admin();
        target = find('expenses', p['id']);
        target['status'] = p['status'];
      case 'expense.pay':
        staff();
        checkDay('paid_on', earliest: find('expenses', p['id'])['incurred_on']);
        target = insert('disbursements', {
          ...p,
          'id': id(),
          'expense_id': p['id'],
          'status': 'submitted',
        });
      case 'expense.verify_payment':
        admin();
        target = find('disbursements', p['id']);
        target['status'] = p['status'];
        final e = find('expenses', target['expense_id']);
        e['paid'] = rows('disbursements')
            .where(
              (d) => d['expense_id'] == e['id'] && d['status'] == 'verified',
            )
            .fold(0, (n, d) => n + integer(d['amount']));
      case 'notification.read':
        target = find('notifications', p['id']);
        target['read_at'] = now;
      case 'device.register':
      case 'device.remove':
        target = {'id': uid};
      default:
        throw Exception('Unsupported action: $action');
    }
    insert('audit', {
      'actor_id': uid,
      'action': action,
      'record_id': target['id'],
      'details': {'note': p['note']},
    });
    return {'id': target['id'], 'ok': true};
  }

  List<JsonRow> catalogue() => [
    for (final l in rows('listings'))
      if (l['published'] == true)
        {
          ...l,
          'name': find('properties', l['property_id'])['name'],
          'locality': find('properties', l['property_id'])['locality'],
          'available': rows('beds')
              .where(
                (b) =>
                    b['property_id'] == l['property_id'] &&
                    b['occupancy'] == 'available',
              )
              .length,
        },
  ];

  JsonRow admission(String op, JsonRow p, String role) {
    if (op == 'respond') {
      throw Exception('Application codes require a real email invitation.');
    }
    if (op == 'apply' || op == 'refer') {
      final bounds = boundsFor('preferred_date', DateTime.now());
      if (!bounds.contains(parseDay(p['preferred_date']))) {
        throw FormatException(bounds.message);
      }
      if (rows('applications')
          .any((a) => a['email'] == p['email'] && a['status'] != 'rejected')) {
        throw Exception('An application already exists.');
      }
      final free = rows('beds').any(
        (b) =>
            b['property_id'] == p['property_id'] &&
            b['occupancy'] == 'available',
      );
      return insert('applications', {
        ...p,
        'id': p['request_id'],
        'status': free ? 'pending' : 'waiting',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
    if (role != 'admin') throw Exception('Administrator required.');
    if (op == 'listing') {
      rows('listings').removeWhere((l) => l['property_id'] == p['property_id']);
      return insert('listings', p);
    }
    final a = find('applications', p['id']);
    if (op == 'simulate' && a['status'] == 'approved') {
      final person = insert('profiles', {
        'role': 'resident',
        'property_id': a['property_id'],
        'full_name': a['full_name'],
        'email': a['email'],
        'phone': a['phone'],
        'status': 'active',
        'identity_status': 'pending',
      });
      final tomorrow = nextMoveIn();
      final booking = insert('bookings', {
        'resident_id': person['id'],
        'property_id': a['property_id'],
        'preferred_date':
            (a['preferred_date'] as String).compareTo(tomorrow) < 0
            ? tomorrow
            : a['preferred_date'],
        'note': a['note'],
        'status': 'submitted',
      });
      a.addAll({
        'status': 'activated',
        'account_id': person['id'],
        'booking_id': booking['id'],
      });
      return a;
    }
    if (op != 'resend') a['status'] = op == 'approve' ? 'approved' : 'rejected';
    return a;
  }

  void invite(JsonRow p) {
    insert('profiles', {
      'full_name': p['full_name'],
      'email': p['email'],
      'role': p['role'],
      'property_id': p['property_id'],
      'status': 'active',
      'identity_status': 'pending',
    });
  }

  String upload(String role, String purpose, String parent, Uint8List bytes) {
    final a = insert('attachments', {
      'owner_id': users[role],
      'parent_id': parent,
      'purpose': purpose,
      'status': 'complete',
    });
    media[a['id']] = bytes;
    return a['id'] as String;
  }

  List<JsonRow> report(String role, String? property, String from, String to) {
    // Dates here are canonical YYYY-MM-DD values, as in the report RPC.
    bool inRange(String day) =>
        day.compareTo(from) >= 0 && day.compareTo(to) <= 0;
    bool timestampInRange(String? value) {
      final wall = wallTime(value);
      return wall != null && inRange(dateInput(wall));
    }

    return rows('properties')
        .where((p) => property == null || p['id'] == property)
        .map((p) {
          final pid = p['id'];
          final tasks = rows('records')
              .where((r) => r['property_id'] == pid && r['kind'] == 'task');
          int paid(String kind) {
            final expenses = rows('expenses')
                .where((e) => e['property_id'] == pid && e['kind'] == kind)
                .map((e) => e['id'])
                .toSet();
            return rows('disbursements')
                .where(
                  (d) =>
                      expenses.contains(d['expense_id']) &&
                      d['status'] == 'verified' &&
                      inRange(d['paid_on']),
                )
                .fold<int>(0, (n, d) => n + integer(d['amount']));
          }

          return <String, dynamic>{
            'property_id': pid,
            'property': p['name'],
            'serviceable_beds': rows('beds')
                .where((b) => b['property_id'] == pid && b['blocked'] != true)
                .length,
            'occupied': rows('beds')
                .where(
                  (b) =>
                      b['property_id'] == pid && b['occupancy'] == 'occupied',
                )
                .length,
            'reserved': rows('beds')
                .where(
                  (b) =>
                      b['property_id'] == pid && b['occupancy'] == 'reserved',
                )
                .length,
            'billed': rows('charges')
                .where(
                  (c) =>
                      c['property_id'] == pid &&
                      c['kind'] == 'rent' &&
                      inRange(c['due_on']),
                )
                .fold(0, (n, c) => n + integer(c['amount'])),
            'outstanding': rows('charges')
                .where(
                  (c) =>
                      c['property_id'] == pid &&
                      (c['due_on'] as String).compareTo(to) <= 0,
                )
                .fold(0, (n, c) => n + integer(c['balance'])),
            'rent_collected': rows('payments')
                .where(
                  (c) =>
                      c['property_id'] == pid &&
                      c['status'] == 'verified' &&
                      inRange(c['paid_on']),
                )
                .fold(0, (n, c) => n + integer(c['amount'])),
            'deposit_held': pid == propertyId ? 1000000 : 0,
            'expenses_paid': paid('expense'),
            'salaries_paid': role == 'admin' ? paid('salary') : null,
            'tasks_due': tasks
                .where((r) => timestampInRange(r['details']['due_at']))
                .length,
            'tasks_completed': tasks
                .where(
                  (r) =>
                      r['status'] == 'completed' &&
                      timestampInRange(r['updated_at'] ?? r['created_at']),
                )
                .length,
            'open_complaints': 1,
            'open_maintenance': 1,
          };
        })
        .toList();
  }
}
