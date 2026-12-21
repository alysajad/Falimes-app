import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/falimees_theme.dart';
import 'manager_workspace.dart';

class AdminHome extends StatelessWidget {
  const AdminHome({
    super.key,
    required this.properties,
    required this.beds,
    required this.payments,
    required this.paymentCount,
    required this.expenses,
    required this.profiles,
    required this.records,
    required this.onGo,
    required this.onFinance,
    required this.onProperty,
    required this.onOpen,
    required this.person,
  });
  final List<JsonRow> properties, beds, payments, expenses, profiles, records;
  final int paymentCount;
  final ValueChanged<String> onGo, onFinance, onProperty;
  final void Function(String, JsonRow) onOpen;
  final String Function(dynamic) person;

  @override
  Widget build(BuildContext context) {
    final occupied = beds.where((b) => b['occupancy'] == 'occupied').length;
    final available = beds.where((b) => b['occupancy'] == 'available').length;
    final expenseCount = expenses
        .where((e) => e['kind'] == 'expense' && e['status'] == 'submitted')
        .length;
    final salaryCount = expenses
        .where((e) => e['kind'] == 'salary' && e['status'] == 'submitted')
        .length;
    final identityCount = profiles
        .where(
          (p) => p['role'] == 'resident' && p['identity_status'] == 'pending',
        )
        .length;
    final deletions = records
        .where(
          (r) =>
              r['kind'] == 'deletion' &&
              !['completed', 'cancelled', 'rejected'].contains(r['status']),
        )
        .length;
    final approvals = ManagerSection(
      title: 'Approval desk',
      surface: true,
      children: [
        ManagerRow(
          title: 'Payment reviews',
          subtitle: 'Verify against bank records',
          artwork: 'due',
          value: '$paymentCount',
          onTap: () => onFinance('Payments'),
        ),
        ManagerRow(
          title: 'Expenses',
          artwork: 'requests',
          value: '$expenseCount',
          onTap: () => onFinance('Expenses'),
        ),
        ManagerRow(
          title: 'Salaries',
          icon: Icons.account_balance_wallet_outlined,
          value: '$salaryCount',
          onTap: () => onFinance('Salaries'),
        ),
      ],
    );
    final houses = ManagerSection(
      title: 'Your properties',
      onSeeAll: () => onGo('Properties'),
      surface: true,
      children: [
        if (properties.isEmpty)
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text('Add a property to get started.'),
          ),
        for (final property in properties.take(4))
          ManagerRow(
            title: property['name'],
            subtitle:
                '${beds.where((b) => b['property_id'] == property['id'] && b['occupancy'] == 'occupied').length} / ${beds.where((b) => b['property_id'] == property['id']).length} beds occupied',
            icon: Icons.other_houses_outlined,
            onTap: () => onProperty(property['id']),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Overview',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              onPressed: () => onGo('Reports'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_outward_rounded, size: 14),
              label: const Text('Reports'),
            ),
          ],
        ),
        const SizedBox(height: 12),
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
                          'Across your properties',
                          style: TextStyle(fontSize: 12, color: Palette.muted),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${properties.length} ${properties.length == 1 ? 'home' : 'homes'}',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF202020),
                          ),
                        ),
                        Text(
                          '$available beds available',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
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
                '$occupied of ${beds.length} beds occupied',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth >= 700 &&
                  MediaQuery.textScalerOf(context).scale(14) < 20
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: approvals),
                    const SizedBox(width: 20),
                    Expanded(child: houses),
                  ],
                )
              : Column(
                  children: [approvals, const SizedBox(height: 18), houses],
                ),
        ),
        const SizedBox(height: 18),
        ManagerSection(
          title: 'People & requests',
          surface: true,
          children: [
            ManagerRow(
              title: 'Identity checks',
              icon: Icons.badge_outlined,
              value: '$identityCount',
              onTap: () => onGo('Residents'),
            ),
            ManagerRow(
              title: 'Account requests',
              icon: Icons.person_remove_outlined,
              value: '$deletions',
              onTap: () => onGo('deletion'),
            ),
            ManagerRow(
              title: 'Complaints & support',
              artwork: 'ticket',
              onTap: () => onGo('ticket'),
            ),
          ],
        ),
        if (payments.isNotEmpty) ...[
          const SizedBox(height: 18),
          ManagerSection(
            title: 'Waiting for verification',
            onSeeAll: () => onFinance('Payments'),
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
