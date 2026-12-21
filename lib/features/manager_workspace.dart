import 'package:flutter/material.dart';

import '../data/models.dart';
import '../shared/service_artwork.dart';
import '../theme/falimees_theme.dart';

/// Compact, readable rows shared by the manager's work queues.
class ManagerRow extends StatelessWidget {
  const ManagerRow({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle = '',
    this.status,
    this.artwork,
    this.icon,
    this.value,
  });
  final String title, subtitle;
  final String? status, artwork, value;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        child: Row(
          children: [
            if (artwork != null || icon != null) ...[
              SizedBox.square(
                dimension: 44,
                child: artwork != null
                    ? ServiceArtwork(
                        id: artwork!,
                        cacheWidth: 160,
                        enhanceContrast: true,
                      )
                    : Icon(icon, size: 25, color: Palette.deepGreen),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Palette.muted,
                      ),
                    ),
                  ],
                  if (status != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      label(status!),
                      style: const TextStyle(
                        fontSize: 11,
                        color: Palette.deepGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 8),
              Text(
                value!,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: Palette.muted,
            ),
          ],
        ),
      ),
    ),
  );
}

class ManagerSection extends StatelessWidget {
  const ManagerSection({
    super.key,
    required this.title,
    required this.children,
    this.onSeeAll,
    this.surface = false,
  });
  final String title;
  final List<Widget> children;
  final VoidCallback? onSeeAll;
  final bool surface;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: const Text('See all')),
        ],
      ),
      const SizedBox(height: 4),
      Container(
        padding: surface
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 2)
            : EdgeInsets.zero,
        decoration: surface
            ? BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              )
            : null,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: Palette.line),
              children[i],
            ],
          ],
        ),
      ),
    ],
  );
}

class ManagerHome extends StatelessWidget {
  const ManagerHome({
    super.key,
    required this.name,
    required this.propertyName,
    required this.beds,
    required this.payments,
    required this.tasks,
    required this.paymentCount,
    required this.requestCount,
    required this.arrivalCount,
    required this.person,
    required this.onGo,
    required this.onOpen,
  });
  final String name, propertyName;
  final List<JsonRow> beds, payments, tasks;
  final int paymentCount, requestCount, arrivalCount;
  final String Function(dynamic) person;
  final ValueChanged<String> onGo;
  final void Function(String, JsonRow) onOpen;

  @override
  Widget build(BuildContext context) {
    final occupied = beds.where((b) => b['occupancy'] == 'occupied').length;
    final available = beds.where((b) => b['occupancy'] == 'available').length;
    final work = tasks
        .where(
          (r) => !['completed', 'cancelled', 'closed'].contains(r['status']),
        )
        .take(3)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Hey, ', style: TextStyle(fontSize: 16)),
              TextSpan(text: '${name.split(' ').first}!'),
            ],
          ),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Let’s keep the house running smoothly.',
          style: TextStyle(fontSize: 13, color: Palette.muted),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your property',
                          style: TextStyle(fontSize: 11, color: Palette.muted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          propertyName,
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF202020),
                          ),
                        ),
                        TextButton(
                          onPressed: () => onGo('Properties'),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            alignment: Alignment.centerLeft,
                          ),
                          child: const Text(
                            'View rooms  ›',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ExcludeSemantics(
                    child: Image.asset(
                      'assets/illustrations/green-hostel.png',
                      width: 108,
                      height: 108,
                      cacheWidth: 360,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '$occupied of ${beds.length} beds occupied',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: beds.isEmpty ? 0 : occupied / beds.length,
                  minHeight: 7,
                  backgroundColor: Palette.mint,
                  color: Palette.green,
                  semanticsLabel: '$occupied of ${beds.length} beds occupied',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$available available',
                style: const TextStyle(fontSize: 12, color: Palette.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ManagerSection(
          title: 'Needs attention',
          surface: true,
          children: [
            ManagerRow(
              title: 'Payment reviews',
              subtitle: 'Review & forward to admin',
              artwork: 'due',
              value: '$paymentCount',
              onTap: () => onGo('Finance'),
            ),
            ManagerRow(
              title: 'Open requests',
              artwork: 'requests',
              value: '$requestCount',
              onTap: () => onGo('ticket'),
            ),
            ManagerRow(
              title: 'New arrivals',
              artwork: 'guest',
              value: '$arrivalCount',
              onTap: () => onGo('Bookings'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ManagerSection(
          title: 'House tasks',
          onSeeAll: () => onGo('task'),
          surface: true,
          children: [
            if (work.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'All caught up. No open house tasks.',
                  style: TextStyle(color: Palette.muted, fontSize: 13),
                ),
              ),
            for (final task in work)
              ManagerRow(
                title: task['title'],
                subtitle: dateLabel(task['details']?['due_at'], time: true),
                status: task['status'],
                onTap: () => onOpen('records', task),
              ),
          ],
        ),
        if (payments.isNotEmpty) ...[
          const SizedBox(height: 16),
          ManagerSection(
            title: 'Latest submissions',
            onSeeAll: () => onGo('Finance'),
            surface: true,
            children: [
              for (final payment in payments.take(3))
                ManagerRow(
                  title: person(payment['resident_id']),
                  subtitle: money(payment['amount']),
                  status: payment['status'],
                  onTap: () => onOpen('payments', payment),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class ManagerOperations extends StatelessWidget {
  const ManagerOperations({super.key, required this.onGo, this.admin = false});
  final bool admin;
  final ValueChanged<String> onGo;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Daily operations',
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 16),
      for (final group in const [
        (
          'House care',
          [
            (
              'task',
              'Cleaning & waste',
              'rating',
              Icons.cleaning_services_outlined,
            ),
            ('maintenance', 'Maintenance', '', Icons.handyman_outlined),
            (
              'laundry',
              'Laundry',
              'laundry',
              Icons.local_laundry_service_outlined,
            ),
          ],
        ),
        (
          'Resident requests',
          [
            (
              'ticket',
              'Complaints & support',
              'ticket',
              Icons.chat_bubble_outline,
            ),
            ('leave', 'Leave requests', 'leave', Icons.door_back_door_outlined),
            ('guest', 'Guest visits', 'guest', Icons.people_outline),
            ('transfer', 'Transfer requests', 'transfer', Icons.swap_horiz),
            (
              'fingerprint',
              'Fingerprint status',
              'fingerprint',
              Icons.fingerprint,
            ),
          ],
        ),
        (
          'Community',
          [
            ('content', 'Rules & notices', 'content', Icons.menu_book_outlined),
            ('rating', 'Resident feedback', 'rating', Icons.star_outline),
          ],
        ),
      ]) ...[
        ManagerSection(
          title: group.$1,
          children: [
            for (final entry in group.$2)
              ManagerRow(
                title: entry.$2,
                artwork: entry.$3.isEmpty ? null : entry.$3,
                icon: entry.$4,
                onTap: () => onGo(entry.$1),
              ),
          ],
        ),
        const SizedBox(height: 20),
      ],
      if (admin)
        ManagerSection(
          title: 'Administration',
          children: [
            ManagerRow(
              title: 'Account requests',
              icon: Icons.person_remove_outlined,
              onTap: () => onGo('deletion'),
            ),
            ManagerRow(
              title: 'Reviewed feedback',
              icon: Icons.rate_review_outlined,
              onTap: () => onGo('feedback'),
            ),
          ],
        ),
    ],
  );
}

class ManagerMore extends StatelessWidget {
  const ManagerMore({super.key, required this.onGo, this.admin = false});
  final bool admin;
  final ValueChanged<String> onGo;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        admin ? 'Manage Falimees' : 'Manage your house',
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 14),
      ManagerSection(
        title: 'Property & accounts',
        children: [
          if (!admin)
            ManagerRow(
              title: 'Finance',
              subtitle: 'Payments, charges & expenses',
              artwork: 'due',
              onTap: () => onGo('Finance'),
            ),
          ManagerRow(
            title: 'Applications',
            subtitle: admin
                ? 'Review & waiting list'
                : 'Approved contacts & referrals',
            icon: Icons.assignment_ind_outlined,
            onTap: () => onGo('Applications'),
          ),
          ManagerRow(
            title: 'Bookings',
            subtitle: 'Arrivals & bed allocations',
            artwork: 'guest',
            onTap: () => onGo('Bookings'),
          ),
          ManagerRow(
            title: 'Properties',
            subtitle: 'Rooms & beds',
            icon: Icons.other_houses_outlined,
            onTap: () => onGo('Properties'),
          ),
          ManagerRow(
            title: 'Reports',
            subtitle: 'Collections & house activity',
            artwork: 'requests',
            onTap: () => onGo('Reports'),
          ),
        ],
      ),
      const SizedBox(height: 20),
      if (admin)
        ManagerRow(
          title: 'Operations',
          subtitle: 'House care, requests & community',
          artwork: 'rating',
          onTap: () => onGo('Operations'),
        ),
      ManagerRow(
        title: 'Settings',
        subtitle: 'Your account & access',
        icon: Icons.tune_rounded,
        onTap: () => onGo('Settings'),
      ),
    ],
  );
}
