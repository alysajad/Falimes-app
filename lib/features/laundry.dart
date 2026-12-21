import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/calendar.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../theme/falimees_theme.dart';
import 'forms.dart';

/// One washer and one day at a time; occupancy never exposes another resident.
class LaundryBooking extends StatefulWidget {
  const LaundryBooking({super.key, required this.store, this.propertyId});
  final FalimeesStore store;
  final String? propertyId;
  @override
  State<LaundryBooking> createState() => _LaundryBookingState();
}

class _LaundryBookingState extends State<LaundryBooking> {
  int dayOffset = 0;
  late int half = hostelTime(DateTime.now()).hour < 12 ? 0 : 1;
  String? machineId, selectedId;
  late final Timer clock;

  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    clock.cancel();
    super.dispose();
  }

  String time(JsonRow slot) =>
      DateFormat('h:mm a')
          .format(hostelTime(DateTime.parse(slot['starts_at'])));
  String range(JsonRow slot) =>
      '${time(slot)} – ${DateFormat('h:mm a').format(hostelTime(DateTime.parse(slot['ends_at'])))} IST';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final data = widget.store.snapshot!;
      final staff = widget.store.staff;
      final now = DateTime.now();
      final today = hostelDay(now);
      final day = today.add(Duration(days: dayOffset));
      final machines = data
          .rows('machines')
          .where(
            (m) =>
                m['active'] != false &&
                (widget.propertyId == null ||
                    m['property_id'] == widget.propertyId),
          )
          .toList();
      if (machines.isEmpty) {
        return const SurfaceCard(
          child: Text(
            'No washers are available yet. Your hostel manager can add one.',
          ),
        );
      }
      final machine =
          machines.where((m) => m['id'] == machineId).firstOrNull ??
          machines.first;
      final allSlots = data.rows('slots');
      final slots =
          allSlots
              .where(
                (s) =>
                    s['machine_id'] == machine['id'] &&
                    hostelDay(DateTime.parse(s['starts_at'])) == day,
              )
              .toList()
            ..sort(
              (a, b) => '${a['starts_at']}'.compareTo('${b['starts_at']}'),
            );
      final reservations = data
          .rows('reservations')
          .where((r) => r['status'] == 'reserved')
          .toList();
      JsonRow? reservationFor(JsonRow slot) =>
          reservations.where((r) => r['slot_id'] == slot['id']).firstOrNull;
      String state(JsonRow slot) {
        if (!DateTime.parse(slot['starts_at']).isAfter(now)) return 'Past';
        if (reservationFor(slot)?['resident_id'] == data.profile['id']) {
          return 'Yours';
        }
        if (slot['blocked'] == true) return 'Maintenance';
        return slot['available'] == true ? 'Available' : 'Booked';
      }

      final ownBookings = reservations
          .where((r) => r['resident_id'] == data.profile['id'])
          .toList();
      final alreadyBooked = ownBookings.any(
        (r) => r['local_day'] == dateInput(day),
      );
      final visibleSlots = slots
          .where(
            (s) =>
                hostelTime(DateTime.parse(s['starts_at'])).hour ~/ 12 == half,
          )
          .toList();
      final selected = visibleSlots
          .where((s) => s['id'] == selectedId)
          .firstOrNull;
      final available = slots.where((s) => state(s) == 'Available').length;
      final dayName = dayOffset == 0 ? 'today' : 'tomorrow';
      final status = selected == null ? null : state(selected);
      final selectedReservation = selected == null
          ? null
          : reservationFor(selected);

      Widget selection({bool compact = false}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact) ...[
            Eyebrow(selected == null ? 'Choose an hour' : status!),
            const SizedBox(height: 8),
            Text(
              selected == null ? 'Tap the clock' : range(selected),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              selected == null
                  ? '$available free ${available == 1 ? 'hour' : 'hours'} $dayName'
                  : switch (status) {
                      'Booked' =>
                        staff && selectedReservation != null
                            ? 'Booked by ${data.person(selectedReservation['resident_id'])}.'
                            : 'This hour is already booked.',
                      'Yours' => 'This is your booking.',
                      'Maintenance' =>
                        'The washer is unavailable for this hour.',
                      'Past' => 'This hour has already started.',
                      _ => '${machine['name']} · ${dateLabel(dateInput(day))}',
                    },
              style: const TextStyle(color: Palette.muted),
            ),
          ],
          SizedBox(height: compact ? 0 : 20),
          if (compact && available == 0 && dayOffset == 0 && !alreadyBooked)
            FilledButton(
              onPressed: () => setState(() {
                dayOffset = 1;
                half = 0;
                selectedId = null;
              }),
              child: const Text('Check tomorrow →'),
            )
          else
            FilledButton.icon(
              icon: Icon(staff ? Icons.build_outlined : Icons.check),
              label: Text(
                staff
                    ? (selected?['blocked'] == true
                          ? 'Unblock hour'
                          : 'Block hour')
                    : alreadyBooked
                    ? 'Already booked $dayName'
                    : compact && selected != null && status != 'Available'
                    ? 'Choose another hour'
                    : 'Book this hour',
              ),
              onPressed:
                  selected == null ||
                      status == 'Past' ||
                      (!staff && (status != 'Available' || alreadyBooked))
                  ? null
                  : () async {
                      await confirmCommand(
                        context,
                        widget.store,
                        staff
                            ? (selected['blocked'] == true
                                  ? 'Unblock hour'
                                  : 'Block hour')
                            : 'Confirm booking',
                        staff ? 'laundry.block' : 'laundry.reserve',
                        {'id': selected['id']},
                        description:
                            '${machine['name']} · ${dateLabel(dateInput(day))} · ${range(selected)}',
                        reason: staff,
                      );
                      if (mounted) await widget.store.refresh();
                    },
            ),
          if (!compact && available == 0 && dayOffset == 0)
            TextButton(
              onPressed: () => setState(() {
                dayOffset = 1;
                half = 0;
                selectedId = null;
              }),
              child: const Text('Check tomorrow →'),
            ),
        ],
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Today')),
                    ButtonSegment(value: 1, label: Text('Tomorrow')),
                  ],
                  selected: {dayOffset},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() {
                    dayOffset = v.first;
                    selectedId = null;
                    half =
                        dayOffset == 0 && hostelTime(DateTime.now()).hour >= 12
                        ? 1
                        : 0;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            key: ValueKey(machine['id']),
            initialValue: machine['id'],
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Washer',
              prefixIcon: Icon(Icons.local_laundry_service_outlined),
            ),
            items: [
              for (final m in machines)
                DropdownMenuItem(
                  value: m['id'] as String,
                  child: Text(
                    staff
                        ? '${m['name']} · ${data.property(m['property_id'])}'
                        : m['name'],
                  ),
                ),
            ],
            onChanged: (v) => setState(() {
              machineId = v;
              selectedId = null;
            }),
          ),
          const SizedBox(height: 16),
          SurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Eyebrow(dateLabel(dateInput(day)))),
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 0, label: Text('AM')),
                        ButtonSegment(value: 1, label: Text('PM')),
                      ],
                      selected: {half},
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                      ),
                      onSelectionChanged: (v) => setState(() {
                        half = v.first;
                        selectedId = null;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, c) {
                    final dial = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: math.min(
                            c.maxWidth,
                            c.maxWidth >= 600 ? 280.0 : 248.0,
                          ),
                          child: LaundryClock(
                            slots: visibleSlots,
                            selectedId: selected?['id'],
                            state: state,
                            onSelect: (s) =>
                                setState(() => selectedId = s['id']),
                            half: half,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 14,
                          runSpacing: 8,
                          children: [
                            _ClockLegend('Available', Palette.forest),
                            _ClockLegend('Booked', Palette.muted),
                            _ClockLegend('Yours', Palette.deepGreen),
                          ],
                        ),
                      ],
                    );
                    if (c.maxWidth >= 600) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(width: 300, child: dial),
                          const SizedBox(width: 28),
                          Expanded(child: selection()),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        dial,
                        const Divider(height: 24),
                        selection(compact: true),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          if (slots.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'No hours are scheduled for this day. Choose another washer or contact your hostel office.',
              ),
            ),
          if (ownBookings.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Eyebrow('Your booking'),
            for (final r in ownBookings)
              Builder(
                builder: (context) {
                  final s = allSlots
                      .where((s) => s['id'] == r['slot_id'])
                      .firstOrNull;
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.local_laundry_service_outlined,
                            color: Palette.forest,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              s == null
                                  ? 'Reservation · ${dateLabel(r['local_day'])}'
                                  : '${data.find('machines', s['machine_id'])?['name']}\n${dateLabel(s['starts_at'], time: true)}',
                            ),
                          ),
                          TextButton(
                            onPressed: !canCancelLaundry(s, now)
                                ? null
                                : () => confirmCommand(
                                    context,
                                    widget.store,
                                    'Cancel booking',
                                    'laundry.cancel',
                                    {'id': r['id']},
                                    description: 'Cancel more than one hour before the start. For later changes, contact your hostel office.',
                                  ),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
          const SizedBox(height: 16),
          const Text(
            'One booking a day. Cancel more than 1 hour before the start.',
            style: TextStyle(color: Palette.muted, fontSize: 12),
          ),
        ],
      );
    },
  );
}

class _ClockLegend extends StatelessWidget {
  const _ClockLegend(this.label, this.color);
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 11, color: Palette.muted)),
    ],
  );
}

class LaundryClock extends StatelessWidget {
  const LaundryClock({
    super.key,
    required this.slots,
    required this.selectedId,
    required this.state,
    required this.onSelect,
    required this.half,
  });
  final List<JsonRow> slots;
  final String? selectedId;
  final String Function(JsonRow) state;
  final ValueChanged<JsonRow> onSelect;
  final int half;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final size = math.min(c.maxWidth, 280.0);
      final byHour = {
        for (final s in slots)
          hostelTime(DateTime.parse(s['starts_at'])).hour % 12: s,
      };
      final selected = slots.where((s) => s['id'] == selectedId).firstOrNull;
      return Center(
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ClockFace(
                    selected == null
                        ? null
                        : hostelTime(DateTime.parse(selected['starts_at']))
                                  .hour %
                              12,
                  ),
                ),
              ),
              for (var i = 0; i < 12; i++)
                Positioned(
                  left: size / 2 + math.sin(i * math.pi / 6) * size * .405 - 22,
                  top: size / 2 - math.cos(i * math.pi / 6) * size * .405 - 22,
                  width: 44,
                  height: 44,
                  child: byHour[i] == null
                      ? Center(
                          child: Text(
                            '${i == 0 ? 12 : i}',
                            style: const TextStyle(
                              color: Palette.line,
                              fontSize: 17,
                            ),
                          ),
                        )
                      : Builder(
                          builder: (context) {
                            final s = byHour[i]!;
                            final status = state(s);
                            final chosen = s['id'] == selectedId;
                            final color = status == 'Yours'
                                ? Palette.deepGreen
                                : status == 'Available'
                                ? Palette.forest
                                : Palette.muted;
                            return Semantics(
                              button: true,
                              selected: chosen,
                              label:
                                  '${i == 0 ? 12 : i}:00 ${half == 0 ? 'AM' : 'PM'}, $status',
                              excludeSemantics: true,
                              child: TextButton(
                                onPressed: () => onSelect(s),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(44, 44),
                                  backgroundColor: chosen
                                      ? Palette.forest
                                      : status == 'Yours'
                                      ? Palette.limeTint
                                      : status == 'Available'
                                      ? const Color(0xFFE7EFE5)
                                      : Palette.background,
                                  foregroundColor: chosen
                                      ? Palette.surface
                                      : color,
                                  shape: const CircleBorder(),
                                  side: chosen || status == 'Yours'
                                      ? BorderSide(color: color, width: 1.5)
                                      : BorderSide.none,
                                ),
                                child: Text(
                                  '${i == 0 ? 12 : i}',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    decoration:
                                        status == 'Past' ||
                                            status == 'Maintenance'
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              Center(
                child: Container(
                  width: size * .43,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  color: Palette.surface,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selected == null
                            ? '60'
                            : DateFormat('h:mm').format(
                                hostelTime(
                                  DateTime.parse(selected['starts_at']),
                                ),
                              ),
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(fontSize: 38),
                      ),
                      Text(
                        selected == null
                            ? 'MINUTES'
                            : state(selected) != 'Available'
                            ? state(selected).toUpperCase()
                            : half == 0
                            ? 'AM'
                            : 'PM',
                        style: const TextStyle(
                          fontSize: 10,
                          letterSpacing: 2,
                          color: Palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ClockFace extends CustomPainter {
  const _ClockFace(this.hour);
  final int? hour;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * .31;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Palette.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30;
      final outer = radius;
      final inner = radius - (i % 5 == 0 ? 7 : 3);
      canvas.drawLine(
        center + Offset(math.sin(a) * inner, -math.cos(a) * inner),
        center + Offset(math.sin(a) * outer, -math.cos(a) * outer),
        Paint()
          ..color = Palette.line
          ..strokeWidth = i % 5 == 0 ? 1.5 : 1,
      );
    }
    if (hour != null) {
      final a = hour! * math.pi / 6;
      canvas.drawLine(
        center,
        center + Offset(math.sin(a) * radius * .9, -math.cos(a) * radius * .9),
        Paint()
          ..color = Palette.forest
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ClockFace oldDelegate) =>
      hour != oldDelegate.hour;
}
