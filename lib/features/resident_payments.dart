import 'package:flutter/material.dart';

import '../data/models.dart';
import '../shared/service_artwork.dart';
import '../theme/falimees_theme.dart';

/// A resident's ledger. Submission and verification remain separate actions.
class ResidentPayments extends StatelessWidget {
  const ResidentPayments({
    super.key,
    required this.balance,
    required this.charges,
    required this.payments,
    required this.onSubmit,
    required this.onOpenPayment,
  });

  final int balance;
  final List<JsonRow> charges;
  final List<JsonRow> payments;
  final ValueChanged<JsonRow> onSubmit;
  final ValueChanged<JsonRow> onOpenPayment;

  static const muted = TextStyle(color: Palette.muted, fontSize: 12);
  static const section = TextStyle(fontSize: 18, fontWeight: FontWeight.w800);

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Rent & payments',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('To pay', style: muted),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          money(balance),
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.4,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const SizedBox.square(
                  dimension: 104,
                  child: ServiceArtwork(id: 'due', cacheWidth: 360),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('How payments work'),
                  content: const Text(
                    'Pay the hostel in your UPI app, then send the transaction details. Your balance updates after administrator verification.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Got it'),
                    ),
                  ],
                ),
              ),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                textStyle: const TextStyle(fontSize: 12, fontFamily: 'Nunito'),
              ),
              icon: const Icon(Icons.info_outline_rounded, size: 15),
              label: const Text('How payments work'),
            ),
          ),
          const SizedBox(height: 28),
          const Text('Charges & deposits', style: section),
          if (charges.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No charges yet. Your rent and deposit will appear here.',
                style: muted,
              ),
            ),
          for (final charge in charges) _charge(context, charge),
          const SizedBox(height: 28),
          const Text('Payment history', style: section),
          const SizedBox(height: 4),
          if (payments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Your payment submissions will appear here.',
                style: muted,
              ),
            ),
          for (final payment in payments) _payment(payment),
        ],
      ),
    ),
  );

  Widget _charge(BuildContext context, JsonRow charge) {
    final unpaid = integer(charge['balance']) > 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  '${charge['label']}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                fit: FlexFit.tight,
                child: Text(
                  money(unpaid ? charge['balance'] : charge['amount']),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (unpaid) Text('Due ${dateLabel(charge['due_on'])}', style: muted),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(48, 36),
                textStyle: const TextStyle(fontSize: 11, fontFamily: 'Nunito'),
              ),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('${charge['label']}'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total ${money(charge['amount'])}'),
                      Text('Remaining ${money(charge['balance'])}'),
                      Text('Due ${dateLabel(charge['due_on'])}'),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
              child: const Text('View details'),
            ),
          ),
          if (unpaid)
            TextButton.icon(
              onPressed: () => onSubmit(charge),
              style: TextButton.styleFrom(
                foregroundColor: Palette.forest,
                backgroundColor: Palette.mint,
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.north_east_rounded, size: 14),
              label: const Text('Send payment details'),
            )
          else
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 15,
                  color: Palette.deepGreen,
                ),
                SizedBox(width: 5),
                Text(
                  'Paid',
                  style: TextStyle(
                    color: Palette.deepGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _payment(JsonRow payment) => Semantics(
    label: '${payment['reference']}',
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onOpenPayment(payment),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      money(payment['amount']),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(dateLabel(payment['paid_on']), style: muted),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: StatusBadge('${payment['status']}')),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: Palette.muted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
