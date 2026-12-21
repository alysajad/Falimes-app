import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/falimees_theme.dart';
import 'discovery.dart';
import 'forms.dart';

Future<void> editListing(
  BuildContext context,
  FalimeesStore store,
  JsonRow house,
) async {
  final existing = store.snapshot!
      .rows('listings')
      .where((l) => l['property_id'] == house['id'])
      .firstOrNull;
  await showCommandForm(
    context,
    store,
    title: "List ${house['name']}",
    action: 'listing',
    description: 'Only add public property photos. Keep personal photos and documents private. Enter amounts in rupees. Leave the deposit blank for zero.',
    initial: {
      'property_id': house['id'],
      'accepting': true,
      ...?existing,
      if (existing != null)
        'rent': (integer(existing['rent']) / 100).toStringAsFixed(2),
      if (existing != null)
        'deposit': integer(existing['deposit']) == 0
            ? ''
            : (integer(existing['deposit']) / 100).toStringAsFixed(2),
    },
    fields: const [
      FormFieldSpec('description', 'Description', type: 'multiline'),
      FormFieldSpec('rent', 'Starting monthly rent', type: 'money'),
      FormFieldSpec('deposit', 'Deposit', type: 'money', required: false),
      FormFieldSpec('rooms', 'Room types, comma separated'),
      FormFieldSpec('amenities', 'Amenities', type: 'multiline'),
      FormFieldSpec('rules', 'House rules', type: 'multiline'),
      FormFieldSpec(
        'photos',
        'Photo URLs, one per line',
        type: 'multiline',
        required: false,
      ),
      FormFieldSpec('map_url', 'Map URL', required: false),
      FormFieldSpec('accepting', 'Accept applications', type: 'bool'),
      FormFieldSpec('published', 'Show in public search', type: 'bool'),
    ],
    submit: (p) => store.admission('listing', p),
  );
}

class Admissions extends StatefulWidget {
  const Admissions({
    super.key,
    required this.store,
    required this.property,
    required this.onBookings,
  });
  final FalimeesStore store;
  final String? property;
  final VoidCallback onBookings;
  @override
  State<Admissions> createState() => _AdmissionsState();
}

class _AdmissionsState extends State<Admissions> {
  String group = 'All', search = '';
  Future<void> decide(JsonRow a, String op) async {
    final title = switch (op) {
      'approve' => 'Approve access',
      'resend' => 'Resend email',
      _ => 'Reject application',
    };
    await showCommandForm(
      context,
      widget.store,
      title: title,
      action: op,
      description:
          "${a['full_name']} · ${a['email']}\n${widget.store.snapshot!.property(a['property_id'])}\n\n${widget.store.demo
              ? 'Demo only. No email will be sent.'
              : op == 'approve'
              ? 'The manager will see the contact immediately. Setting a password will create the bed request.'
              : op == 'reject'
              ? 'The applicant will receive the reason by email. Any hold will be released.'
              : 'The current update will be queued for delivery.'}",
      fields: op == 'reject'
          ? const [
              FormFieldSpec(
                'reason',
                'Reason for the applicant',
                type: 'multiline',
              ),
            ]
          : const [],
      button: title,
      submit: (p) => widget.store.admission(op, {
        'id': a['id'],
        'property_id': a['property_id'],
        ...p,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store, data = store.snapshot!;
    final all = data
        .rows('applications')
        .where(
          (a) => widget.property == null || a['property_id'] == widget.property,
        );
    bool inGroup(JsonRow a, String name) => switch (name) {
      'Pending' => a['status'] == 'pending',
      'Waiting list' => ['waiting', 'offered'].contains(a['status']),
      'Approved' => a['status'] == 'approved',
      'Activated' => a['status'] == 'activated',
      _ => true,
    };
    final visible = all.where(
      (a) =>
          inGroup(a, group) &&
          "${a['full_name']} ${a['phone']} ${a['email']} ${a['id']}"
              .toLowerCase()
              .contains(search),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Applications', style: Theme.of(context).textTheme.headlineMedium),
        Text(
          store.admin ? 'Review applications and monitor waiting-list offers.' : 'Approved contacts appear here. Reserve beds in Bookings after activation.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => applyForHostel(
                context,
                store,
                null,
                propertyId: widget.property,
              ),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Refer resident'),
            ),
            OutlinedButton(
              onPressed: widget.onBookings,
              child: const Text('Bookings'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Name, contact or reference',
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          children: [
            for (final name in [
              'All',
              if (store.admin) ...['Pending', 'Waiting list'],
              'Approved',
              'Activated',
            ])
              ChoiceChip(
                label: Text(
                  '$name · ${all.where((a) => inGroup(a, name)).length}',
                ),
                selected: group == name,
                onSelected: (_) => setState(() => group = name),
              ),
          ],
        ),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Text('No applications here yet.'),
          ),
        for (final a in visible)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a['full_name'],
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(data.property(a['property_id'])),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StatusBadge(a['status']),
                      if (a['position'] != null)
                        Text("Queue #${a['position']}"),
                      if (a['delivery'] != null) Text("Email ${a['delivery']}"),
                    ],
                  ),
                  if (a['deadline'] != null)
                    Text("Until ${dateLabel(a['deadline'], time: true)}"),
                  const SizedBox(height: 8),
                  SelectableText("${a['email']}\n${a['phone']}"),
                  Text("Requested move-in · ${dateLabel(a['preferred_date'])}"),
                  if ((a['room_type'] ?? '') != '') Text(a['room_type']),
                  if ((a['note'] ?? '') != '') Text(a['note']),
                  if ((a['reason'] ?? '') != '') Text(a['reason']),
                  if (a['booking_status'] != null)
                    Text("Bed request · ${label(a['booking_status'])}"),
                  if (a['held_bed'] != null)
                    Text(
                      "Held room · ${data.find('beds', a['held_bed'])?['room']}",
                    ),
                  SelectableText(
                    a['id'],
                    style: const TextStyle(fontSize: 12, color: Palette.muted),
                  ),
                  if (store.admin)
                    Wrap(
                      spacing: 10,
                      children: [
                        if (a['status'] == 'pending')
                          FilledButton(
                            onPressed: () => decide(a, 'approve'),
                            child: const Text('Approve access'),
                          ),
                        if (['approved', 'pending'].contains(a['status']))
                          OutlinedButton(
                            onPressed: () => decide(a, 'reject'),
                            child: const Text('Reject'),
                          ),
                        if (store.demo && a['status'] == 'approved')
                          TextButton(
                            onPressed: () =>
                                store.admission('simulate', {'id': a['id']}),
                            child: const Text('Simulate activation'),
                          ),
                        if (!store.demo &&
                            (a['status'] == 'approved' ||
                                a['delivery'] == 'failed'))
                          TextButton(
                            onPressed: () => decide(a, 'resend'),
                            child: const Text('Resend email'),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
